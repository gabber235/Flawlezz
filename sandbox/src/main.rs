//! `flawlezz-sandbox`: the engine's way to run code in a throwaway Linux micro VM.
//!
//! ```text
//! flawlezz-sandbox pull <image> --store <dir>      fetch an image ahead of its first run
//! ```
//!
//! Results go to stdout as one JSON value; failures as `{"error": "..."}` with exit code 1.

use sandbox::registry::HttpRegistry;
use sandbox::store::Store;
use std::path::PathBuf;
use std::process::ExitCode;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let result = match args.first().map(String::as_str) {
        Some("pull") => pull(&args[1..]),
        _ => Err("usage: flawlezz-sandbox pull <image> --store <dir>".to_owned()),
    };
    match result {
        Ok(value) => {
            println!("{value}");
            ExitCode::SUCCESS
        }
        Err(error) => {
            println!("{}", serde_json::json!({ "error": error }));
            ExitCode::FAILURE
        }
    }
}

fn store_dir(args: &[String]) -> Result<PathBuf, String> {
    args.windows(2).find(|pair| pair[0] == "--store").map(|pair| PathBuf::from(&pair[1])).ok_or_else(|| "--store <dir> is required".to_owned())
}

fn pull(args: &[String]) -> Result<serde_json::Value, String> {
    let reference = args.first().filter(|a| !a.starts_with("--")).ok_or("pull needs an image")?;
    let store = Store::new(store_dir(args)?);
    let image = store.image(reference, &HttpRegistry::default()).map_err(|e| e.to_string())?;
    Ok(serde_json::json!({ "root": image.root, "env": image.config.env, "workingDir": image.config.working_dir }))
}
