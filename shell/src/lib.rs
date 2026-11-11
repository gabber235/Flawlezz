mod engine;
pub mod voice;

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
            app.manage(voice::Voice::new(app.handle()));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            engine::engine_address,
            voice::voice_recognizers,
            voice::voice_choose,
            voice::voice_download,
            voice::voice_start,
            voice::voice_stop
        ])
        .build(tauri::generate_context!())
        .expect("the app could be built")
        .run(|app, event| {
            if let RunEvent::Exit = event {
                app.state::<Engine>().stop();
            }
        });
}
