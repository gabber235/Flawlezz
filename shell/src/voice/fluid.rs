//! Fluid Speech Pro (FluidVoice Labs' fine tune of NVIDIA Parakeet TDT 0.6b v3; int8 ONNX, 25
//! European languages, CC BY 4.0) through transcribe-rs's Parakeet decoder. On the developer's
//! recordings it made far fewer errors than Parakeet v3 (numbers in docs/drive/voice-acts/record.yaml).
//!
//! The model is an offline one. Live text comes from decoding the audio not yet settled again
//! every half second. Words two decodes in a row agree on, ending well before the newest audio,
//! settle at the end of a sentence (or at any word once the audio grows long): their text is kept
//! and their audio set aside, cut where the model heard the next word start. Cutting anywhere else splits a word, which the next decode turns into junk
//! on both sides.

use super::listen::{RATE, Recognizer};
use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use transcribe_rs::onnx::Quantization;
use transcribe_rs::onnx::parakeet::{ParakeetModel, ParakeetParams, TimestampGranularity};

/// Fluid Speech Pro's int8 ONNX build at a fixed revision, and the mel front end it shares with
/// Parakeet v3 (Fluid's build leaves it out). Each file with its size in bytes.
const FLUID: &str = "https://huggingface.co/FluidVoice-Labs/fluid-speech-pro-onnx/resolve/fa588e9f87f1b9ad0ca2e2d8f7eaf84dc3803581";
const PARAKEET: &str = "https://huggingface.co/istupakov/parakeet-tdt-0.6b-v3-onnx/resolve/8f23f0c03c8761650bdb5b40aaf3e40d2c15f1ce";
const FILES: [(&str, &str, u64); 6] = [
    (FLUID, "encoder-model.int8.onnx", 955_592),
    (FLUID, "encoder-model.int8.onnx.data", 745_971_712),
    (FLUID, "decoder_joint-model.int8.onnx", 8_586),
    (FLUID, "decoder_joint-model.int8.onnx.data", 53_817_344),
    (FLUID, "vocab.txt", 93_939),
    (PARAKEET, "nemo128.onnx", 139_764),
];

/// Decode again after this much new audio.
const DECODE_EVERY: usize = RATE as usize / 2;
/// Words settle only when they end at least this many seconds before the newest audio.
const SETTLE_MARGIN: f32 = 1.0;
/// Past this many seconds of unsettled audio, words settle without waiting for a sentence end.
const LONGEST_WINDOW: f32 = 10.0;

pub fn download_bytes() -> u64 {
    FILES.iter().map(|(_, _, size)| size).sum()
}

pub fn folder(data_dir: &Path) -> PathBuf {
    data_dir.join("voice").join("fluid-speech-pro-int8")
}

/// Whether every model file is in place and complete.
pub fn ready(data_dir: &Path) -> bool {
    let folder = folder(data_dir);
    FILES.iter().all(|(_, name, size)| fs::metadata(folder.join(name)).is_ok_and(|file| file.len() == *size))
}

