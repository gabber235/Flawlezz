//! What a run asks for and what it gives back: the contract between the engine and the sandbox.
//!
//! A run is a container image, a few files, one command and its limits. It always starts from
//! the image as published and leaves nothing behind.

use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::fmt;

/// A run as the engine sends it, before it is checked.
#[derive(Debug, Clone, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct RunRequest {
    /// An image reference such as `python:3.13-slim` or `ghcr.io/owner/image@sha256:...`.
    pub image: String,
    /// File contents by path relative to the working directory, such as `main.py` or `src/lib.rs`.
    #[serde(default)]
    pub files: BTreeMap<String, String>,
    /// The program and its arguments; no shell is involved unless the command names one.
    pub command: Vec<String>,
    #[serde(default)]
    pub limits: RequestedLimits,
}

/// Limits as asked for; anything left out takes the default.
#[derive(Debug, Clone, Default, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct RequestedLimits {
    pub cpus: Option<u8>,
    pub memory_mb: Option<u32>,
    pub seconds: Option<u32>,
    pub network: Option<bool>,
}

/// A checked run: safe file paths, a command, limits within bounds.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Run {
    pub image: String,
    pub files: Vec<RunFile>,
    pub command: Vec<String>,
    pub limits: Limits,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RunFile {
    /// Relative, normal components only: no `..`, no leading `/`, no empty parts.
    pub path: String,
    pub contents: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Limits {
    pub cpus: u8,
    pub memory_mb: u32,
    pub seconds: u32,
    /// Off by default: a run reaches nothing outside its VM.
    pub network: bool,
}

impl Limits {
    /// The limits of a run that asks for none.
    pub const DEFAULT: Limits = Limits {
        cpus: 1,
        memory_mb: 512,
        seconds: 20,
        network: false,
    };
    const CPUS: (u8, u8) = (1, 4);
    const MEMORY_MB: (u32, u32) = (128, 4096);
    const SECONDS: (u32, u32) = (1, 300);
}

/// What came out of a run that started. A program that failed or ran out of time is still an
/// outcome; only the sandbox failing to run it is an error.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Outcome {
    /// The program's exit code; absent when it was killed.
    pub exit: Option<i32>,
    pub stdout: String,
    pub stderr: String,
    /// True when either stream was cut at the output limit.
    pub truncated: bool,
    pub timed_out: bool,
    /// Wall time of the program itself, not of starting the VM.
    pub millis: u64,
}

/// Bytes kept from each output stream; a runaway print loop cannot fill memory.
pub const OUTPUT_LIMIT: usize = 64 * 1024;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RequestError {
    NoCommand,
    NoImage,
    BadPath(String),
    TooManyFiles,
    TooLarge,
    /// A limit outside the range a run may ask for.
    OutOfBounds {
        /// Which limit, as the request names it.
        limit: &'static str,
        /// The smallest value allowed.
        min: u32,
        /// The largest value allowed.
        max: u32,
    },
}

impl fmt::Display for RequestError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            RequestError::NoCommand => write!(f, "the command is empty"),
            RequestError::NoImage => write!(f, "no image is named"),
            RequestError::BadPath(path) => write!(f, "{path:?} is not a plain relative file path"),
            RequestError::TooManyFiles => write!(f, "more than {MAX_FILES} files"),
            RequestError::TooLarge => write!(
                f,
                "the files are larger than {} KB together",
                MAX_FILE_BYTES / 1024
            ),
            RequestError::OutOfBounds { limit, min, max } => {
                write!(f, "{limit} must be between {min} and {max}")
            }
        }
    }
}

impl std::error::Error for RequestError {}

const MAX_FILES: usize = 64;
const MAX_FILE_BYTES: usize = 2 * 1024 * 1024;

impl RunRequest {
    /// Checks the request at the boundary; everything after relies on a `Run` being sound.
    pub fn check(self) -> Result<Run, RequestError> {
        if self.image.trim().is_empty() {
            return Err(RequestError::NoImage);
        }
        if self.command.first().is_none_or(String::is_empty) {
            return Err(RequestError::NoCommand);
        }
        if self.files.len() > MAX_FILES {
            return Err(RequestError::TooManyFiles);
        }
        if self.files.values().map(String::len).sum::<usize>() > MAX_FILE_BYTES {
            return Err(RequestError::TooLarge);
        }
        let files = self
            .files
            .into_iter()
            .map(|(path, contents)| {
                if is_plain_relative(&path) {
                    Ok(RunFile { path, contents })
                } else {
                    Err(RequestError::BadPath(path))
                }
            })
            .collect::<Result<_, _>>()?;
        Ok(Run {
            image: self.image.trim().to_owned(),
            files,
            command: self.command,
            limits: self.limits.check()?,
        })
    }
}

