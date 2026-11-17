//! One listening turn: audio in at any rate, the turn's text and a level out.
//!
//! Two threads, so a slow decode never delays the level the screen draws: the pump resamples to
//! 16 kHz and measures the level; the recognizer thread takes everything that arrived since its
//! last pass in one go, so a recognizer slower than real time skips ahead instead of lagging.

use std::path::PathBuf;
use std::sync::mpsc::{self, Receiver};
use std::thread::{self, JoinHandle};

/// The rate every recognizer hears.
pub const RATE: u32 = 16_000;

/// Level updates per second of audio.
const LEVELS_PER_SECOND: u32 = 15;

/// Turns 16 kHz mono audio into the text of one turn.
pub trait Recognizer: Send {
    /// Takes the next audio; returns the whole turn's text when the recognizer has new text.
    fn hear(&mut self, samples: &[f32]) -> Result<Option<String>, String>;
    /// Ends the turn and returns the final text.
    fn finish(&mut self) -> Result<Option<String>, String>;
}

/// Creates the recognizer on its own thread, so loading a model does not hold up the microphone.
pub type Opener = Box<dyn FnOnce() -> Result<Box<dyn Recognizer>, String> + Send>;

/// Mono audio at the source's rate, or why the source failed.
pub enum Audio {
    Samples(Vec<f32>),
    Failed(String),
}

#[derive(Clone, Debug, PartialEq)]
pub enum Event {
    /// The whole turn so far; only sent when it changed.
    Heard(String),
    /// Loudness from 0 to 1.
    Level(f32),
    /// The turn ended, with a problem for the learner when it failed. Always the last event.
    Stopped(Option<String>),
}

/// Listens until `audio` closes or fails. Dropping `audio` on a recognizer failure tells the source to stop.
///
/// With `turns`, the turn's audio is saved there once it ends, so a recognizer glitch can be replayed.
pub fn listen(
    open: Opener,
    audio: Receiver<Audio>,
    rate: u32,
    turns: Option<PathBuf>,
    report: impl Fn(Event) + Send + Sync + 'static,
) -> JoinHandle<()> {
    thread::spawn(move || {
        let report = std::sync::Arc::new(report);
        let (to_recognizer, from_pump) = mpsc::channel::<Vec<f32>>();
        let recognizer_report = report.clone();
        let recognizing = thread::spawn(move || recognize(open, &from_pump, &*recognizer_report));

        let mut resampler = Resampler::new(rate, RATE);
        let mut level = Level::new(rate);
        let mut problem = None;
        let mut heard = Vec::new();
        for chunk in audio.iter() {
            match chunk {
                Audio::Samples(samples) => {
                    if let Some(value) = level.push(&samples) {
                        report(Event::Level(value));
                    }
                    if to_recognizer.send(resampler.push(&samples)).is_err() {
                        break;
                    }
                    if turns.is_some() {
                        heard.extend(samples);
                    }
                }
                Audio::Failed(why) => {
                    problem = Some(why);
                    break;
                }
            }
        }
        drop(audio);
        drop(to_recognizer);
        let outcome = recognizing
            .join()
            .unwrap_or_else(|_| Err("The speech recognizer crashed.".into()));
        report(Event::Stopped(problem.or(outcome.err())));
        // After the screen heard the ending, so saving never delays it.
        if let Some(dir) = turns {
            super::turns::keep(&dir, rate, &heard);
        }
    })
}

fn recognize(
    open: Opener,
    audio: &Receiver<Vec<f32>>,
    report: &dyn Fn(Event),
) -> Result<(), String> {
    let mut recognizer = open()?;
    let mut last = String::new();
    let mut tell = |text: Option<String>| {
        if let Some(text) = text
            && text != last
        {
            last.clone_from(&text);
            report(Event::Heard(text));
        }
    };
    while let Ok(mut samples) = audio.recv() {
        while let Ok(more) = audio.try_recv() {
            samples.extend(more);
        }
        tell(recognizer.hear(&samples)?);
    }
    tell(recognizer.finish()?);
    Ok(())
}

/// Converts between rates by averaging the input over each output sample's span.
///
/// The averaging is a crude low pass, enough to keep aliasing out of speech going down to 16 kHz.
pub struct Resampler {
    step: f64,
    position: f64,
    sum: f64,
    count: u32,
    previous: f32,
}

impl Resampler {
    pub fn new(from: u32, to: u32) -> Resampler {
        Resampler {
            step: f64::from(from) / f64::from(to),
            position: 0.0,
            sum: 0.0,
            count: 0,
            previous: 0.0,
        }
    }

