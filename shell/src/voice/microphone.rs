//! The default microphone through cpal, as mono f32 chunks at the device's own rate.
//!
//! A cpal stream may not move between threads on every platform, so one thread owns it from
//! start to end. That thread closes it when asked to stop or when nobody reads the audio anymore.

use super::listen::Audio;
use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use cpal::{ErrorKind, FromSample, SampleFormat, SizedSample, Stream, StreamConfig};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, Receiver, Sender};
use std::thread;
use std::time::Duration;

/// Opens the microphone. Audio flows until `stop` is set or the receiver is dropped.
pub fn open(stop: Arc<AtomicBool>) -> Result<(Receiver<Audio>, u32), String> {
    let (opened, result) = mpsc::channel();
    thread::spawn(move || {
        let (send, receive) = mpsc::channel();
        let unread = Arc::new(AtomicBool::new(false));
        match start(send, unread.clone()) {
            Ok((stream, rate)) => {
                let _ = opened.send(Ok((receive, rate)));
                while !stop.load(Ordering::Relaxed) && !unread.load(Ordering::Relaxed) {
                    thread::sleep(Duration::from_millis(30));
                }
                drop(stream);
            }
            Err(problem) => {
                let _ = opened.send(Err(problem));
            }
        }
    });
    result
        .recv()
        .unwrap_or_else(|_| Err("The microphone could not be opened.".into()))
}

fn start(send: Sender<Audio>, unread: Arc<AtomicBool>) -> Result<(Stream, u32), String> {
    let device = cpal::default_host()
        .default_input_device()
        .ok_or("No microphone was found. Connect one and try again.")?;
    let supported = device
        .default_input_config()
        .map_err(|error| problem(&error))?;
    let config = supported.config();
    #[expect(
        clippy::wildcard_enum_match_arm,
        reason = "every other format, including ones cpal adds later, is one Flawlezz cannot read"
    )]
    let stream = match supported.sample_format() {
        SampleFormat::F32 => build::<f32>(&device, &config, send, unread),
        SampleFormat::I16 => build::<i16>(&device, &config, send, unread),
        SampleFormat::U16 => build::<u16>(&device, &config, send, unread),
        SampleFormat::I32 => build::<i32>(&device, &config, send, unread),
        SampleFormat::I8 => build::<i8>(&device, &config, send, unread),
        SampleFormat::U8 => build::<u8>(&device, &config, send, unread),
        SampleFormat::F64 => build::<f64>(&device, &config, send, unread),
        other => {
            return Err(format!(
                "The microphone gives audio in a format Flawlezz cannot read ({other})."
            ));
        }
    }
    .map_err(|error| problem(&error))?;
    stream.play().map_err(|error| problem(&error))?;
    Ok((stream, config.sample_rate))
}

fn build<T>(
    device: &cpal::Device,
    config: &StreamConfig,
    send: Sender<Audio>,
    unread: Arc<AtomicBool>,
) -> Result<Stream, cpal::Error>
where
    T: SizedSample,
    f32: FromSample<T>,
{
    let channels = usize::from(config.channels).max(1);
    let failures = send.clone();
    device.build_input_stream::<T, _, _>(
        *config,
        move |data: &[T], _| {
            let mono = data
                .chunks(channels)
                .map(|frame| {
                    frame
                        .iter()
                        .map(|sample| sample.to_sample::<f32>())
                        .sum::<f32>()
                        / frame.len() as f32
                })
                .collect();
            if send.send(Audio::Samples(mono)).is_err() {
                unread.store(true, Ordering::Relaxed);
            }
        },
        move |error| {
            if !matches!(
                error.kind(),
                ErrorKind::Xrun | ErrorKind::DeviceChanged | ErrorKind::RealtimeDenied
            ) {
                let _ = failures.send(Audio::Failed(problem(&error)));
            }
        },
        None,
    )
}

/// Says what went wrong with the microphone in words for the learner.
fn problem(error: &cpal::Error) -> String {
    match error.kind() {
        ErrorKind::PermissionDenied => not_allowed(),
        ErrorKind::DeviceBusy => {
            "Another app is using the microphone. Close it and try again.".into()
        }
        ErrorKind::DeviceNotAvailable | ErrorKind::StreamInvalidated => {
            "The microphone was disconnected.".into()
        }
        _ => format!("The microphone stopped working ({error})."),
    }
}

/// Where the learner allows the microphone on this system.
pub fn not_allowed() -> String {
    let settings = if cfg!(target_os = "macos") {
        "System Settings, Privacy & Security, Microphone"
    } else if cfg!(target_os = "windows") {
        "Settings, Privacy & security, Microphone"
    } else {
        "your system's sound or privacy settings"
    };
    format!("Flawlezz may not use the microphone. Allow it in {settings}, then try again.")
}
