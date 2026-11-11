//! Shared spike code: endpoint setup, the pairing URI, a line based echo
//! protocol, and path reporting (direct versus relay).

use std::{str::FromStr, sync::Arc, time::{Duration, Instant}};

use anyhow::{Context, Result, anyhow, bail};
use iroh::{
    Endpoint, EndpointAddr, EndpointId, RelayMode, RelayUrl, SecretKey, TransportAddr,
    endpoint::{Connection, RecvStream, SendStream, presets},
};
use iroh_mdns_address_lookup::MdnsAddressLookup;
use n0_future::StreamExt;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};

pub const ALPN: &[u8] = b"flawlezz/spike/link/0";

/// Receives structured log events. The Mac writes them to a JSONL file,
/// the phone keeps them for its screen.
pub type Log = Arc<dyn Fn(Value) + Send + Sync>;

#[derive(Clone, Copy, Debug, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum Mode {
    /// n0 DNS address lookup plus public relays. No mDNS.
    Internet,
    /// Internet plus mDNS on the local network.
    InternetMdns,
    /// No relay, no DNS. Only mDNS can find the peer.
    LanOnly,
}

impl FromStr for Mode {
    type Err = anyhow::Error;
    fn from_str(s: &str) -> Result<Self> {
        serde_json::from_value(Value::String(s.into())).map_err(|_| anyhow!("unknown mode {s}"))
    }
}

pub async fn bind(mode: Mode, secret: SecretKey, alpns: bool, log: Log) -> Result<Endpoint> {
    let mut builder = match mode {
        Mode::Internet | Mode::InternetMdns => Endpoint::builder(presets::N0),
        Mode::LanOnly => Endpoint::builder(presets::Minimal).relay_mode(RelayMode::Disabled),
    }
    .secret_key(secret);
    if alpns {
        builder = builder.alpns(vec![ALPN.to_vec()]);
    }
    let ep = builder.bind().await.context("bind endpoint")?;
    if matches!(mode, Mode::InternetMdns | Mode::LanOnly) {
        match MdnsAddressLookup::builder().build(ep.id()) {
            Ok(mdns) => {
                let mut events = mdns.subscribe().await;
                ep.address_lookup()?.add(mdns);
                let mdns_log = log.clone();
                tokio::spawn(async move {
                    while let Some(ev) = events.next().await {
                        mdns_log(json!({"ev": "mdns", "detail": format!("{ev:?}")}));
                    }
                });
                log(json!({"ev": "mdns-started"}));
            }
            Err(e) => log(json!({"ev": "mdns-failed", "error": format!("{e:#}")})),
        }
    }
    Ok(ep)
}

/// What the QR code carries. `id` is enough after pairing; `addrs` and
/// `relay` only speed up the very first dial.
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Pairing {
    pub id: EndpointId,
    pub addrs: Vec<std::net::SocketAddr>,
    pub relay: Option<RelayUrl>,
}

impl Pairing {
    pub fn of(ep: &Endpoint) -> Self {
        let addr = ep.addr();
        Self {
            id: ep.id(),
            addrs: addr.ip_addrs().copied().collect(),
            relay: addr.relay_urls().next().cloned(),
        }
    }

    pub fn to_uri(&self) -> String {
        let addrs: Vec<String> = self.addrs.iter().map(|a| a.to_string()).collect();
        let mut uri = format!("flz://pair?id={}&addrs={}", self.id, addrs.join(","));
        if let Some(r) = &self.relay {
            uri.push_str(&format!("&relay={r}"));
        }
        uri
    }

    pub fn parse(uri: &str) -> Result<Self> {
        let query = uri.trim().strip_prefix("flz://pair?").context("not a flz://pair URI")?;
        let (mut id, mut addrs, mut relay) = (None, vec![], None);
        for part in query.split('&') {
            let (k, v) = part.split_once('=').unwrap_or((part, ""));
            match k {
                "id" => id = Some(EndpointId::from_str(v)?),
                "addrs" => {
                    addrs = v.split(',').filter(|s| !s.is_empty()).map(str::parse).collect::<Result<_, _>>()?
                }
                "relay" => relay = Some(v.parse()?),
                _ => {}
            }
        }
        Ok(Self { id: id.context("missing id")?, addrs, relay })
    }

    /// Dial target. With `id_only` the endpoint must find the Mac itself
    /// (DNS lookup or mDNS), which is the "after pairing it just connects" case.
    pub fn target(&self, id_only: bool) -> EndpointAddr {
        if id_only {
            return EndpointAddr::from_parts(self.id, []);
        }
        let addrs = self.addrs.iter().copied().map(TransportAddr::Ip);
        let relay = self.relay.clone().map(TransportAddr::Relay);
        EndpointAddr::from_parts(self.id, addrs.chain(relay))
    }
}

#[derive(Clone, Debug, Serialize)]
pub struct PathSummary {
    /// "direct", "relay" or "none"
    pub selected: String,
    pub selected_addr: Option<String>,
    pub selected_rtt_ms: Option<f64>,
    pub paths: Vec<String>,
}

