//! The phone link: the phone reaches the engine on the Mac over iroh, as if it ran on the phone.
//!
//! The Mac shell runs an iroh endpoint. A phone pairs once by scanning a code that holds the
//! Mac's address and a one-time secret; from then on the Mac knows the phone's key, and the
//! phone dials the Mac by key on whatever route iroh finds (the same Wi-Fi, a direct path from
//! anywhere, or the relay). On the phone the shell listens on a local port and carries every
//! connection to the engine on the Mac unchanged, so the screen talks to the engine the same
//! way on both: commands, event streams and file uploads alike.
//!
//! Each iroh connection starts with a control stream (tag `C`): the phone says hello, and the
//! Mac answers with the engine's token or refuses. Every later stream (tag `P`) is one pipe to
//! the engine. The engine still checks its token on every request, so a pipe grants nothing
//! the token does not.

pub mod app;
pub mod mac;
pub mod phone;
mod store;

use iroh::{
    Endpoint, EndpointAddr, EndpointId, RelayMode, RelayUrl, SecretKey, TransportAddr,
    endpoint::{Connection, RecvStream, SendStream, presets},
};
use serde::{Deserialize, Serialize};
use std::net::SocketAddr;
use std::str::FromStr;
use tokio::io::{AsyncBufReadExt, AsyncReadExt, AsyncWriteExt, BufReader};
use tokio::net::TcpStream;

pub const ALPN: &[u8] = b"flawlezz/link/1";
const CONTROL: u8 = b'C';
const PIPE: u8 = b'P';
/// Longer control lines are not ours.
const MAX_LINE: usize = 4096;

/// How far an endpoint looks for its peer.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reach {
    /// Public relays, address lookup by key, and the local network: the app.
    Everywhere,
    /// Direct addresses on this computer only, no relay or lookup: tests.
    ThisComputer,
}

/// Opens an endpoint with this key. Only the Mac accepts connections.
pub async fn bind(secret: SecretKey, reach: Reach, accepts: bool) -> Result<Endpoint, String> {
    let builder = match reach {
        Reach::Everywhere => Endpoint::builder(presets::N0),
        Reach::ThisComputer => Endpoint::builder(presets::Minimal).relay_mode(RelayMode::Disabled),
    }
    .secret_key(secret);
    let builder = if accepts {
        builder.alpns(vec![ALPN.to_vec()])
    } else {
        builder
    };
    let endpoint = builder
        .bind()
        .await
        .map_err(|error| format!("could not open the phone link: {error}"))?;
    if reach == Reach::Everywhere {
        // Finds the Mac on the same network even without internet. Failing to start it only
        // loses that route.
        match iroh_mdns_address_lookup::MdnsAddressLookup::builder().build(endpoint.id()) {
            Ok(mdns) => {
                if let Ok(lookup) = endpoint.address_lookup() {
                    lookup.add(mdns);
                }
            }
            Err(error) => {
                crate::journal::problem(format!("link: local network lookup unavailable: {error}"));
            }
        }
    }
    Ok(endpoint)
}

/// What the pairing code on the Mac holds: who the Mac is, how to reach it the first time,
/// and the one-time secret that lets a new phone in.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Offer {
    pub mac: EndpointId,
    pub name: String,
    pub secret: String,
    pub addrs: Vec<SocketAddr>,
    pub relay: Option<RelayUrl>,
}

impl Offer {
    const PREFIX: &str = "flawlezz://pair?";

    pub fn to_uri(&self) -> String {
        let addrs: Vec<String> = self.addrs.iter().map(ToString::to_string).collect();
        let mut uri = format!(
            "{}id={}&secret={}&name={}&addrs={}",
            Self::PREFIX,
            self.mac,
            self.secret,
            encode(&self.name),
            addrs.join(",")
        );
        if let Some(relay) = &self.relay {
            uri.push_str(&format!("&relay={}", encode(relay.as_str())));
        }
        uri
    }

    /// Reads a pairing code, as scanned or pasted.
    pub fn parse(uri: &str) -> Result<Offer, String> {
        let query = uri
            .trim()
            .strip_prefix(Self::PREFIX)
            .ok_or("That is not a Flawlezz pairing code.")?;
        let (mut mac, mut secret, mut name, mut addrs, mut relay) =
            (None, None, String::new(), Vec::new(), None);
        for part in query.split('&') {
            let (key, value) = part.split_once('=').unwrap_or((part, ""));
            match key {
                "id" => mac = EndpointId::from_str(value).ok(),
                "secret" => secret = Some(value.to_string()),
                "name" => name = decode(value),
                "addrs" => {
                    addrs = value
                        .split(',')
                        .filter_map(|addr| addr.parse().ok())
                        .collect();
                }
                "relay" => relay = decode(value).parse().ok(),
                _ => {}
            }
        }
        let broken = "That pairing code is incomplete. Show a fresh one on the Mac.";
        Ok(Offer {
            mac: mac.ok_or(broken)?,
            secret: secret.filter(|s| !s.is_empty()).ok_or(broken)?,
            name,
            addrs,
            relay,
        })
    }

