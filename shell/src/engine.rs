//! Starts the engine sidecar and tells the screen where it listens.
//!
//! The engine is a separate process. The shell gives it a fresh random token, reads its one
//! ready line from stdout, and keeps its stdin open: when the shell exits for any reason,
//! stdin closes and the engine exits too.

use serde::{Deserialize, Serialize};
use std::sync::Mutex;
use tauri::{AppHandle, Manager, State};
use tauri_plugin_shell::{
    ShellExt,
    process::{CommandChild, CommandEvent},
};
use tokio::sync::watch;

/// Where the engine listens and the token it requires. Sent to the screen as-is.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct EngineAddress {
    pub url: String,
    pub token: String,
}

/// The engine's state as the screen sees it: not ready yet, ready, or failed to start.
type Startup = Option<Result<EngineAddress, String>>;

/// Owns the engine process for the app's lifetime.
pub struct Engine {
    startup: watch::Receiver<Startup>,
    child: Mutex<Option<CommandChild>>,
}

impl Engine {
    /// Spawns the engine. Failures to spawn are reported to the screen, not raised here.
    pub fn start(app: &AppHandle) -> Engine {
        let (report, startup) = watch::channel(None);
        let token = random_token();
        let spawned = app
            .path()
            .app_data_dir()
            .map_err(|error| error.to_string())
            .and_then(|data_dir| {
                app.shell()
                    .sidecar("flawlezz-engine")
                    .map(|command| {
                        command
                            .env("FLAWLEZZ_ENGINE_TOKEN", &token)
                            .env("FLAWLEZZ_DATA_DIR", data_dir)
                    })
                    .and_then(tauri_plugin_shell::process::Command::spawn)
                    .map_err(|error| error.to_string())
            });

        let child = match spawned {
            Ok((events, child)) => {
                tauri::async_runtime::spawn(watch_output(events, token, report));
                Some(child)
            }
            Err(error) => {
                let message = format!("could not start the engine: {error}");
                crate::journal::problem(&message);
                // Sending fails only once every receiver is gone, and the Engine below keeps one.
                drop(report.send(Some(Err(message))));
                None
            }
        };
        Engine {
            startup,
            child: Mutex::new(child),
        }
    }

    /// Where the engine listens and its token, once it is up.
    pub fn current(&self) -> Option<(std::net::SocketAddr, String)> {
        let startup = self.startup.borrow();
        let address = startup.as_ref()?.as_ref().ok()?;
        let port = address.url.rsplit(':').next()?.parse().ok()?;
        Some((
            std::net::SocketAddr::from(([127, 0, 0, 1], port)),
            address.token.clone(),
        ))
    }

    /// Stops the engine now instead of waiting for it to notice its stdin closed.
    pub fn stop(&self) {
        if let Some(child) = self.child.lock().expect("engine child lock").take() {
            let _ = child.kill();
        }
    }
}

async fn watch_output(
    mut events: tauri::async_runtime::Receiver<CommandEvent>,
    token: String,
    report: watch::Sender<Startup>,
) {
    let mut pending = String::new();
    while let Some(event) = events.recv().await {
        match event {
            CommandEvent::Stdout(bytes) => {
                pending.push_str(&String::from_utf8_lossy(&bytes));
                while let Some(end) = pending.find('\n') {
                    let line: String = pending.drain(..=end).collect();
                    if let Some(port) = parse_ready(&line) {
                        let address = EngineAddress {
                            url: format!("http://127.0.0.1:{port}"),
                            token: token.clone(),
                        };
                        let _ = report.send(Some(Ok(address)));
                    }
                }
            }
            // The engine journals its own problems; stderr also carries what it cannot, such as a crash.
            CommandEvent::Stderr(bytes) => {
                let text = String::from_utf8_lossy(&bytes);
                eprint!("engine: {text}");
                crate::journal::record("engine-stderr", serde_json::json!({ "text": text }));
            }
            CommandEvent::Error(error) => crate::journal::problem(format!("engine: {error}")),
            CommandEvent::Terminated(status) => {
                let message = format!(
                    "the engine stopped (exit code {:?}, signal {:?})",
                    status.code, status.signal
                );
                crate::journal::problem(&message);
                let _ = report.send(Some(Err(message)));
            }
            _ => {}
        }
    }
}

#[derive(Deserialize)]
struct ReadyLine {
    event: String,
    port: u16,
}

/// Reads the engine's ready line, `{"event":"ready","port":N}`. Anything else is not a ready line.
pub fn parse_ready(line: &str) -> Option<u16> {
    let ready: ReadyLine = serde_json::from_str(line.trim()).ok()?;
    (ready.event == "ready" && ready.port != 0).then_some(ready.port)
}

fn random_token() -> String {
    let mut bytes = [0u8; 32];
    getrandom::fill(&mut bytes).expect("the system random source works");
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

/// Answers once the engine is ready, or with why it could not start.
#[tauri::command]
pub async fn engine_address(engine: State<'_, Engine>) -> Result<EngineAddress, String> {
    let mut startup = engine.startup.clone();
    let settled = startup
        .wait_for(Option::is_some)
        .await
        .map_err(|_closed| "the engine never reported".to_string())?;
    settled.clone().expect("waited for Some")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_ready_line() {
        assert_eq!(
            parse_ready("{\"event\":\"ready\",\"port\":51234}\n"),
            Some(51234)
        );
    }

    #[test]
    fn ignores_other_output() {
        assert_eq!(parse_ready("listening soon"), None);
        assert_eq!(parse_ready("{\"event\":\"log\",\"port\":51234}"), None);
        assert_eq!(parse_ready("{\"event\":\"ready\",\"port\":0}"), None);
        assert_eq!(parse_ready("{\"event\":\"ready\",\"port\":99999}"), None);
    }

    #[test]
    fn tokens_are_long_and_fresh() {
        let (a, b) = (random_token(), random_token());
        assert_eq!(a.len(), 64);
        assert_ne!(a, b);
    }
}
