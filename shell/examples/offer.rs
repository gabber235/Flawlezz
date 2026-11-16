//! Offers pairing in front of a running engine, as the Mac app does under Phone, and prints
//! the code to scan or paste. For trying a phone or simulator against a dev engine.
//!
//! cargo run --example offer -- <engine port> <engine token> <state dir>

use flawlezz_lib::link::{Reach, mac::MacLink};
use std::net::SocketAddr;
use std::path::PathBuf;
use std::sync::Arc;

#[tokio::main]
async fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [port, token, dir] = args.as_slice() else {
        return Err("usage: offer <engine port> <engine token> <state dir>".into());
    };
    let engine: SocketAddr = (
        [127, 0, 0, 1],
        port.parse::<u16>().map_err(|e| e.to_string())?,
    )
        .into();
    let token = token.clone();
    let mac = MacLink::start(
        &PathBuf::from(dir),
        "Dev Mac".into(),
        Reach::Everywhere,
        Arc::new(move || Some((engine, token.clone()))),
        Arc::new(|phones| println!("phones {phones:?}")),
    )
    .await?;
    println!("{}", mac.offer().await.to_uri());
    tokio::signal::ctrl_c().await.map_err(|e| e.to_string())
}
