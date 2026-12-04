//! The shell's part of the journal: what it saw happen (the engine stopping, its stderr, voice
//! turns starting and ending, problems), so a problem can be looked at afterwards.
//!
//! The engine keeps the conversation side in the same folder (engine/src/journal.ts). The shell
//! writes its own file per day, `shell-2026-12-04.jsonl`, one JSON line per entry, so two
//! processes never append to one file; the engine gzips earlier days and deletes old ones for
//! both. Problems also go to stderr, as before.

use serde_json::{Map, Value, json};
use std::fmt::Display;
use std::fs::{self, OpenOptions};
use std::io::Write as _;
use std::path::{Path, PathBuf};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

/// The journal folder, once the app opened it. Problems come from every module and thread, like
/// stderr, so the journal is one channel for the whole process too; writes take turns.
static JOURNAL: OnceLock<Mutex<PathBuf>> = OnceLock::new();

/// Records every later entry in `dir` (the app data folder's `journal`).
pub fn open(dir: PathBuf) {
    // The app opens it once at start; a second open keeps the first folder.
    drop(JOURNAL.set(Mutex::new(dir)));
}

/// Adds one entry of `kind` with `details`, stamped with the time. Never fails: a journal that
/// cannot be written says so on stderr and the app goes on.
pub fn record(kind: &str, details: Value) {
    let Some(journal) = JOURNAL.get() else {
        return;
    };
    let dir = journal
        .lock()
        .unwrap_or_else(std::sync::PoisonError::into_inner);
    let since = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default();
    if let Err(error) = append(&dir, since, kind, details) {
        eprintln!("could not write the journal: {error}");
    }
}

/// A problem: on stderr, and in the journal.
pub fn problem(message: impl Display) {
    let message = message.to_string();
    eprintln!("{message}");
    record("problem", json!({ "message": message }));
}

fn append(dir: &Path, since: Duration, kind: &str, details: Value) -> std::io::Result<()> {
    fs::create_dir_all(dir)?;
    let mut line = Map::new();
    line.insert("t".into(), Value::String(timestamp(since)));
    line.insert("source".into(), Value::String("shell".into()));
    line.insert("kind".into(), Value::String(kind.into()));
    if let Value::Object(fields) = details {
        line.extend(fields);
    }
    let mut text = Value::Object(line).to_string();
    text.push('\n');
    let path = dir.join(format!("shell-{}.jsonl", date(since)));
    OpenOptions::new()
        .create(true)
        .append(true)
        .open(path)?
        .write_all(text.as_bytes())
}

/// The UTC day of `since` (time since the epoch), as `2026-12-04`.
fn date(since: Duration) -> String {
    let (year, month, day) = civil_from_days(since.as_secs() / 86_400);
    format!("{year:04}-{month:02}-{day:02}")
}

/// `since` (time since the epoch) as UTC ISO 8601 with milliseconds, as the engine writes times.
fn timestamp(since: Duration) -> String {
    let in_day = since.as_secs() % 86_400;
    format!(
        "{}T{:02}:{:02}:{:02}.{:03}Z",
        date(since),
        in_day / 3600,
        in_day % 3600 / 60,
        in_day % 60,
        since.subsec_millis()
    )
}

/// The Gregorian date of a day count since 1970-01-01 (the well known days to civil algorithm,
/// for days on or after the epoch, so every step stays unsigned).
const fn civil_from_days(days: u64) -> (u64, u64, u64) {
    let z = days + 719_468;
    let era = z / 146_097;
    let day_of_era = z % 146_097;
    let year_of_era =
        (day_of_era - day_of_era / 1460 + day_of_era / 36_524 - day_of_era / 146_096) / 365;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let shifted_month = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * shifted_month + 2) / 5 + 1;
    let month = if shifted_month < 10 {
        shifted_month + 3
    } else {
        shifted_month - 9
    };
    let year = year_of_era + era * 400 + if month <= 2 { 1 } else { 0 };
    (year, month, day)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn times_read_as_the_engine_writes_them() {
        let at = Duration::from_millis;
        assert_eq!(timestamp(at(0)), "1970-01-01T00:00:00.000Z");
        // The time of a voice turn seen on a Mac.
        assert_eq!(timestamp(at(1_796_370_045_316)), "2026-12-04T07:40:45.316Z");
        assert_eq!(timestamp(at(951_782_400_000)), "2000-02-29T00:00:00.000Z");
        assert_eq!(timestamp(at(1_735_689_599_999)), "2024-12-31T23:59:59.999Z");
    }

    #[test]
    fn appends_one_line_per_entry_to_the_days_file() {
        let dir = std::env::temp_dir().join(format!("flawlezz-journal-{}", std::process::id()));
        if dir.exists() {
            fs::remove_dir_all(&dir).unwrap();
        }
        append(
            &dir,
            Duration::from_millis(1_796_370_045_316),
            "voice-stopped",
            json!({ "problem": "the microphone went away" }),
        )
        .unwrap();
        append(
            &dir,
            Duration::from_secs(1_796_370_046),
            "problem",
            json!({ "message": "x" }),
        )
        .unwrap();

        let text = fs::read_to_string(dir.join("shell-2026-12-04.jsonl")).unwrap();
        let lines: Vec<Value> = text
            .lines()
            .map(|line| serde_json::from_str(line).unwrap())
            .collect();
        assert_eq!(
            lines[0],
            json!({
                "t": "2026-12-04T07:40:45.316Z",
                "source": "shell",
                "kind": "voice-stopped",
                "problem": "the microphone went away"
            })
        );
        assert_eq!(lines.len(), 2);
        fs::remove_dir_all(&dir).unwrap();
    }
}
