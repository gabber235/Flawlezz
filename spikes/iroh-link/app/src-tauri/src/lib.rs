//! Phone side of the spike: a thin Tauri command layer over `link`.

use std::{
    fs,
    path::PathBuf,
    sync::{Arc, Mutex},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

use iroh::{Endpoint, SecretKey};
use link::{Log, Mode, Pairing, Session};
use serde_json::{Value, json};
use tauri::{Manager, State};

type Res = Result<Value, String>;

struct Inner {
    secret: SecretKey,
    pairing: Option<Pairing>,
    ep: Option<(Mode, Endpoint)>,
    session: Option<Session>,
}

struct App {
    inner: tokio::sync::Mutex<Inner>,
    log_lines: Arc<Mutex<Vec<Value>>>,
    log: Log,
    state_file: PathBuf,
}

fn now_ms() -> u128 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_millis()
}

fn err(e: impl std::fmt::Display) -> String {
    format!("{e:#}")
}

impl App {
    fn load(dir: PathBuf) -> Self {
        fs::create_dir_all(&dir).ok();
        let state_file = dir.join("state.json");
        let saved: Value = fs::read(&state_file).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or(Value::Null);
        let secret = saved["secret"]
            .as_array()
            .and_then(|a| a.iter().map(|v| v.as_u64().map(|n| n as u8)).collect::<Option<Vec<u8>>>())
            .and_then(|v| <[u8; 32]>::try_from(v).ok())
            .map(|b| SecretKey::from_bytes(&b))
            .unwrap_or_else(SecretKey::generate);
        let pairing = saved["pair"].as_str().and_then(|u| Pairing::parse(u).ok());
        let log_lines: Arc<Mutex<Vec<Value>>> = Default::default();
        let sink = log_lines.clone();
        let log: Log = Arc::new(move |mut v: Value| {
            v["ts"] = json!(now_ms());
            sink.lock().unwrap().push(v);
        });
        let app = Self { inner: tokio::sync::Mutex::new(Inner { secret, pairing, ep: None, session: None }), log_lines, log, state_file };
        app.save_blocking();
        app
    }

    fn save_blocking(&self) {
        let inner = self.inner.try_lock().expect("unlocked at startup");
        Self::save(&self.state_file, &inner);
    }

    fn save(path: &PathBuf, inner: &Inner) {
        let v = json!({"secret": inner.secret.to_bytes().to_vec(), "pair": inner.pairing.as_ref().map(|p| p.to_uri())});
        fs::write(path, v.to_string()).ok();
    }
}

#[tauri::command]
async fn status(app: State<'_, App>) -> Res {
    let inner = app.inner.lock().await;
    Ok(json!({
        "my_id": inner.secret.public().fmt_short().to_string(),
        "pair": inner.pairing.as_ref().map(|p| p.to_uri()),
        "mode": inner.ep.as_ref().map(|(m, _)| *m),
        "connected": inner.session.as_ref().map(|s| s.conn.close_reason().is_none()),
        "summary": inner.session.as_ref().map(|s| link::path_summary(&s.conn)),
    }))
}

#[tauri::command]
async fn pair(app: State<'_, App>, uri: String) -> Res {
    let p = Pairing::parse(&uri).map_err(err)?;
    let mut inner = app.inner.lock().await;
    inner.pairing = Some(p.clone());
    inner.session = None;
    App::save(&app.state_file, &inner);
    (app.log)(json!({"ev": "paired", "mac": p.id.fmt_short().to_string(), "addrs": p.addrs, "relay": p.relay}));
    Ok(json!({"mac": p.id.fmt_short().to_string()}))
}

#[tauri::command]
async fn connect(app: State<'_, App>, mode: Mode, id_only: bool) -> Res {
    let mut inner = app.inner.lock().await;
    let pairing = inner.pairing.clone().ok_or("not paired")?;
    if inner.ep.as_ref().map(|(m, _)| *m) != Some(mode) {
        inner.session = None;
        if let Some((_, old)) = inner.ep.take() {
            old.close().await;
        }
        let ep = link::bind(mode, inner.secret.clone(), false, app.log.clone()).await.map_err(err)?;
        inner.ep = Some((mode, ep));
    }
    let ep = inner.ep.as_ref().unwrap().1.clone();
    inner.session = None;
    let (mut s, took) = Session::connect(&ep, pairing.target(id_only), Duration::from_secs(25)).await.map_err(err)?;
    let out = json!({"ev": "phone-connected", "mode": mode, "id_only": id_only, "connect_ms": took.as_secs_f64() * 1000.0, "summary": link::path_summary(&s.conn)});
    (app.log)(out.clone());
    link::watch_paths(s.conn.clone(), "mac".into(), app.log.clone());
    s.report(out.clone()).await.ok();
    inner.session = Some(s);
    Ok(out)
}

#[tauri::command]
async fn ping_run(app: State<'_, App>, count: usize, interval_ms: u64, label: String) -> Res {
    let mut inner = app.inner.lock().await;
    let s = inner.session.as_mut().ok_or("not connected")?;
    let (mut rtts, mut lost, mut sel) = (vec![], 0, vec![]);
    for _ in 0..count {
        match s.ping(Duration::from_secs(3)).await {
            Ok(d) => rtts.push(d),
            Err(_) => lost += 1,
        }
        let now = link::path_summary(&s.conn).selected;
        if sel.last() != Some(&now) {
            sel.push(now);
        }
        tokio::time::sleep(Duration::from_millis(interval_ms)).await;
    }
    let out = json!({"ev": "phone-stats", "label": label, "stats": link::stats(&rtts, lost), "selected_sequence": sel, "summary": link::path_summary(&s.conn)});
    s.report(out.clone()).await.ok();
    (app.log)(out.clone());
    Ok(out)
}

#[tauri::command]
async fn ping_once(app: State<'_, App>) -> Res {
    let mut inner = app.inner.lock().await;
    let s = inner.session.as_mut().ok_or("not connected")?;
    let d = s.ping(Duration::from_secs(2)).await.map_err(err)?;
    Ok(json!({"ms": d.as_secs_f64() * 1000.0, "selected": link::path_summary(&s.conn).selected}))
}

#[tauri::command]
async fn network_change(app: State<'_, App>) -> Res {
    let inner = app.inner.lock().await;
    if let Some((_, ep)) = &inner.ep {
        ep.network_change().await;
    }
    Ok(Value::Null)
}

#[tauri::command]
async fn report(app: State<'_, App>, record: Value) -> Res {
    (app.log)(record.clone());
    let mut inner = app.inner.lock().await;
    if let Some(s) = inner.session.as_mut() {
        s.report(record).await.map_err(err)?;
    }
    Ok(Value::Null)
}

#[tauri::command]
fn logs(app: State<'_, App>, since: usize) -> Vec<Value> {
    app.log_lines.lock().unwrap().iter().skip(since).cloned().collect()
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let builder = tauri::Builder::default();
    #[cfg(mobile)]
    let builder = builder.plugin(tauri_plugin_barcode_scanner::init());
    builder
        .setup(|app| {
            let dir = app.path().app_data_dir()?;
            app.manage(App::load(dir));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![status, pair, connect, ping_run, ping_once, network_change, report, logs])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
