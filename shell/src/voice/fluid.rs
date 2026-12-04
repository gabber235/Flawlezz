//! Fluid Speech Pro (FluidVoice Labs' fine tune of NVIDIA Parakeet TDT 0.6b v3; 25 European
//! languages, CC BY 4.0) as Core ML on the Neural Engine, through FluidAudio, bridged from
//! swift/FluidSpeech. On the developer's recordings it made far fewer errors than Parakeet v3
//! (numbers in docs/drive/voice-acts/record.yaml).
//!
//! The Neural Engine keeps recognition fast while builds fill the CPU: the ONNX build on the CPU
//! fell up to 87 s behind at that load, this one stays within a fraction of a second. Mac only.
//!
//! FluidAudio's incremental session hears the turn in 15 s windows with 2 s overlap: windows that
//! are complete are recognized once and kept, and each preview recognizes only the unfinished
//! tail again. Previews run at most every `PREVIEW_EVERY`, which keeps the CPU work (the audio
//! front end and the decoder run there) small.
//!
//! The first load on a Mac compiles the model for the Neural Engine, which takes about a minute,
//! and macOS may drop that compiled copy later. So the model loads in the background when the app
//! starts and stays loaded between turns.
#![expect(
    unsafe_code,
    reason = "this module is the bridge to the Swift library; every unsafe block states its safety"
)]

use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

/// Fluid Speech Pro's Core ML build at a fixed revision: the four compiled models and the
/// vocabulary FluidAudio loads, each with its size in bytes.
const REPOSITORY: &str = "https://huggingface.co/FluidVoice-Labs/fluid-speech-pro-coreml/resolve/3b9d38a93d606f84011e5a0a669b7ea146375a22";
const FILES: [(&str, u64); 21] = [
    ("Preprocessor.mlmodelc/analytics/coremldata.bin", 243),
    ("Preprocessor.mlmodelc/coremldata.bin", 429),
    ("Preprocessor.mlmodelc/metadata.json", 2_606),
    ("Preprocessor.mlmodelc/model.mil", 11_891),
    ("Preprocessor.mlmodelc/weights/weight.bin", 2_150_580),
    ("Encoder.mlmodelc/analytics/coremldata.bin", 243),
    ("Encoder.mlmodelc/coremldata.bin", 427),
    ("Encoder.mlmodelc/metadata.json", 2_758),
    ("Encoder.mlmodelc/model.mil", 621_903),
    ("Encoder.mlmodelc/weights/weight.bin", 613_088_448),
    ("Decoder.mlmodelc/analytics/coremldata.bin", 243),
    ("Decoder.mlmodelc/coremldata.bin", 491),
    ("Decoder.mlmodelc/metadata.json", 3_311),
    ("Decoder.mlmodelc/model.mil", 11_823),
    ("Decoder.mlmodelc/weights/weight.bin", 23_604_992),
    ("JointDecision.mlmodelc/analytics/coremldata.bin", 243),
    ("JointDecision.mlmodelc/coremldata.bin", 462),
    ("JointDecision.mlmodelc/metadata.json", 2_728),
    ("JointDecision.mlmodelc/model.mil", 7_178),
    ("JointDecision.mlmodelc/weights/weight.bin", 12_642_764),
    ("parakeet_vocab.json", 151_122),
];

/// The int8 ONNX build the CPU recognizer used; removed once the Core ML model works.
const OLD_FOLDER: &str = "fluid-speech-pro-int8";

pub fn download_bytes() -> u64 {
    FILES.iter().map(|(_, size)| size).sum()
}

pub fn folder(data_dir: &Path) -> PathBuf {
    data_dir.join("voice").join("fluid-speech-pro-coreml")
}

/// Whether every model file is in place and complete.
pub fn ready(data_dir: &Path) -> bool {
    let folder = folder(data_dir);
    FILES
        .iter()
        .all(|(name, size)| fs::metadata(folder.join(name)).is_ok_and(|file| file.len() == *size))
}