    pub fn push(&mut self, input: &[f32]) -> Vec<f32> {
        if self.step == 1.0 {
            return input.to_vec();
        }
        let mut output = Vec::with_capacity((input.len() as f64 / self.step) as usize + 1);
        if self.step < 1.0 {
            // Upsampling: interpolate between neighbours.
            for &sample in input {
                while self.position < 1.0 {
                    output.push(self.previous + (sample - self.previous) * self.position as f32);
                    self.position += self.step;
                }
                self.position -= 1.0;
                self.previous = sample;
            }
            return output;
        }
        for &sample in input {
            self.sum += f64::from(sample);
            self.count += 1;
            self.position += 1.0;
            if self.position >= self.step {
                output.push((self.sum / f64::from(self.count)) as f32);
                self.position -= self.step;
                self.sum = 0.0;
                self.count = 0;
            }
        }
        output
    }
}

/// Root mean square loudness over windows of 1/15 s, mapped from -50 dB..-10 dB onto 0..1.
struct Level {
    window: usize,
    sum: f64,
    count: usize,
}

impl Level {
    fn new(rate: u32) -> Level {
        Level {
            window: (rate / LEVELS_PER_SECOND).max(1) as usize,
            sum: 0.0,
            count: 0,
        }
    }

    /// Returns the level of the window that just completed, if one did.
    fn push(&mut self, samples: &[f32]) -> Option<f32> {
        let mut completed = None;
        for &sample in samples {
            self.sum += f64::from(sample) * f64::from(sample);
            self.count += 1;
            if self.count == self.window {
                let rms = (self.sum / self.count as f64).sqrt();
                let decibels = 20.0 * rms.max(1e-9).log10();
                completed = Some(((decibels + 50.0) / 40.0).clamp(0.0, 1.0) as f32);
                self.sum = 0.0;
                self.count = 0;
            }
        }
        completed
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resampling_keeps_duration() {
        for from in [8_000, 16_000, 44_100, 48_000] {
            let mut resampler = Resampler::new(from, RATE);
            let mut total = 0;
            for _ in 0..100 {
                total += resampler.push(&vec![0.5; from as usize / 100]).len();
            }
            assert!(
                (i64::try_from(total).unwrap() - i64::from(RATE)).abs() <= 2,
                "{from} Hz gave {total} samples"
            );
        }
    }

    #[test]
    fn resampling_keeps_a_steady_signal() {
        let output = Resampler::new(48_000, RATE).push(&[0.25; 480]);
        assert!(output.iter().all(|&sample| (sample - 0.25).abs() < 1e-6));
    }

    #[test]
    fn level_reports_fifteen_times_a_second() {
        let mut level = Level::new(48_000);
        let reports = (0..100).filter_map(|_| level.push(&[0.1; 480])).count();
        assert_eq!(reports, 15);
        assert_eq!(Level::new(RATE).push(&[0.0; 2000]), Some(0.0));
        assert_eq!(Level::new(RATE).push(&[1.0; 2000]), Some(1.0));
    }

    struct Echo {
        heard: usize,
    }

    impl Recognizer for Echo {
        fn hear(&mut self, samples: &[f32]) -> Result<Option<String>, String> {
            self.heard += samples.len();
            Ok(Some(if self.heard < RATE as usize {
                "one".into()
            } else {
                "one two".into()
            }))
        }
        fn finish(&mut self) -> Result<Option<String>, String> {
            Ok(Some("one two".into()))
        }
    }

    fn run(open: Opener, audio: Vec<Audio>) -> Vec<Event> {
        let (send, receive) = mpsc::channel();
        for chunk in audio {
            send.send(chunk).unwrap();
        }
        drop(send);
        let events = std::sync::Arc::new(std::sync::Mutex::new(Vec::new()));
        let sink = events.clone();
        listen(open, receive, RATE, None, move |event| {
            sink.lock().unwrap().push(event);
        })
        .join()
        .unwrap();
        let events = events.lock().unwrap().clone();
        events
            .into_iter()
            .filter(|event| !matches!(event, Event::Level(_)))
            .collect()
    }

    #[test]
    fn reports_each_change_once_then_stops() {
        let audio = (0..20).map(|_| Audio::Samples(vec![0.0; 1600])).collect();
        let events = run(Box::new(|| Ok(Box::new(Echo { heard: 0 }))), audio);
        assert_eq!(events.last(), Some(&Event::Stopped(None)));
        let heard: Vec<_> = events
            .iter()
            .filter_map(|event| {
                if let Event::Heard(text) = event {
                    Some(text.as_str())
                } else {
                    None
                }
            })
            .collect();
        assert!(
            heard == ["one", "one two"] || heard == ["one two"],
            "{heard:?}"
        );
    }

    #[test]
    fn a_failed_source_or_recognizer_stops_with_its_problem() {
        let events = run(
            Box::new(|| Ok(Box::new(Echo { heard: 0 }))),
            vec![Audio::Failed("The microphone went away.".into())],
        );
        assert_eq!(
            events.last(),
            Some(&Event::Stopped(Some("The microphone went away.".into())))
        );
        let events = run(
            Box::new(|| Err("The model is missing.".into())),
            vec![Audio::Samples(vec![0.0; 160])],
        );
        assert_eq!(
            events,
            [Event::Stopped(Some("The model is missing.".into()))]
        );
    }
}
