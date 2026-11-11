//! Mac side of the spike.
//!
//!   link-mac serve [internet|internet-mdns|lan-only]
//!   link-mac dial <flz://pair URI> [mode] [id-only|full] [count]
//!
//! State lives in `.state/` next to the workspace (gitignored).

use std::{fs, io::Write, path::PathBuf, sync::{Arc, Mutex}, time::{Duration, SystemTime, UNIX_EPOCH}};

use anyhow::{Context, Result};
use iroh::SecretKey;
use link::{Log, Mode, Pairing, Session};
use serde_json::{Value, json};

fn state_dir() -> PathBuf {
    let d = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../.state");
    fs::create_dir_all(&d).unwrap();
    d
}

fn mac_key() -> Result<SecretKey> {
    let path = state_dir().join("mac.key");
    if let Ok(bytes) = fs::read(&path) {
        let arr: [u8; 32] = bytes.try_into().ok().context("bad key file")?;
        return Ok(SecretKey::from_bytes(&arr));
    }
    let key = SecretKey::generate();
    fs::write(&path, key.to_bytes())?;
    Ok(key)
}

fn now_ms() -> u128 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_millis()
}

fn jsonl_log(name: &str) -> Log {
    let path = state_dir().join("../logs").join(name);
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    let file = Arc::new(Mutex::new(fs::OpenOptions::new().create(true).append(true).open(&path).unwrap()));
    println!("logging to {}", path.display());
    Arc::new(move |mut v: Value| {
        v["ts"] = json!(now_ms());
        println!("{v}");
        writeln!(file.lock().unwrap(), "{v}").ok();
    })
}

#[tokio::main]
async fn main() -> Result<()> {
    tracing_subscriber::fmt()
        .with_env_filter(tracing_subscriber::EnvFilter::try_from_default_env().unwrap_or_else(|_| "warn".into()))
        .with_writer(std::io::stderr)
        .init();
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.first().map(String::as_str) {
        Some("serve") => serve(args.get(1).map(|s| s.parse()).transpose()?.unwrap_or(Mode::InternetMdns)).await,
        Some("dial") => {
            let pairing = Pairing::parse(args.get(1).context("need pair URI")?)?;
            let mode = args.get(2).map(|s| s.parse()).transpose()?.unwrap_or(Mode::Internet);
            let id_only = args.get(3).map(|s| s == "id-only").unwrap_or(true);
            let count = args.get(4).map(|s| s.parse()).transpose()?.unwrap_or(20);
            dial(pairing, mode, id_only, count).await
        }
        _ => {
            eprintln!("usage: link-mac serve [mode] | link-mac dial <uri> [mode] [id-only|full] [count]");
            Ok(())
        }
    }
}

async fn serve(mode: Mode) -> Result<()> {
    let log = jsonl_log("mac-serve.jsonl");
    let ep = link::bind(mode, mac_key()?, true, log.clone()).await?;
    if mode != Mode::LanOnly {
        if tokio::time::timeout(Duration::from_secs(10), ep.online()).await.is_err() {
            log(json!({"ev": "not-online-after-10s"}));
        }
    }
    let pairing = Pairing::of(&ep);
    let uri = pairing.to_uri();
    log(json!({"ev": "serving", "mode": mode, "id": ep.id().to_string(), "uri": uri}));
    let svg = qrcode::QrCode::new(uri.as_bytes())?
        .render::<qrcode::render::svg::Color>()
        .min_dimensions(360, 360)
        .build();
    let qr_path = state_dir().join("pair-qr.svg");
    fs::write(&qr_path, svg)?;
    fs::write(state_dir().join("pair-uri.txt"), &uri)?;
    println!("pair QR written to {}", qr_path.display());
    tokio::select! {
        _ = link::serve(ep.clone(), log.clone()) => {}
        _ = tokio::signal::ctrl_c() => {}
    }
    ep.close().await;
    Ok(())
}

async fn dial(pairing: Pairing, mode: Mode, id_only: bool, count: usize) -> Result<()> {
    let log = jsonl_log("mac-dial.jsonl");
    let ep = link::bind(mode, SecretKey::generate(), false, log.clone()).await?;
    let (mut s, took) = Session::connect(&ep, pairing.target(id_only), Duration::from_secs(20)).await?;
    log(json!({"ev": "dialed", "mode": mode, "id_only": id_only, "connect_ms": took.as_secs_f64()*1000.0, "summary": link::path_summary(&s.conn)}));
    link::watch_paths(s.conn.clone(), "mac".into(), log.clone());
    let mut rtts = vec![];
    let mut lost = 0;
    for _ in 0..count {
        match s.ping(Duration::from_secs(3)).await {
            Ok(d) => rtts.push(d),
            Err(_) => lost += 1,
        }
        tokio::time::sleep(Duration::from_millis(250)).await;
    }
    log(json!({"ev": "stats", "stats": link::stats(&rtts, lost), "summary": link::path_summary(&s.conn)}));
    s.conn.close(0u32.into(), b"done");
    ep.close().await;
    Ok(())
}
