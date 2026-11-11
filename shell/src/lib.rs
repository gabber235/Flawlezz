mod engine;

use engine::Engine;
use tauri::{Manager, RunEvent};

/// Builds and runs the Flawlezz app: starts the engine, then shows the screen.
#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_shell::init())
        .plugin(tauri_plugin_opener::init())
        .setup(|app| {
            app.manage(Engine::start(app.handle()));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![engine::engine_address])
        .build(tauri::generate_context!())
        .expect("the app could be built")
        .run(|app, event| {
            if let RunEvent::Exit = event {
                app.state::<Engine>().stop();
            }
        });
}
