//! Voice: the learner speaks, the shell turns it into text for the screen.
//!
//! Implements the Shell API in docs/voice-contract.md. The microphone and both
//! recognizers run here, on the learner's computer; the screen only sees text and a level.

#[cfg(target_os = "macos")]
mod apple;
mod fluid;
mod listen;
mod microphone;
mod turns;

pub use fluid::Loaded;
pub use listen::{Audio, Event, Opener, RATE, Recognizer, listen};

use serde::{Deserialize, Serialize};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::JoinHandle;
use tauri::{AppHandle, Emitter, Manager, State};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum RecognizerId {
    Apple,
    /// Saved as "parakeet" before Fluid Speech Pro replaced Parakeet v3.
    #[serde(alias = "parakeet")]
    Fluid,
}

impl RecognizerId {
    const ALL: [RecognizerId; 2] = [RecognizerId::Apple, RecognizerId::Fluid];

    /// Whether it runs on this computer at all.
    pub fn available(self) -> bool {
        match self {
            #[cfg(target_os = "macos")]
            RecognizerId::Apple => apple::available(),
            #[cfg(not(target_os = "macos"))]
            RecognizerId::Apple => false,
            #[cfg(target_os = "macos")]
            RecognizerId::Fluid => fluid::available(),
            #[cfg(not(target_os = "macos"))]
            RecognizerId::Fluid => false,
        }
    }

    /// Whether it can listen now.
    pub fn ready(self, data_dir: &Path) -> bool {
        match self {
            RecognizerId::Apple => self.available(),
            RecognizerId::Fluid => fluid::ready(data_dir),
        }
    }
}

/// One recognizer as the screen lists it.
#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RecognizerInfo {
    id: RecognizerId,
    name: &'static str,
    note: &'static str,
    available: bool,
    ready: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    download_mb: Option<u64>,
    chosen: bool,
    languages: &'static str,
}

/// Makes a recognizer for one turn. `locale` steers Apple speech (empty: the Mac's language);
/// Fluid Speech Pro recognizes the language by itself.
#[cfg_attr(not(target_os = "macos"), allow(unused_variables))]
pub fn opener(id: RecognizerId, data_dir: &Path, locale: &str, loaded: Loaded) -> Opener {
    let data_dir = data_dir.to_path_buf();
    match id {
        #[cfg(target_os = "macos")]
        RecognizerId::Apple => {
            let locale = locale.to_string();
            Box::new(move || -> Result<Box<dyn Recognizer>, String> {
                Ok(Box::new(apple::AppleSpeech::start(&locale)?))
            })
        }
        #[cfg(not(target_os = "macos"))]
        RecognizerId::Apple => Box::new(|| Err("Apple speech only runs on a Mac.".into())),
        #[cfg(target_os = "macos")]
        RecognizerId::Fluid => Box::new(move || -> Result<Box<dyn Recognizer>, String> {
            Ok(Box::new(fluid::Fluid::open(&data_dir, loaded)?))
        }),
        #[cfg(not(target_os = "macos"))]
        RecognizerId::Fluid => Box::new(|| Err("Fluid Speech Pro only runs on a Mac.".into())),
    }
}

/// Downloads what a recognizer needs, reporting megabytes done and the total.
pub fn download(
    id: RecognizerId,
    data_dir: &Path,
    mut progress: impl FnMut(f64, f64),
) -> Result<(), String> {
    match id {
        RecognizerId::Apple => Ok(()),
        RecognizerId::Fluid => fluid::download(data_dir, |done, total| {
            progress(megabytes(done), megabytes(total));
        }),
    }
}

fn megabytes(bytes: u64) -> f64 {
    (bytes as f64 / 100_000.0).round() / 10.0
}

/// The learner's choice, kept in the app data folder.
#[derive(Serialize, Deserialize)]
struct Settings {
    recognizer: RecognizerId,
}

fn default_choice() -> RecognizerId {
    if RecognizerId::Apple.available() {
        RecognizerId::Apple
    } else {
        RecognizerId::Fluid
    }
}

/// The remembered choice, or the default when none is saved or the saved one cannot run here.
fn load_choice(data_dir: &Path) -> RecognizerId {
    fs::read(settings_path(data_dir))
        .ok()
        .and_then(|bytes| serde_json::from_slice::<Settings>(&bytes).ok())
        .map(|settings| settings.recognizer)
        .filter(|id| id.available())
        .unwrap_or_else(default_choice)
}

fn settings_path(data_dir: &Path) -> PathBuf {
    data_dir.join("voice.json")
}

