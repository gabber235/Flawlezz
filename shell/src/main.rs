//! Starts the Flawlezz app on a computer.
// Keeps a console window from opening next to the app on Windows release builds.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() -> tauri::Result<()> {
    // Without the app there is nothing to show the learner; the journal keeps why, beside stderr.
    flawlezz_lib::run().inspect_err(|error| {
        flawlezz_lib::journal::problem(format!("the app could not be built: {error}"));
    })
}