impl RequestedLimits {
    fn check(self) -> Result<Limits, RequestError> {
        let d = Limits::DEFAULT;
        let cpus = within(
            "cpus",
            self.cpus.unwrap_or(d.cpus).into(),
            Limits::CPUS.0.into(),
            Limits::CPUS.1.into(),
        )?;
        Ok(Limits {
            cpus: cpus as u8,
            memory_mb: within(
                "memoryMb",
                self.memory_mb.unwrap_or(d.memory_mb),
                Limits::MEMORY_MB.0,
                Limits::MEMORY_MB.1,
            )?,
            seconds: within(
                "seconds",
                self.seconds.unwrap_or(d.seconds),
                Limits::SECONDS.0,
                Limits::SECONDS.1,
            )?,
            network: self.network.unwrap_or(d.network),
        })
    }
}

fn within(limit: &'static str, value: u32, min: u32, max: u32) -> Result<u32, RequestError> {
    if (min..=max).contains(&value) {
        Ok(value)
    } else {
        Err(RequestError::OutOfBounds { limit, min, max })
    }
}

/// A path made only of normal parts, so it cannot leave the working directory.
fn is_plain_relative(path: &str) -> bool {
    !path.is_empty()
        && !path.starts_with('/')
        && !path.contains('\\')
        && !path.contains('\0')
        && path
            .split('/')
            .all(|part| !part.is_empty() && part != "." && part != "..")
}

#[cfg(test)]
mod tests {
    use super::*;

    fn request(json: &str) -> Result<Run, RequestError> {
        serde_json::from_str::<RunRequest>(json).unwrap().check()
    }

