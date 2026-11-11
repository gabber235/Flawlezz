//! NVIDIA Parakeet TDT 0.6b v3 (int8 ONNX, 25 European languages) through transcribe-rs.
//!
//! Parakeet is an offline model. Live text comes from decoding the turn's recent audio again
//! every half second and keeping the newest text: on the spike's tests this beat the model's
//! streaming mode on accuracy and kept up in real time. The window is capped so a long turn
//! does not slow each decode down; older audio is decoded once at a quiet moment and kept.

use super::listen::{RATE, Recognizer};
use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use transcribe_rs::onnx::Quantization;
use transcribe_rs::onnx::parakeet::ParakeetModel;
use transcribe_rs::{SpeechModel, TranscribeOptions};

/// The model files at a fixed revision of the Hugging Face repository, with their sizes in bytes.
const REPOSITORY: &str = "https://huggingface.co/istupakov/parakeet-tdt-0.6b-v3-onnx/resolve/8f23f0c03c8761650bdb5b40aaf3e40d2c15f1ce";
const FILES: [(&str, u64); 4] = [
    ("encoder-model.int8.onnx", 652_183_999),
    ("decoder_joint-model.int8.onnx", 18_202_004),
    ("nemo128.onnx", 139_764),
    ("vocab.txt", 93_939),
];

/// Decode again after this much new audio.
const DECODE_EVERY: usize = RATE as usize / 2;
/// The longest window decoded on every pass.
const LONGEST_WINDOW: usize = 12 * RATE as usize;
/// Where to look for a quiet moment to set older audio aside: between 5 s and 1 s before the end.
const QUIET_SEARCH: (usize, usize) = (5 * RATE as usize, RATE as usize);
const QUIET_FRAME: usize = RATE as usize / 5;

pub fn download_bytes() -> u64 {
    FILES.iter().map(|(_, size)| size).sum()
}

pub fn folder(data_dir: &Path) -> PathBuf {
    data_dir.join("voice").join("parakeet-tdt-0.6b-v3-int8")
}

/// Whether every model file is in place and complete.
pub fn ready(data_dir: &Path) -> bool {
    let folder = folder(data_dir);
    FILES.iter().all(|(name, size)| fs::metadata(folder.join(name)).is_ok_and(|file| file.len() == *size))
}

/// Downloads the missing model files, reporting bytes done and the total about ten times a second.
pub fn download(data_dir: &Path, mut progress: impl FnMut(u64, u64)) -> Result<(), String> {
    let folder = folder(data_dir);
    fs::create_dir_all(&folder).map_err(|error| format!("Could not make a folder for Parakeet: {error}"))?;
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
        let partial = folder.join(format!("{name}.part"));
        let failed = |error: String| format!("Downloading Parakeet failed: {error}. Check the internet connection and try again.");
        let mut response = ureq::get(&format!("{REPOSITORY}/{name}")).call().map_err(|error| failed(error.to_string()))?;
        let mut body = response.body_mut().as_reader();
        let mut file = File::create(&partial).map_err(|error| failed(error.to_string()))?;
        let mut buffer = vec![0; 256 * 1024];
        let mut written = 0;
        loop {
            let read = body.read(&mut buffer).map_err(|error| failed(error.to_string()))?;
            if read == 0 {
                break;
            }
            file.write_all(&buffer[..read]).map_err(|error| failed(error.to_string()))?;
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
    progress(total, total);
    Ok(())
}

/// The loaded model, kept between turns because loading it takes a second or two.
pub type Loaded = Arc<Mutex<Option<ParakeetModel>>>;

pub struct Parakeet {
    model: Option<ParakeetModel>,
    keep: Loaded,
    kept: String,
    window: Vec<f32>,
    undecoded: usize,
}

impl Parakeet {
    pub fn open(data_dir: &Path, keep: Loaded) -> Result<Parakeet, String> {
        let cached = keep.lock().map_err(|_| "Parakeet is unavailable.".to_string())?.take();
        let model = match cached {
            Some(model) => model,
            None if !ready(data_dir) => return Err("Parakeet is not downloaded yet. Download it in the voice settings first.".into()),
            None => ParakeetModel::load(&folder(data_dir), &Quantization::Int8)
                .map_err(|error| format!("Parakeet could not load its model ({error}). Download it again to repair it."))?,
        };
        Ok(Parakeet { model: Some(model), keep, kept: String::new(), window: Vec::new(), undecoded: 0 })
    }

    fn decode(&mut self, samples: &[f32]) -> Result<String, String> {
        let model = self.model.as_mut().expect("the model stays until drop");
        let result = model.transcribe(samples, &TranscribeOptions::default()).map_err(|error| format!("Parakeet stopped: {error}"))?;
        Ok(result.text.trim().to_string())
    }

    fn turn(&mut self) -> Result<String, String> {
        if self.window.len() > LONGEST_WINDOW {
            let cut = quiet_point(&self.window);
            let older: Vec<f32> = self.window.drain(..cut).collect();
            let text = self.decode(&older)?;
            self.kept = join(&self.kept, &text);
        }
        let window = std::mem::take(&mut self.window);
        let text = self.decode(&window);
        self.window = window;
        Ok(join(&self.kept, &text?))
    }
}

impl Recognizer for Parakeet {
    fn hear(&mut self, samples: &[f32]) -> Result<Option<String>, String> {
        self.window.extend_from_slice(samples);
        self.undecoded += samples.len();
        if self.undecoded < DECODE_EVERY {
            return Ok(None);
        }
        self.undecoded = 0;
        self.turn().map(Some)
    }

    fn finish(&mut self) -> Result<Option<String>, String> {
        if self.window.is_empty() {
            return Ok(None);
        }
        self.undecoded = 0;
        self.turn().map(Some)
    }
}

impl Drop for Parakeet {
    fn drop(&mut self) {
        if let Ok(mut keep) = self.keep.lock() {
            *keep = self.model.take();
        }
    }
}

/// The start of the quietest short frame in the search range, measured from the window's start.
fn quiet_point(window: &[f32]) -> usize {
    let (from, to) = (window.len() - QUIET_SEARCH.0, window.len() - QUIET_SEARCH.1);
    (from..to - QUIET_FRAME)
        .step_by(QUIET_FRAME / 4)
        .min_by(|&a, &b| energy(&window[a..a + QUIET_FRAME]).total_cmp(&energy(&window[b..b + QUIET_FRAME])))
        .map_or(from, |start| start + QUIET_FRAME / 2)
}

fn energy(frame: &[f32]) -> f32 {
    frame.iter().map(|sample| sample * sample).sum()
}

fn join(a: &str, b: &str) -> String {
    match (a.is_empty(), b.is_empty()) {
        (true, _) => b.to_string(),
        (_, true) => a.to_string(),
        _ => format!("{a} {b}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sets_older_audio_aside_at_the_quietest_moment() {
        let mut window = vec![0.5; LONGEST_WINDOW + RATE as usize];
        let silence = window.len() - 3 * RATE as usize;
        window[silence..silence + QUIET_FRAME].fill(0.0);
        let cut = quiet_point(&window);
        assert!((silence..silence + QUIET_FRAME).contains(&cut), "cut at {cut}, silence at {silence}");
    }

    #[test]
    fn is_not_ready_without_files() {
        assert!(!ready(Path::new("/nonexistent")));
        assert_eq!(download_bytes() / 1_000_000, 670);
    }
}