/// Removes the old ONNX model, which nothing reads any more, to give its 800 MB back.
fn forget_old(data_dir: &Path) {
    let old = data_dir.join("voice").join(OLD_FOLDER);
    if old.exists()
        && let Err(error) = fs::remove_dir_all(&old)
    {
        crate::journal::problem(format!(
            "could not remove the old Fluid Speech Pro model at {}: {error}",
            old.display()
        ));
    }
}

/// Downloads the missing model files, reporting bytes done and the total about ten times a second.
pub fn download(data_dir: &Path, mut progress: impl FnMut(u64, u64)) -> Result<(), String> {
    let folder = folder(data_dir);
    let total = download_bytes();
    let mut done = 0;
    let mut last_report = Instant::now();
    progress(0, total);
    for (name, size) in FILES {
        let path = folder.join(name);
        if fs::metadata(&path).is_ok_and(|file| file.len() == size) {
            done += size;
            continue;
        }
        let failed = |error: String| {
            format!(
                "Downloading Fluid Speech Pro failed: {error}. Check the internet connection and try again."
            )
        };
        let parent = path.parent().expect("model files sit in the model folder");
        fs::create_dir_all(parent)
            .map_err(|error| format!("Could not make a folder for Fluid Speech Pro: {error}"))?;
        let partial = folder.join(format!("{name}.part"));
        let mut response = ureq::get(&format!("{REPOSITORY}/{name}"))
            .call()
            .map_err(|error| failed(error.to_string()))?;
        let mut body = response.body_mut().as_reader();
        let mut file = File::create(&partial).map_err(|error| failed(error.to_string()))?;
        let mut buffer = vec![0; 256 * 1024];
        let mut written = 0;
        loop {
            let read = body
                .read(&mut buffer)
                .map_err(|error| failed(error.to_string()))?;
            if read == 0 {
                break;
            }
            let chunk = buffer
                .get(..read)
                .ok_or_else(|| failed("a read overran its buffer".into()))?;
            file.write_all(chunk)
                .map_err(|error| failed(error.to_string()))?;
            written += read as u64;
            if last_report.elapsed() >= Duration::from_millis(100) {
                progress(done + written, total);
                last_report = Instant::now();
            }
        }
        file.sync_all().map_err(|error| failed(error.to_string()))?;
        if written != size {
            let _ = fs::remove_file(&partial);
            return Err(failed(format!("{name} arrived incomplete")));
        }
        fs::rename(&partial, &path).map_err(|error| failed(error.to_string()))?;
        done += size;
    }
    forget_old(data_dir);
    progress(total, total);
    Ok(())
}

/// The model on the Neural Engine, kept between turns because loading it can take a minute.
/// Whoever loads it holds the lock meanwhile, so a turn that starts during the background load
/// waits for it instead of loading a second copy.
pub type Loaded = Arc<Mutex<Option<Arc<Model>>>>;

/// A loaded model, shared by the turns that use it.
pub struct Model {
    #[cfg_attr(not(target_os = "macos"), allow(dead_code))]
    handle: *mut std::ffi::c_void,
}

// SAFETY: the handle points to a FluidAudio AsrManager, a Swift actor, which serializes its own
// state, so any thread may use and release it.
unsafe impl Send for Model {}
unsafe impl Sync for Model {}

#[cfg(target_os = "macos")]
pub use engine::{Fluid, available, warm};

#[cfg(target_os = "macos")]
mod engine {
    use super::{Loaded, Model, folder, forget_old, ready};
    use crate::voice::listen::{RATE, Recognizer};
    use std::ffi::{CStr, CString, c_char, c_void};
    use std::path::Path;
    use std::sync::Arc;
    use std::time::{Duration, Instant};