pub fn path_summary(conn: &Connection) -> PathSummary {
    let mut s = PathSummary { selected: "none".into(), selected_addr: None, selected_rtt_ms: None, paths: vec![] };
    for p in conn.paths().iter() {
        let kind = if p.is_relay() { "relay" } else { "direct" };
        let addr = format!("{:?}", p.remote_addr());
        let rtt = p.rtt().as_secs_f64() * 1000.0;
        s.paths.push(format!("{}{kind} {addr} {rtt:.1}ms", if p.is_selected() { "*" } else { " " }));
        if p.is_selected() {
            s.selected = kind.into();
            s.selected_addr = Some(addr);
            s.selected_rtt_ms = Some(rtt);
        }
    }
    s
}

/// Logs every path event (opened, closed, selection change) until the
/// connection ends. This is the evidence for direct/relay flapping.
pub fn watch_paths(conn: Connection, who: String, log: Log) {
    tokio::spawn(async move {
        let mut events = conn.path_events();
        while let Some(ev) = events.next().await {
            log(json!({"ev": "path", "peer": who, "detail": format!("{ev:?}"), "summary": path_summary(&conn)}));
        }
    });
}

// ---------- Mac side ----------

pub async fn serve(ep: Endpoint, log: Log) {
    while let Some(incoming) = ep.accept().await {
        let log = log.clone();
        tokio::spawn(async move {
            let t0 = Instant::now();
            let conn = match incoming.await {
                Ok(c) => c,
                Err(e) => return log(json!({"ev": "accept-failed", "error": e.to_string()})),
            };
            let who = conn.remote_id().fmt_short().to_string();
            log(json!({"ev": "connected", "peer": who, "handshake_ms": t0.elapsed().as_secs_f64()*1000.0, "summary": path_summary(&conn)}));
            watch_paths(conn.clone(), who.clone(), log.clone());
            let res = echo(&conn, &who, &log).await;
            log(json!({"ev": "disconnected", "peer": who, "reason": format!("{res:?} / {:?}", conn.close_reason()), "summary": path_summary(&conn)}));
        });
    }
}

async fn echo(conn: &Connection, who: &str, log: &Log) -> Result<()> {
    loop {
        let (mut send, recv) = conn.accept_bi().await?;
        let mut lines = BufReader::new(recv).lines();
        while let Some(line) = lines.next_line().await? {
            let msg: Value = serde_json::from_str(&line).unwrap_or(Value::Null);
            match msg["t"].as_str() {
                Some("ping") => {
                    send.write_all(line.as_bytes()).await?;
                    send.write_all(b"\n").await?;
                }
                _ => log(json!({"ev": "from-phone", "peer": who, "msg": msg})),
            }
        }
    }
}

// ---------- Phone side ----------

pub struct Session {
    pub conn: Connection,
    send: SendStream,
    recv: tokio::io::Lines<BufReader<RecvStream>>,
    seq: u64,
}

impl Session {
    pub async fn connect(ep: &Endpoint, target: EndpointAddr, timeout: Duration) -> Result<(Self, Duration)> {
        let t0 = Instant::now();
        let conn = tokio::time::timeout(timeout, ep.connect(target, ALPN))
            .await
            .context("connect timed out")??;
        let (send, recv) = conn.open_bi().await?;
        let mut s = Self { conn, send, recv: BufReader::new(recv).lines(), seq: 0 };
        s.ping(timeout).await?; // the stream reaches the Mac with the first write
        Ok((s, t0.elapsed()))
    }

    pub async fn ping(&mut self, timeout: Duration) -> Result<Duration> {
        self.seq += 1;
        let line = json!({"t": "ping", "seq": self.seq}).to_string();
        let t0 = Instant::now();
        tokio::time::timeout(timeout, async {
            self.send.write_all(line.as_bytes()).await?;
            self.send.write_all(b"\n").await?;
            self.send.flush().await?;
            loop {
                let got = self.recv.next_line().await?.context("stream ended")?;
                let v: Value = serde_json::from_str(&got)?;
                if v["seq"].as_u64() == Some(self.seq) {
                    return Ok::<_, anyhow::Error>(());
                }
            }
        })
        .await
        .context("ping timed out")??;
        Ok(t0.elapsed())
    }

    /// Sends a free form record to the Mac, which logs it. This is how
    /// phone side measurements end up in the Mac's log file.
    pub async fn report(&mut self, mut v: Value) -> Result<()> {
        if !v.is_object() {
            bail!("report must be an object");
        }
        v["t"] = json!("report");
        self.send.write_all(format!("{v}\n").as_bytes()).await?;
        Ok(())
    }
}

#[derive(Debug, Serialize)]
pub struct Stats {
    pub n: usize,
    pub lost: usize,
    pub min_ms: f64,
    pub median_ms: f64,
    pub p95_ms: f64,
    pub max_ms: f64,
}

pub fn stats(rtts: &[Duration], lost: usize) -> Stats {
    let mut ms: Vec<f64> = rtts.iter().map(|d| d.as_secs_f64() * 1000.0).collect();
    ms.sort_by(f64::total_cmp);
    let at = |q: f64| if ms.is_empty() { 0.0 } else { ms[((ms.len() - 1) as f64 * q).round() as usize] };
    Stats { n: ms.len(), lost, min_ms: at(0.0), median_ms: at(0.5), p95_ms: at(0.95), max_ms: at(1.0) }
}
