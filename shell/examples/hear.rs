//! Feeds a WAV file through a recognizer the way the microphone would, at real time pace, and
//! prints every text change with its time. Proves a recognizer works without a microphone.
//!
//! cargo run --example hear -- <apple|fluid> <file.wav> [locale]
//! cargo run --example hear -- download fluid
//!
//! Model files live in FLAWLEZZ_DATA_DIR (the app's data folder when pointed there).

use flawlezz_lib::voice::{self, Audio, Event, RecognizerId};
use std::error::Error;
use std::path::PathBuf;
use std::sync::mpsc;
use std::thread;
use std::time::{Duration, Instant};

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let data_dir = PathBuf::from(
        std::env::var("FLAWLEZZ_DATA_DIR")
            .map_err(|_unset| "set FLAWLEZZ_DATA_DIR to the folder for model files")?,
    );
    let id = |name: &str| {
        serde_json::from_value::<RecognizerId>(serde_json::Value::String(name.into()))
            .map_err(|error| format!("{name} is not apple or fluid: {error}"))
    };
    let [first, second, ..] = args.as_slice() else {
        return Err("usage: hear <apple|fluid> <file.wav> [locale], or hear download fluid".into());
    };

    if first == "download" {
        let started = Instant::now();
        let mut shown = -1.0;
        voice::download(id(second)?, &data_dir, |done, total| {
            if done - shown >= 50.0 || done == total {
                println!("{done} of {total} MB");
                shown = done;
            }
        })
        .map_err(|problem| format!("download failed: {problem}"))?;
        println!("downloaded in {:.1} s", started.elapsed().as_secs_f64());
        return Ok(());
    }

    let recognizer = id(first)?;
    let (mono, rate) = read_mono(second)?;
    let seconds = mono.len() as f64 / f64::from(rate);
    println!("{recognizer:?}: {seconds:.1} s of audio at {rate} Hz");

    let (send, audio) = mpsc::channel();
    let started = Instant::now();
    let feeder = thread::spawn(move || {
        let chunk = rate as usize / 100;
        for (index, piece) in mono.chunks(chunk).enumerate() {
            let due = Duration::from_secs_f64((index * chunk) as f64 / f64::from(rate));
            if let Some(wait) = due.checked_sub(started.elapsed()) {
                thread::sleep(wait);
            }
            if send.send(Audio::Samples(piece.to_vec())).is_err() {
                break;
            }
        }
        Instant::now()
    });

    let locale = args.get(2).cloned().unwrap_or_default();
    let open = voice::opener(recognizer, &data_dir, &locale, voice::Loaded::default());
    let open: voice::Opener = Box::new(move || {
        let opening = Instant::now();
        let opened = open();
        println!(
            "recognizer ready in {:.2} s",
            opening.elapsed().as_secs_f64()
        );
        opened
    });
    let (events, received) = mpsc::channel();
    let listening = voice::listen(open, audio, rate, None, move |event| {
        let _ = events.send((started.elapsed(), event));
    });
    let mut last = String::new();
    let mut levels = 0;
    for (at, event) in received {
        match event {
            Event::Heard(text) => {
                println!("{:6.2} s  {text}", at.as_secs_f64());
                last = text;
            }
            Event::Level(_) => levels += 1,
            Event::Stopped(problem) => {
                let audio_end = feeder
                    .join()
                    .map_err(|_panic| "the audio feeder panicked")?
                    .duration_since(started)
                    .as_secs_f64();
                println!(
                    "stopped {:.2} s after the audio ended; problem: {problem:?}",
                    at.as_secs_f64() - audio_end
                );
                break;
            }
        }
    }
    listening
        .join()
        .map_err(|_panic| "the listening thread panicked")?;
    println!(
        "levels: {levels} ({:.1} per second)",
        f64::from(levels) / seconds
    );
    println!("final: {last}");
    Ok(())
}

/// Reads a WAV file as mono samples, with its sample rate.
fn read_mono(path: &str) -> Result<(Vec<f32>, u32), Box<dyn Error>> {
    let mut reader = hound::WavReader::open(path)
        .map_err(|error| format!("{path} is no readable WAV file: {error}"))?;
    let spec = reader.spec();
    let channels = usize::from(spec.channels);
    let samples: Vec<f32> = match spec.sample_format {
        hound::SampleFormat::Float => reader.samples::<f32>().collect::<Result<_, _>>()?,
        hound::SampleFormat::Int => {
            let scale = (1_i64 << (spec.bits_per_sample - 1)) as f32;
            reader
                .samples::<i32>()
                .map(|sample| sample.map(|value| value as f32 / scale))
                .collect::<Result<_, _>>()?
        }
    };
    let mono = samples
        .chunks(channels)
        .map(|frame| frame.iter().sum::<f32>() / channels as f32)
        .collect();
    Ok((mono, spec.sample_rate))
}
