//! Apple's on device speech (SpeechAnalyzer, macOS 26 and later), bridged from swift/AppleSpeech.swift.
//!
//! Swift reports text from its own threads through a C callback; the callback forwards it into a
//! channel that `hear` drains, so Rust sees results in order on the recognizer thread.
#![expect(
    unsafe_code,
    reason = "this module is the bridge to the Swift library; every unsafe block states its safety"
)]

use super::listen::Recognizer;
use std::ffi::{CStr, CString, c_char, c_void};
use std::sync::mpsc::{self, Receiver, Sender};

type Report = extern "C" fn(*mut c_void, *const c_char, i32);

unsafe extern "C" {
    fn flawlezz_apple_speech_available() -> bool;
    fn flawlezz_microphone_allowed() -> bool;
    fn flawlezz_apple_speech_start(
        locale: *const c_char,
        context: *mut c_void,
        report: Report,
    ) -> *mut c_void;
    fn flawlezz_apple_speech_feed(handle: *mut c_void, samples: *const f32, count: isize);
    fn flawlezz_apple_speech_finish(handle: *mut c_void);
}

/// Whether this Mac can run Apple speech.
pub fn available() -> bool {
    // SAFETY: takes no arguments and only reads system state.
    unsafe { flawlezz_apple_speech_available() }
}

/// Asks for the microphone the first time; blocks while the system dialog is open.
pub fn microphone_allowed() -> bool {
    // SAFETY: takes no arguments; blocks this thread only.
    unsafe { flawlezz_microphone_allowed() }
}

enum Said {
    Text(String),
    Problem(String),
}

extern "C" fn report(context: *mut c_void, text: *const c_char, kind: i32) {
    if context.is_null() || text.is_null() {
        return;
    }
    // SAFETY: `context` is the Sender boxed in `AppleSpeech::start`, alive until after finish
    // returns; `text` is a NUL terminated string Swift keeps alive for this call.
    let (sender, text) = unsafe {
        (
            &*(context as *const Sender<Said>),
            CStr::from_ptr(text).to_string_lossy().into_owned(),
        )
    };
    let said = if kind == 0 {
        Said::Text(text)
    } else {
        Said::Problem(text)
    };
    // Sending fails only once the turn has ended and nobody reads the channel; text that
    // arrives that late is not wanted.
    drop(sender.send(said));
}

pub struct AppleSpeech {
    handle: *mut c_void,
    context: *mut Sender<Said>,
    said: Receiver<Said>,
}

// SAFETY: the Swift session guards its own state with a lock, and the recognizer thread is the
// only caller of feed and finish.
unsafe impl Send for AppleSpeech {}

impl AppleSpeech {
    /// Starts a turn in `locale` (a BCP 47 tag), or the Mac's language when empty.
    pub fn start(locale: &str) -> Result<AppleSpeech, String> {
        let (sender, said) = mpsc::channel();
        let context = Box::into_raw(Box::new(sender));
        let locale =
            CString::new(locale).map_err(|_nul| "The language name is not valid.".to_string())?;
        // SAFETY: `locale` outlives the call; `context` stays valid until Drop frees it.
        let handle =
            unsafe { flawlezz_apple_speech_start(locale.as_ptr(), context.cast(), report) };
        let speech = AppleSpeech {
            handle,
            context,
            said,
        };
        if handle.is_null() {
            return Err(speech
                .problem()
                .unwrap_or_else(|| "Apple speech could not start.".into()));
        }
        Ok(speech)
    }

    fn problem(&self) -> Option<String> {
        self.said.try_iter().find_map(|said| {
            if let Said::Problem(text) = said {
                Some(text)
            } else {
                None
            }
        })
    }

    /// The newest text since the last call, or the first problem.
    fn latest(&self) -> Result<Option<String>, String> {
        let mut latest = None;
        for said in self.said.try_iter() {
            match said {
                Said::Text(text) => latest = Some(text),
                Said::Problem(text) => return Err(text),
            }
        }
        Ok(latest)
    }

    fn end(&mut self) {
        if !self.handle.is_null() {
            // SAFETY: the handle came from start and is used once here; Swift frees it.
            unsafe { flawlezz_apple_speech_finish(self.handle) };
            self.handle = std::ptr::null_mut();
        }
    }
}

impl Recognizer for AppleSpeech {
    fn hear(&mut self, samples: &[f32]) -> Result<Option<String>, String> {
        if !samples.is_empty() {
            let count = isize::try_from(samples.len())
                .map_err(|_too_long| "Too many samples at once for Apple speech.".to_string())?;
            // SAFETY: the handle is live until `end`; Swift copies the samples before returning.
            unsafe {
                flawlezz_apple_speech_feed(self.handle, samples.as_ptr(), count);
            }
        }
        self.latest()
    }

    fn finish(&mut self) -> Result<Option<String>, String> {
        self.end();
        self.latest()
    }
}

impl Drop for AppleSpeech {
    fn drop(&mut self) {
        self.end();
        // SAFETY: Swift makes no more callbacks once finish returned or start failed.
        drop(unsafe { Box::from_raw(self.context) });
    }
}