    #[test]
    fn a_plain_request_gets_the_default_limits() {
        let run = request(r#"{"image":"python:3.13-slim","files":{"main.py":"print(1)","tests/test_main.py":"x"},"command":["python3","main.py"]}"#).unwrap();
        assert_eq!(run.limits, Limits::DEFAULT);
        assert!(!run.limits.network);
        assert_eq!(
            run.files
                .iter()
                .map(|f| f.path.as_str())
                .collect::<Vec<_>>(),
            ["main.py", "tests/test_main.py"]
        );
    }

    #[test]
    fn a_file_path_cannot_leave_the_working_directory() {
        for path in [
            "../etc/passwd",
            "/etc/passwd",
            "a/../../b",
            "a//b",
            "./a",
            "",
            "a\\b",
        ] {
            let json = serde_json::json!({ "image": "python", "files": { path: "x" }, "command": ["true"] }).to_string();
            assert_eq!(
                request(&json),
                Err(RequestError::BadPath(path.to_owned())),
                "{path:?}"
            );
        }
    }

    #[test]
    fn limits_stay_within_bounds() {
        assert!(matches!(
            request(r#"{"image":"python","command":["true"],"limits":{"cpus":9}}"#),
            Err(RequestError::OutOfBounds { limit: "cpus", .. })
        ));
        assert!(matches!(
            request(r#"{"image":"python","command":["true"],"limits":{"seconds":0}}"#),
            Err(RequestError::OutOfBounds {
                limit: "seconds",
                ..
            })
        ));
        assert!(matches!(
            request(r#"{"image":"python","command":["true"],"limits":{"memoryMb":64}}"#),
            Err(RequestError::OutOfBounds {
                limit: "memoryMb",
                ..
            })
        ));
        let run = request(r#"{"image":"python","command":["true"],"limits":{"cpus":2,"memoryMb":1024,"seconds":60,"network":true}}"#).unwrap();
        assert_eq!(
            run.limits,
            Limits {
                cpus: 2,
                memory_mb: 1024,
                seconds: 60,
                network: true
            }
        );
    }

    #[test]
    fn a_run_needs_an_image_and_a_command() {
        assert_eq!(
            request(r#"{"image":" ","command":["true"]}"#),
            Err(RequestError::NoImage)
        );
        assert_eq!(
            request(r#"{"image":"python","command":[]}"#),
            Err(RequestError::NoCommand)
        );
        assert_eq!(
            request(r#"{"image":"python","command":[""]}"#),
            Err(RequestError::NoCommand)
        );
    }

    #[test]
    fn unknown_fields_are_refused() {
        serde_json::from_str::<RunRequest>(
            r#"{"image":"python","command":["true"],"privileged":true}"#,
        )
        .expect_err("an unknown field is refused");
    }

    fn with_files(files: &serde_json::Value) -> Result<Run, RequestError> {
        request(
            &serde_json::json!({ "image": "python", "files": files, "command": ["true"] })
                .to_string(),
        )
    }

    #[test]
    fn plain_names_that_only_look_odd_are_allowed() {
        for path in [
            ".env",
            "...",
            "a.b/c..d",
            "src/.hidden/x",
            "with space.py",
            "ünï.py",
        ] {
            let run = with_files(&serde_json::json!({ path: "x" })).unwrap();
            assert_eq!(run.files[0].path, path);
        }
    }

    #[test]
    fn every_way_out_or_around_the_working_directory_is_refused() {
        for path in ["a/./b", "a/..", "a/", "..", ".", "a\0b", "\\server\\share"] {
            let error = with_files(&serde_json::json!({ path: "x" })).unwrap_err();
            assert_eq!(error, RequestError::BadPath(path.to_owned()), "{path:?}");
        }
    }

    #[test]
    fn the_file_count_and_size_limits_are_inclusive() {
        let files = |count: usize| -> serde_json::Value {
            (0..count)
                .map(|i| (format!("f{i}"), serde_json::Value::from("x")))
                .collect::<serde_json::Map<_, _>>()
                .into()
        };
        assert_eq!(
            with_files(&files(MAX_FILES)).unwrap().files.len(),
            MAX_FILES
        );
        assert_eq!(
            with_files(&files(MAX_FILES + 1)),
            Err(RequestError::TooManyFiles)
        );

        let half = "x".repeat(MAX_FILE_BYTES / 2);
        let exact = serde_json::json!({ "a": half, "b": half });
        assert_eq!(with_files(&exact).unwrap().files.len(), 2);
        let over = serde_json::json!({ "a": half, "b": format!("{half}x") });
        assert_eq!(with_files(&over), Err(RequestError::TooLarge));
    }

    #[test]
    fn the_size_limit_counts_bytes_not_characters() {
        // "é" is two bytes in UTF-8.
        let contents = "é".repeat(MAX_FILE_BYTES / 2 + 1);
        assert_eq!(
            with_files(&serde_json::json!({ "a": contents })),
            Err(RequestError::TooLarge)
        );
    }

    #[test]
    fn each_limit_takes_its_ends_and_refuses_one_past_them() {
        let limits = |limits: serde_json::Value| {
            request(
                &serde_json::json!({ "image": "python", "command": ["true"], "limits": limits })
                    .to_string(),
            )
        };
        for (name, low, high) in [("cpus", 1, 4), ("memoryMb", 128, 4096), ("seconds", 1, 300)] {
            for ok in [low, high] {
                limits(serde_json::json!({ name: ok })).unwrap();
            }
            for bad in [low - 1, high + 1] {
                assert_eq!(
                    limits(serde_json::json!({ name: bad })),
                    Err(RequestError::OutOfBounds {
                        limit: name,
                        min: low,
                        max: high
                    }),
                    "{name} {bad}"
                );
            }
        }
    }

    #[test]
    fn a_limit_too_big_for_its_type_or_negative_is_refused_when_read() {
        for limits in [
            r#"{"cpus":256}"#,
            r#"{"cpus":-1}"#,
            r#"{"memoryMb":4294967296}"#,
            r#"{"seconds":1.5}"#,
            r#"{"gpu":1}"#,
        ] {
            let json = format!(r#"{{"image":"python","command":["true"],"limits":{limits}}}"#);
            assert!(
                serde_json::from_str::<RunRequest>(&json).is_err(),
                "{limits}"
            );
        }
    }

    #[test]
    fn the_image_is_trimmed_and_the_command_kept_as_given() {
        let run =
            request(r#"{"image":"  python:3 \n","command":["sh","-c","echo  hi"," "]}"#).unwrap();
        assert_eq!(run.image, "python:3");
        assert_eq!(run.command, ["sh", "-c", "echo  hi", " "]);
    }

    #[test]
    fn errors_say_what_is_wrong_in_words() {
        assert_eq!(RequestError::TooManyFiles.to_string(), "more than 64 files");
        assert_eq!(
            RequestError::TooLarge.to_string(),
            "the files are larger than 2048 KB together"
        );
        assert_eq!(
            RequestError::OutOfBounds {
                limit: "cpus",
                min: 1,
                max: 4
            }
            .to_string(),
            "cpus must be between 1 and 4"
        );
        assert_eq!(
            RequestError::BadPath("../x".into()).to_string(),
            r#""../x" is not a plain relative file path"#
        );
    }

    #[test]
    fn an_outcome_is_written_in_the_engine_s_field_names() {
        let outcome = Outcome {
            exit: None,
            stdout: "o".into(),
            stderr: "e".into(),
            truncated: true,
            timed_out: true,
            millis: 7,
        };
        assert_eq!(
            serde_json::to_value(&outcome).unwrap(),
            serde_json::json!({ "exit": null, "stdout": "o", "stderr": "e", "truncated": true, "timedOut": true, "millis": 7 })
        );
    }
}