    /// Where to dial the first time: every address the code knows.
    fn target(&self) -> EndpointAddr {
        let addrs = self.addrs.iter().copied().map(TransportAddr::Ip);
        EndpointAddr::from_parts(
            self.mac,
            addrs.chain(self.relay.clone().map(TransportAddr::Relay)),
        )
    }
}

/// The phone's first words on a connection.
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct Hello {
    /// What the Mac lists the phone as.
    name: String,
    /// Only when pairing.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    secret: Option<String>,
}

/// The Mac's answer to a hello.
#[derive(Debug, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "camelCase")]
enum Answer {
    Welcome { token: String, mac: String },
    Refused { reason: String },
}

async fn write_line<T: Serialize>(send: &mut SendStream, message: &T) -> std::io::Result<()> {
    let mut line = serde_json::to_vec(message).map_err(std::io::Error::other)?;
    line.push(b'\n');
    send.write_all(&line).await.map_err(std::io::Error::other)
}

async fn read_line<T: for<'de> Deserialize<'de>>(
    recv: &mut BufReader<RecvStream>,
) -> std::io::Result<T> {
    let mut line = String::new();
    let read = recv.take(MAX_LINE as u64).read_line(&mut line).await?;
    if read == 0 || !line.ends_with('\n') {
        return Err(std::io::Error::new(
            std::io::ErrorKind::UnexpectedEof,
            "the control line ended early",
        ));
    }
    serde_json::from_str(&line).map_err(std::io::Error::other)
}

/// Opens the control stream on a fresh connection and says hello.
async fn open_control(
    connection: &Connection,
    hello: &Hello,
) -> std::io::Result<(SendStream, BufReader<RecvStream>)> {
    let (mut send, recv) = connection.open_bi().await.map_err(std::io::Error::other)?;
    send.write_all(&[CONTROL])
        .await
        .map_err(std::io::Error::other)?;
    write_line(&mut send, hello).await?;
    Ok((send, BufReader::new(recv)))
}

/// Carries bytes both ways between an iroh stream and a TCP connection until both sides end.
/// When one side fails, dropping it ends the other: a closed socket stops the stream and a
/// stopped stream closes the socket, so an abandoned event stream frees the engine's request.
async fn pipe(mut send: SendStream, mut recv: RecvStream, tcp: TcpStream) {
    let (mut read, mut write) = tcp.into_split();
    let up = async move {
        let _ = tokio::io::copy(&mut recv, &mut write).await;
        let _ = write.shutdown().await;
    };
    let down = async move {
        let _ = tokio::io::copy(&mut read, &mut send).await;
        let _ = send.finish();
    };
    tokio::join!(up, down);
}

fn random_hex(bytes: usize) -> String {
    let mut buffer = vec![0u8; bytes];
    getrandom::fill(&mut buffer).expect("the system random source works");
    buffer.iter().map(|byte| format!("{byte:02x}")).collect()
}

/// Compares secrets without stopping at the first difference.
fn same_secret(a: &str, b: &str) -> bool {
    a.len() == b.len()
        && a.bytes()
            .zip(b.bytes())
            .fold(0u8, |diff, (x, y)| diff | (x ^ y))
            == 0
}

fn encode(text: &str) -> String {
    text.bytes()
        .map(|byte| {
            if byte.is_ascii_alphanumeric() || b"-_.~".contains(&byte) {
                (byte as char).to_string()
            } else {
                format!("%{byte:02X}")
            }
        })
        .collect()
}

fn decode(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while let Some(&byte) = bytes.get(i) {
        let hex = (byte == b'%')
            .then(|| text.get(i + 1..i + 3))
            .flatten()
            .and_then(|h| u8::from_str_radix(h, 16).ok());
        match hex {
            Some(decoded) => {
                out.push(decoded);
                i += 3;
            }
            None => {
                out.push(byte);
                i += 1;
            }
        }
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// The name this computer goes by, for the other side to show.
pub fn device_name() -> String {
    #[cfg(target_os = "macos")]
    if let Ok(output) = std::process::Command::new("/usr/sbin/scutil")
        .args(["--get", "ComputerName"])
        .output()
    {
        let name = String::from_utf8_lossy(&output.stdout).trim().to_string();
        if output.status.success() && !name.is_empty() {
            return name;
        }
    }
    std::env::var("HOSTNAME")
        .ok()
        .filter(|name| !name.is_empty())
        .unwrap_or_else(|| "this computer".into())
}

#[cfg(test)]
mod tests;