    /// The shortest time between previews. The text still follows speech closely, and the CPU
    /// work a preview does happens at most this often.
    const PREVIEW_EVERY: Duration = Duration::from_millis(400);
    /// FluidAudio refuses to recognize less than a second of audio.
    const SHORTEST: usize = RATE as usize;

    unsafe extern "C" {
        fn flawlezz_fluid_available() -> bool;
        fn flawlezz_fluid_load(folder: *const c_char, problem: *mut *mut c_char) -> *mut c_void;
        fn flawlezz_fluid_unload(model: *mut c_void);
        fn flawlezz_fluid_open(model: *mut c_void, problem: *mut *mut c_char) -> *mut c_void;
        fn flawlezz_fluid_append(
            session: *mut c_void,
            samples: *const f32,
            count: isize,
            problem: *mut *mut c_char,
        ) -> bool;
        fn flawlezz_fluid_preview(session: *mut c_void, problem: *mut *mut c_char) -> *mut c_char;
        fn flawlezz_fluid_finish(session: *mut c_void, problem: *mut *mut c_char) -> *mut c_char;
        fn flawlezz_fluid_close(session: *mut c_void);
        fn flawlezz_fluid_free(text: *mut c_char);
    }

    /// Whether this Mac can run the model.
    pub fn available() -> bool {
        // SAFETY: takes no arguments and only reads the system version.
        unsafe { flawlezz_fluid_available() }
    }

    /// Takes ownership of a string the Swift library returned.
    fn take(text: *mut c_char) -> Option<String> {
        if text.is_null() {
            return None;
        }
        // SAFETY: Swift returned a NUL terminated string from strdup, freed once here.
        let owned = unsafe { CStr::from_ptr(text) }
            .to_string_lossy()
            .into_owned();
        unsafe { flawlezz_fluid_free(text) };
        Some(owned)
    }

    /// Calls a Swift function that may report a problem; returns its result or the problem.
    fn call<T>(body: impl FnOnce(*mut *mut c_char) -> T) -> Result<T, Option<String>> {
        let mut problem = std::ptr::null_mut();
        let result = body(&mut problem);
        match take(problem) {
            Some(problem) => Err(Some(problem)),
            None => Ok(result),
        }
    }

    impl Model {
        fn load(folder: &Path) -> Result<Model, String> {
            let repair = |why: String| {
                format!(
                    "Fluid Speech Pro could not load its model ({why}). Download it again to repair it."
                )
            };
            let folder = CString::new(folder.to_string_lossy().into_owned())
                .map_err(|_nul| repair("the folder name is not valid".into()))?;
            // SAFETY: `folder` outlives the call; the problem pointer is ours to fill.
            let handle = call(|problem| unsafe { flawlezz_fluid_load(folder.as_ptr(), problem) })
                .map_err(|why| repair(why.unwrap_or_default()))?;
            if handle.is_null() {
                return Err(repair("no reason given".into()));
            }
            Ok(Model { handle })
        }
    }

    impl Drop for Model {
        fn drop(&mut self) {
            // SAFETY: the handle came from load and is released once, after every session closed,
            // since each session holds an Arc of its model.
            unsafe { flawlezz_fluid_unload(self.handle) };
        }
    }

    /// The kept model, loading it first when needed.
    fn model(data_dir: &Path, loaded: &Loaded) -> Result<Arc<Model>, String> {
        let mut kept = loaded
            .lock()
            .map_err(|_poisoned| "Fluid Speech Pro is unavailable.".to_string())?;
        if let Some(model) = kept.as_ref() {
            return Ok(model.clone());
        }
        if !ready(data_dir) {
            return Err(
                "Fluid Speech Pro is not downloaded yet. Download it in the voice settings first."
                    .into(),
            );
        }
        let model = Arc::new(Model::load(&folder(data_dir))?);
        *kept = Some(model.clone());
        forget_old(data_dir);
        Ok(model)
    }