/// Downloads the missing model files, reporting bytes done and the total about ten times a second.
pub fn download(data_dir: &Path, mut progress: impl FnMut(u64, u64)) -> Result<(), String> {
    let folder = folder(data_dir);
    fs::create_dir_all(&folder).map_err(|error| format!("Could not make a folder for Fluid Speech Pro: {error}"))?;
    let total = download_bytes();
    let mut done = 0;
    let mut last_report = Instant::now();
    progress(0, total);
    for (repository, name, size) in FILES {
        let path = folder.join(name);
        if fs::metadata(&path).is_ok_and(|file| file.len() == size) {
            done += size;
            continue;
        }
        let partial = folder.join(format!("{name}.part"));
        let failed = |error: String| format!("Downloading Fluid Speech Pro failed: {error}. Check the internet connection and try again.");
        let mut response = ureq::get(&format!("{repository}/{name}")).call().map_err(|error| failed(error.to_string()))?;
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

pub struct Fluid {
    model: Option<ParakeetModel>,
    keep: Loaded,
    /// The text of the settled pieces, as the model wrote it.
    kept: String,
    /// The audio after the settled words.
    audio: Vec<f32>,
    undecoded: usize,
    /// The previous decode of `audio`, to agree with.
    last: Vec<Piece>,
}

/// A piece of a word as the model writes it (a new word's first piece starts with a space), and
/// when the model heard it, in seconds from the start of the unsettled audio.
#[derive(Clone, Debug, PartialEq)]
struct Piece {
    text: String,
    at: f32,
}

impl Fluid {
    pub fn open(data_dir: &Path, keep: Loaded) -> Result<Fluid, String> {
        let cached = keep.lock().map_err(|_| "Fluid Speech Pro is unavailable.".to_string())?.take();
        let model = match cached {
            Some(model) => model,
            None if !ready(data_dir) => return Err("Fluid Speech Pro is not downloaded yet. Download it in the voice settings first.".into()),
            None => ParakeetModel::load(&folder(data_dir), &Quantization::Int8)
                .map_err(|error| format!("Fluid Speech Pro could not load its model ({error}). Download it again to repair it."))?,
        };
        Ok(Fluid { model: Some(model), keep, kept: String::new(), audio: Vec::new(), undecoded: 0, last: Vec::new() })
    }

    fn decode(&mut self) -> Result<Vec<Piece>, String> {
        let model = self.model.as_mut().expect("the model stays until drop");
        let params = ParakeetParams { timestamp_granularity: Some(TimestampGranularity::Token), ..ParakeetParams::default() };
        let result = model.transcribe_with(&self.audio, &params).map_err(|error| format!("Fluid Speech Pro stopped: {error}"))?;
        Ok(result.segments.unwrap_or_default().into_iter().map(|segment| Piece { text: segment.text, at: segment.start }).collect())
    }

    /// Decodes the unsettled audio, settles what is safe to settle, and returns the whole turn's text.
    fn turn(&mut self) -> Result<String, String> {
        let mut pieces = self.decode()?;
        let heard = self.audio.len() as f32 / RATE as f32;
        if let Some(settled) = settled(&self.last, &pieces, heard) {
            // The model writes a piece as it hears the word start, so the next word begins there.
            let cut = pieces.get(settled).map_or(heard, |next| next.at);
            self.kept.extend(pieces.drain(..settled).map(|piece| piece.text));
            self.audio.drain(..((cut.max(0.0) * RATE as f32) as usize).min(self.audio.len()));
            for piece in &mut pieces {
                piece.at -= cut;
            }
        }
        let shown = format!("{}{}", self.kept, text(&pieces)).trim().to_string();
        self.last = pieces;
        Ok(shown)
    }
}

impl Recognizer for Fluid {
    fn hear(&mut self, samples: &[f32]) -> Result<Option<String>, String> {
        self.audio.extend_from_slice(samples);
        self.undecoded += samples.len();
        if self.undecoded < DECODE_EVERY {
            return Ok(None);
        }
        self.undecoded = 0;
        self.turn().map(Some)
    }

    fn finish(&mut self) -> Result<Option<String>, String> {
        if self.audio.is_empty() {
            return Ok(None);
        }
        self.undecoded = 0;
        self.turn().map(Some)
    }
}

impl Drop for Fluid {
    fn drop(&mut self) {
        if let Ok(mut keep) = self.keep.lock() {
            *keep = self.model.take();
        }
    }
}

/// How many leading pieces of `now` settle: whole words the previous decode agrees on, heard
/// at least `SETTLE_MARGIN` before the newest audio, up to the last sentence end among them, or
/// once `heard` (seconds of unsettled audio) passes `LONGEST_WINDOW`, up to the last comma or
/// else the last word among them.
fn settled(last: &[Piece], now: &[Piece], heard: f32) -> Option<usize> {
    let agreed = last.iter().zip(now).take_while(|(a, b)| a.text.trim().to_lowercase() == b.text.trim().to_lowercase()).count();
    // A piece is safe once the one after it, which closes it, was heard well before the newest audio.
    let safe = (1..=agreed).take_while(|&count| now.get(count).is_some_and(|next| next.at <= heard - SETTLE_MARGIN)).last().unwrap_or(0);
    let ends_word = |count: usize| now.get(count).is_none_or(|next| next.text.starts_with(' '));
    let sentence = (1..=safe).rev().find(|&count| ends_word(count) && now[count - 1].text.ends_with(['.', '?', '!']));
    let long = || {
        let comma = (1..=safe).rev().find(|&count| ends_word(count) && now[count - 1].text.ends_with(','));
        comma.or_else(|| (1..=safe).rev().find(|&count| ends_word(count)))
    };
    sentence.or_else(|| (heard > LONGEST_WINDOW).then(long).flatten())
}

fn text(pieces: &[Piece]) -> String {
    pieces.iter().map(|piece| piece.text.as_str()).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn pieces(spec: &[(&str, f32)]) -> Vec<Piece> {
        spec.iter().map(|&(text, at)| Piece { text: text.into(), at }).collect()
    }

    #[test]
    fn settles_agreed_words_up_to_a_sentence_end() {
        let last = pieces(&[(" One", 0.0), (" dis", 0.5), ("h.", 0.7), (" At", 1.5)]);
        let now = pieces(&[(" One", 0.0), (" dis", 0.5), ("h.", 0.7), (" At", 1.5), (" first", 1.8)]);
        assert_eq!(settled(&last, &now, 3.0), Some(3));
    }

    #[test]
    fn leaves_words_too_close_to_the_newest_audio() {
        let both = pieces(&[(" One", 0.0), (" dish.", 0.5), (" At", 1.2)]);
        assert_eq!(settled(&both, &both, 2.0), None);
    }

    #[test]
    fn leaves_words_the_decodes_disagree_on() {
        let last = pieces(&[(" F", 0.0), (" four.", 0.3), (" Times", 2.0)]);
        let now = pieces(&[(" Four.", 0.0), (" Times", 2.0)]);
        assert_eq!(settled(&last, &now, 3.5), None);
        assert_eq!(settled(&now, &now, 3.5), Some(1));
    }

    #[test]
    fn settles_at_a_word_end_once_the_audio_grows_long() {
        let both = pieces(&[(" and", 0.0), (" s", 5.0), ("o", 5.2), (" on", 9.0)]);
        assert_eq!(settled(&both, &both, 9.8), None);
        assert_eq!(settled(&both, &both, 10.5), Some(3));
        let comma = pieces(&[(" and,", 0.0), (" so", 5.0), (" on", 9.0)]);
        assert_eq!(settled(&comma, &comma, 10.5), Some(1));
    }

    #[test]
    fn keeps_the_space_before_a_number() {
        assert_eq!(text(&pieces(&[(" sends", 0.0), (" ", 0.3), ("5", 0.4), ("0", 0.5), ("0", 0.6)])), " sends 500");
    }

    #[test]
    fn is_not_ready_without_files() {
        assert!(!ready(Path::new("/nonexistent")));
        assert_eq!(download_bytes() / 1_000_000, 800);
    }
}
