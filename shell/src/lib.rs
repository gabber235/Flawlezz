//! The Flawlezz app shell: the Tauri app around the screen, with the engine sidecar, the phone
//! link and voice on the computer, and the link to the Mac's engine on the phone.
#![cfg_attr(
    test,
    expect(
        dead_code_pub_in_binary,
        reason = "the unit test binary has no caller for the app's pub items (main.rs, the hear example and Tauri's command tables call them), and rustc takes this lint only for a whole crate"
    )
)]

#[cfg(desktop)]
mod engine;
pub mod link;
#[cfg(desktop)]
pub mod voice;

/// The host page of a visual's sandboxed frame. The app's policy forbids inline scripts and a
/// srcdoc frame would inherit it, so the frame loads this page from the `visual` scheme, where
/// only the page's own policy applies (screen/public/visual-frame.html says what it allows).
const VISUAL_FRAME: &str = include_str!("../../screen/public/visual-frame.html");

/// Serves the visual frame's host page on the `visual` scheme, for any path.
fn visual_frame() -> tauri::http::Response<Vec<u8>> {
    use tauri::http::header::{CONTENT_TYPE, HeaderValue};

    let mut response = tauri::http::Response::new(VISUAL_FRAME.as_bytes().to_vec());
    response.headers_mut().insert(
        CONTENT_TYPE,
        HeaderValue::from_static("text/html; charset=utf-8"),
    );
    response
}

/// Where the screen loads a visual frame's host page from: the `visual` scheme, which Tauri
/// spells `http://visual.localhost` on Windows and Android.
#[tauri::command]
const fn visual_frame_address() -> &'static str {
    if cfg!(any(windows, target_os = "android")) {
        "http://visual.localhost/"
    } else {
        "visual://localhost/"
    }
}

/// Builds and runs the Flawlezz app. On a computer it starts the engine and lets phones pair;
/// on a phone it reaches the engine on the paired Mac.
#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    #[cfg(desktop)]
    desktop();
    #[cfg(mobile)]
    mobile();
}

#[cfg(desktop)]
fn desktop() {
    use engine::Engine;
    use tauri::{Manager, RunEvent};

    tauri::Builder::default()
        .plugin(tauri_plugin_shell::init())
        .plugin(tauri_plugin_opener::init())
        .register_uri_scheme_protocol("visual", |_ctx, _request| visual_frame())
        .setup(|app| {
            app.manage(Engine::start(app.handle()));
            app.manage(voice::Voice::new(app.handle()));
            link::app::mac::start(app.handle());
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            engine::engine_address,
            visual_frame_address,
            voice::voice_recognizers,
            voice::voice_choose,
            voice::voice_download,
            voice::voice_start,
            voice::voice_stop,
            link::app::mac::phone_offer,
            link::app::mac::phones,
            link::app::mac::phone_forget
        ])
        .build(tauri::generate_context!())
        .expect("the app could be built")
        .run(|app, event| {
            if let RunEvent::Exit = event {
                app.state::<Engine>().stop();
            }
        });
}

#[cfg(mobile)]
fn mobile() {
    tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_barcode_scanner::init())
        .register_uri_scheme_protocol("visual", |_ctx, _request| visual_frame())
        .setup(|app| {
            link::app::phone::start(app.handle());
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            visual_frame_address,
            link::app::phone::link_state,
            link::app::phone::link_pair,
            link::app::phone::link_forget,
            link::app::phone::link_retry
        ])
        .run(tauri::generate_context!())
        .expect("the app could run");
}