struct Turn {
    stop: Arc<AtomicBool>,
    listening: JoinHandle<()>,
}

/// Voice state for the app's lifetime.
pub struct Voice {
    data_dir: PathBuf,
    turn: Mutex<Option<Turn>>,
    downloading: AtomicBool,
    loaded: Loaded,
}

impl Voice {
    pub fn new(app: &AppHandle) -> Voice {
        let data_dir = app
            .path()
            .app_data_dir()
            .unwrap_or_else(|_| std::env::temp_dir().join("flawlezz"));
        let voice = Voice {
            data_dir,
            turn: Mutex::new(None),
            downloading: AtomicBool::new(false),
            loaded: Loaded::default(),
        };
        voice.warm_up();
        voice
    }

    /// Starts loading Fluid Speech Pro when it is the choice and downloaded, so its first load
    /// (about a minute while the Neural Engine compiles it) does not hold up the first turn.
    fn warm_up(&self) {
        #[cfg(target_os = "macos")]
        if load_choice(&self.data_dir) == RecognizerId::Fluid && fluid::ready(&self.data_dir) {
            fluid::warm(&self.data_dir, self.loaded.clone());
        }
    }
}

#[derive(Clone, Serialize)]
struct Heard {
    text: String,
}

#[derive(Clone, Serialize)]
struct Level {
    level: f32,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
struct Download {
    id: RecognizerId,
    done_mb: f64,
    total_mb: f64,
}

#[derive(Clone, Serialize)]
struct Stopped {
    #[serde(skip_serializing_if = "Option::is_none")]
    problem: Option<String>,
}

fn emit(app: &AppHandle, event: Event) {
    // Heard words reach the engine, which journals them; the level is only for the glyph.
    if let Event::Stopped(problem) = &event {
        crate::journal::record("voice-stopped", serde_json::json!({ "problem": problem }));
    }
    let sent = match event {
        Event::Heard(text) => app.emit("voice-heard", Heard { text }),
        Event::Level(level) => app.emit("voice-level", Level { level }),
        Event::Stopped(problem) => app.emit("voice-stopped", Stopped { problem }),
    };
    // Only the screen listens; when it cannot be told, there is no one left to tell.
    drop(sent);
}

#[tauri::command]
pub fn voice_recognizers(voice: State<'_, Voice>) -> Vec<RecognizerInfo> {
    let chosen = load_choice(&voice.data_dir);
    RecognizerId::ALL
        .into_iter()
        .map(|id| {
            let available = id.available();
            match id {
                RecognizerId::Apple => RecognizerInfo {
                    id,
                    name: "Apple speech",
                    note: "Built into the Mac, nothing to download. Follows the Mac's language and is best in English.",
                    available,
                    ready: id.ready(&voice.data_dir),
                    download_mb: None,
                    chosen: chosen == id,
                    languages: "English, Dutch and many more",
                },
                RecognizerId::Fluid => RecognizerInfo {
                    id,
                    name: "Fluid Speech Pro",
                    note: "Runs on this computer after a one time download. The most accurate here, and hears which language you speak.",
                    available,
                    ready: id.ready(&voice.data_dir),
                    download_mb: Some(fluid::download_bytes().div_ceil(1_000_000)),
                    chosen: chosen == id,
                    languages: "English, Dutch and 23 more European languages",
                },
            }
        })
        .collect()
}

#[tauri::command]
pub fn voice_choose(voice: State<'_, Voice>, id: RecognizerId) -> Result<(), String> {
    if !id.available() {
        return Err("That way of listening does not run on this computer.".into());
    }
    fs::create_dir_all(&voice.data_dir)
        .map_err(|error| format!("Could not save the choice: {error}"))?;
    let settings = serde_json::to_vec(&Settings { recognizer: id }).expect("settings serialize");
    fs::write(settings_path(&voice.data_dir), settings)
        .map_err(|error| format!("Could not save the choice: {error}"))?;
    voice.warm_up();
    Ok(())
}

#[tauri::command]
pub async fn voice_download(app: AppHandle, id: RecognizerId) -> Result<(), String> {
    let voice = app.state::<Voice>();
    if voice.downloading.swap(true, Ordering::SeqCst) {
        return Err("A download is already running.".into());
    }
    let data_dir = voice.data_dir.clone();
    let reporter = app.clone();
    let outcome = tauri::async_runtime::spawn_blocking(move || {
        download(id, &data_dir, |done_mb, total_mb| {
            let progress = Download {
                id,
                done_mb,
                total_mb,
            };
            // A missed progress report only leaves the screen's bar behind; the next one catches up.
            drop(reporter.emit("voice-download", progress));
        })
    })
    .await
    .unwrap_or_else(|_| Err("The download stopped unexpectedly.".into()));
    voice.downloading.store(false, Ordering::SeqCst);
    crate::journal::record(
        "voice-download",
        serde_json::json!({ "recognizer": id, "problem": outcome.as_ref().err() }),
    );
    if outcome.is_ok() {
        voice.warm_up();
    }
    outcome
}

/// Starts listening. A problem is reported as `voice-stopped`, never as a failed call, so the
/// screen handles every ending in one place.
#[tauri::command]
pub async fn voice_start(app: AppHandle) -> Result<(), String> {
    let starter = app.clone();
    tauri::async_runtime::spawn_blocking(move || start(&starter))
        .await
        .map_err(|_failed| "Listening could not start.".to_string())?;
    Ok(())
}

fn start(app: &AppHandle) {
    let voice = app.state::<Voice>();
    let mut turn = voice.turn.lock().expect("voice turn lock");
    if turn
        .as_ref()
        .is_some_and(|turn| !turn.listening.is_finished())
    {
        return;
    }
    let fail = |problem: String| emit(app, Event::Stopped(Some(problem)));
    let id = load_choice(&voice.data_dir);
    if !id.ready(&voice.data_dir) {
        return fail(match id {
            RecognizerId::Apple => {
                "Apple speech needs macOS 26 or later. Choose Fluid Speech Pro instead.".into()
            }
            RecognizerId::Fluid => {
                "Fluid Speech Pro is not downloaded yet. Download it in the voice settings first."
                    .into()
            }
        });
    }
    #[cfg(target_os = "macos")]
    if !apple::microphone_allowed() {
        return fail(microphone::not_allowed());
    }
    let stop = Arc::new(AtomicBool::new(false));
    let (audio, rate) = match microphone::open(stop.clone()) {
        Ok(opened) => opened,
        Err(problem) => return fail(problem),
    };
    crate::journal::record(
        "voice-started",
        serde_json::json!({ "recognizer": id, "rate": rate }),
    );
    let reporter = app.clone();
    let open = opener(id, &voice.data_dir, "", voice.loaded.clone());
    let turns = voice.data_dir.join("voice").join("turns");
    let listening = listen(open, audio, rate, Some(turns), move |event| {
        emit(&reporter, event);
    });
    *turn = Some(Turn { stop, listening });
}

/// Stops listening; resolves once the last words were sent as `voice-heard`.
#[tauri::command]
pub async fn voice_stop(voice: State<'_, Voice>) -> Result<(), String> {
    let Some(turn) = voice.turn.lock().expect("voice turn lock").take() else {
        return Ok(());
    };
    turn.stop.store(true, Ordering::Relaxed);
    tauri::async_runtime::spawn_blocking(move || turn.listening.join())
        .await
        .map_err(|_failed| "Listening did not stop cleanly.".to_string())?
        .map_err(|_panicked| "Listening did not stop cleanly.".to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn recognizers_read_as_the_contract_says() {
        let info = RecognizerInfo {
            id: RecognizerId::Fluid,
            name: "Fluid Speech Pro",
            note: "",
            available: true,
            ready: false,
            download_mb: Some(671),
            chosen: true,
            languages: "",
        };
        let json = serde_json::to_value(&info).unwrap();
        assert_eq!(json["id"], "fluid");
        assert_eq!(json["downloadMb"], 671);
        let download = serde_json::to_value(Download {
            id: RecognizerId::Fluid,
            done_mb: 1.5,
            total_mb: 671.0,
        })
        .unwrap();
        assert_eq!(
            download,
            serde_json::json!({ "id": "fluid", "doneMb": 1.5, "totalMb": 671.0 })
        );
        assert_eq!(
            serde_json::to_value(Stopped { problem: None }).unwrap(),
            serde_json::json!({})
        );
    }

    #[test]
    fn remembers_the_choice() {
        let dir = std::env::temp_dir().join(format!("flawlezz-voice-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        assert_eq!(load_choice(&dir), default_choice());
        fs::write(settings_path(&dir), r#"{"recognizer":"parakeet"}"#).unwrap();
        assert_eq!(
            load_choice(&dir),
            RecognizerId::Fluid,
            "a choice saved before the rename"
        );
        fs::write(settings_path(&dir), "not json").unwrap();
        assert_eq!(load_choice(&dir), default_choice());
        let _ = fs::remove_dir_all(&dir);
    }
}
