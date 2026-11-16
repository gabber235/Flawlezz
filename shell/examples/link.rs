//! Pairs a phone link with a Mac link on this computer, over the real network (public relays
//! and lookup by key), in front of a running engine, and prints where the phone serves it.
//!
//! cargo run --example link -- <engine port> <engine token> <state dir>
//!
//! Run it again with the same state dir and it reconnects by key alone, as a phone does after
//! pairing. Point the screen at the printed address to use the engine through the link.

use flawlezz_lib::link::{Reach, mac::MacLink, phone::PhoneLink};
use std::net::SocketAddr;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::Instant;

#[tokio::main]
async fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [port, token, dir] = args.as_slice() else {
        return Err("usage: link <engine port> <engine token> <state dir>".into());
    };
    let engine: SocketAddr = (
        [127, 0, 0, 1],
        port.parse::<u16>().map_err(|e| e.to_string())?,
    )
        .into();
    let token = token.clone();
    let dir = PathBuf::from(dir);

    let mac = MacLink::start(
        &dir.join("mac"),
        "Test Mac".into(),
        Reach::Everywhere,
        Arc::new(move || Some((engine, token.clone()))),
        Arc::new(|phones| println!("mac: phones {phones:?}")),
    )
    .await?;
    let started = Instant::now();
    let phone = PhoneLink::start(
        &dir.join("phone"),
        "Test phone".into(),
        Reach::Everywhere,
        Arc::new(move |state| println!("phone after {:?}: {state:?}", started.elapsed())),
    )
    .await?;

    if dir.join("paired").exists() {
        println!("reconnecting by key");
    } else {
        let state = phone.pair(&mac.offer().await.to_uri()).await?;
        println!("paired: {state:?}");
        std::fs::write(dir.join("paired"), "").map_err(|e| e.to_string())?;
    }
    tokio::signal::ctrl_c().await.map_err(|e| e.to_string())
}
