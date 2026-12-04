//! Keeps the audio of the last few turns, so a recognizer glitch can be replayed later with
//! `cargo run --example hear -- fluid <file.wav>`.
//!
//! The audio is saved at the source rate, before resampling, so a replay goes through the same
//! pipeline the learner's turn did.

use std::fs;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

/// How many turns stay on disk; enough to catch a glitch the learner just noticed.
const KEPT: usize = 5;

/// Saves one turn's mono audio as a 16 bit WAV in `dir`, then removes all but the newest turns.
/// Failing is harmless: listening never depends on it, so the problem is only logged.
pub fn keep(dir: &Path, rate: u32, samples: &[f32]) {
    if samples.is_empty() {
        return;
    }
    match save(dir, rate, samples) {
        Ok(file) => crate::journal::record(
            "turn-audio",
            serde_json::json!({ "file": file.display().to_string(), "seconds": samples.len() as f64 / f64::from(rate) }),
        ),
        Err(error) => crate::journal::problem(format!("could not keep the turn's audio: {error}")),
    }
    prune(dir, KEPT);
}

/// Writes the turn's WAV and returns its path.
fn save(dir: &Path, rate: u32, samples: &[f32]) -> Result<PathBuf, hound::Error> {
    fs::create_dir_all(dir)?;
    let millis = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |since| since.as_millis());
    let spec = hound::WavSpec {
        channels: 1,
        sample_rate: rate,
        bits_per_sample: 16,
        sample_format: hound::SampleFormat::Int,
    };
    let path = dir.join(format!("turn-{millis}.wav"));
    let mut writer = hound::WavWriter::create(&path, spec)?;
    for &sample in samples {
        writer.write_sample((sample.clamp(-1.0, 1.0) * f32::from(i16::MAX)) as i16)?;
    }
    writer.finalize()?;
    Ok(path)
}

/// Removes the oldest turns so at most `kept` remain. Names carry the time in milliseconds,
/// which all have the same number of digits for centuries, so sorting by name sorts by time.
fn prune(dir: &Path, kept: usize) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    let mut turns: Vec<PathBuf> = entries
        .filter_map(|entry| entry.ok().map(|entry| entry.path()))
        .filter(|path| {
            path.extension().is_some_and(|extension| extension == "wav")
                && path
                    .file_name()
                    .and_then(|name| name.to_str())
                    .is_some_and(|name| name.starts_with("turn-"))
        })
        .collect();
    turns.sort();
    for old in &turns[..turns.len().saturating_sub(kept)] {
        let _ = fs::remove_file(old);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_the_newest_turns() {
        let dir = std::env::temp_dir().join(format!("flawlezz-turns-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        for millis in 1_700_000_000_001u64..=1_700_000_000_008 {
            fs::write(dir.join(format!("turn-{millis}.wav")), "").unwrap();
        }
        fs::write(dir.join("notes.txt"), "").unwrap();
        prune(&dir, 5);
        let mut left: Vec<String> = fs::read_dir(&dir)
            .unwrap()
            .map(|entry| entry.unwrap().file_name().into_string().unwrap())
            .collect();
        left.sort();
        let newest: Vec<String> = (1_700_000_000_004u64..=1_700_000_000_008)
            .map(|millis| format!("turn-{millis}.wav"))
            .collect();
        assert_eq!(left, [vec!["notes.txt".into()], newest].concat());

        keep(&dir, 48_000, &[0.0, 0.5, -0.5]);
        let saved = fs::read_dir(&dir)
            .unwrap()
            .filter(|entry| {
                entry
                    .as_ref()
                    .unwrap()
                    .file_name()
                    .to_str()
                    .unwrap()
                    .starts_with("turn-")
            })
            .count();
        assert_eq!(saved, 5);
        let _ = fs::remove_dir_all(&dir);
    }
}