    /// Loads the model in the background, so the first turn does not wait for the Neural Engine
    /// to compile it. A failure is only logged; the turn that needs the model reports it.
    pub fn warm(data_dir: &Path, loaded: Loaded) {
        let data_dir = data_dir.to_path_buf();
        std::thread::spawn(move || {
            if let Err(problem) = model(&data_dir, &loaded) {
                crate::journal::problem(format!(
                    "Fluid Speech Pro did not load in the background: {problem}"
                ));
            }
        });
    }

    pub struct Fluid {
        /// Kept alive while the session uses it.
        _model: Arc<Model>,
        session: *mut c_void,
        heard: usize,
        unpreviewed: bool,
        last_preview: Option<Instant>,
    }

    // SAFETY: the recognizer thread is the only caller of the session; FluidAudio's session is an
    // actor that serializes its own state.
    unsafe impl Send for Fluid {}

    fn stopped(problem: Option<String>) -> String {
        format!(
            "Fluid Speech Pro stopped: {}",
            problem.unwrap_or_else(|| "no reason given".into())
        )
    }

    impl Fluid {
        pub fn open(data_dir: &Path, loaded: Loaded) -> Result<Fluid, String> {
            let model = model(data_dir, &loaded)?;
            // SAFETY: the model handle stays alive while `model` is held.
            let session = call(|problem| unsafe { flawlezz_fluid_open(model.handle, problem) })
                .map_err(stopped)?;
            if session.is_null() {
                return Err(stopped(None));
            }
            Ok(Fluid {
                _model: model,
                session,
                heard: 0,
                unpreviewed: false,
                last_preview: None,
            })
        }
    }

    impl Recognizer for Fluid {
        fn hear(&mut self, samples: &[f32]) -> Result<Option<String>, String> {
            if !samples.is_empty() {
                let count = isize::try_from(samples.len()).map_err(|_too_long| {
                    "Too many samples at once for Fluid Speech Pro.".to_string()
                })?;
                // SAFETY: the session is live until drop; Swift copies the samples before returning.
                let appended = call(|problem| unsafe {
                    flawlezz_fluid_append(self.session, samples.as_ptr(), count, problem)
                })
                .map_err(stopped)?;
                if !appended {
                    return Err(stopped(None));
                }
                self.heard += samples.len();
                self.unpreviewed = true;
            }
            let due = self
                .last_preview
                .is_none_or(|last| last.elapsed() >= PREVIEW_EVERY);
            if !self.unpreviewed || !due || self.heard < SHORTEST {
                return Ok(None);
            }
            self.last_preview = Some(Instant::now());
            self.unpreviewed = false;
            // SAFETY: the session is live until drop.
            call(|problem| take(unsafe { flawlezz_fluid_preview(self.session, problem) }))
                .map_err(stopped)
        }

        fn finish(&mut self) -> Result<Option<String>, String> {
            if self.heard < SHORTEST {
                return Ok(None);
            }
            // SAFETY: the session is live until drop.
            call(|problem| take(unsafe { flawlezz_fluid_finish(self.session, problem) }))
                .map_err(stopped)
        }
    }

    impl Drop for Fluid {
        fn drop(&mut self) {
            // SAFETY: the session came from open and is closed once, here.
            unsafe { flawlezz_fluid_close(self.session) };
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn is_not_ready_without_files() {
        assert!(!ready(Path::new("/nonexistent")));
        assert_eq!(download_bytes().div_ceil(1_000_000), 653);
    }

    #[test]
    fn removes_the_old_model() {
        let dir = std::env::temp_dir().join(format!("flawlezz-fluid-{}", std::process::id()));
        let old = dir.join("voice").join(OLD_FOLDER);
        fs::create_dir_all(&old).unwrap();
        fs::write(old.join("encoder-model.int8.onnx"), "").unwrap();
        forget_old(&dir);
        assert!(!old.exists());
        forget_old(&dir);
        let _ = fs::remove_dir_all(&dir);
    }
}
