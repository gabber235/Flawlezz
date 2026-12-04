//! The Mac's side of the phone link: shows pairing codes, lets paired phones in, and pipes
//! their streams to the engine.

use super::store::{self, Store};
use super::{Answer, CONTROL, Hello, Offer, PIPE, Reach, read_line, same_secret, write_line};
use iroh::{Endpoint, EndpointId, SecretKey, endpoint::Connection};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::net::SocketAddr;
use std::path::Path;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use tokio::io::AsyncReadExt;
use tokio::net::TcpStream;

/// How long a pairing code works. One phone can use it, once.
pub const OFFER_LIFETIME: Duration = Duration::from_secs(10 * 60);
/// How long a phone waits for an engine that is still starting.
const ENGINE_WAIT: Duration = Duration::from_secs(30);

/// Where the engine listens on this Mac and its token, once it is up.
pub type EngineSource = Arc<dyn Fn() -> Option<(SocketAddr, String)> + Send + Sync>;
/// Hears about every change to the paired phones, for the screen.
pub type PhonesChanged = Arc<dyn Fn(Vec<PhoneInfo>) + Send + Sync>;

/// A phone as the screen lists it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PhoneInfo {
    pub id: String,
    pub name: String,
    /// Seconds since 1970.
    pub paired_at: u64,
    /// It has a connection open now.
    pub connected: bool,
}

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct PairedPhone {
    id: EndpointId,
    name: String,
    paired_at: u64,
}

#[derive(Serialize, Deserialize)]
struct Saved {
    #[serde(with = "store::key")]
    key: SecretKey,
    #[serde(default)]
    phones: Vec<PairedPhone>,
}

impl Default for Saved {
    fn default() -> Saved {
        Saved {
            key: store::new_key(),
            phones: Vec::new(),
        }
    }
}

struct State {
    phones: Vec<PairedPhone>,
    offer: Option<(String, Instant)>,
    connected: HashSet<EndpointId>,
}

struct Shared {
    endpoint: Endpoint,
    key: SecretKey,
    reach: Reach,
    name: String,
    store: Store,
    engine: EngineSource,
    changed: PhonesChanged,
    state: Mutex<State>,
}

/// Owns the Mac's endpoint for the app's lifetime.
#[derive(Clone)]
pub struct MacLink {
    shared: Arc<Shared>,
}

impl MacLink {
    /// Opens the endpoint with this Mac's saved key (made on first use) and starts letting phones in.
    pub async fn start(
        dir: &Path,
        name: String,
        reach: Reach,
        engine: EngineSource,
        changed: PhonesChanged,
    ) -> Result<MacLink, String> {
        let store = Store::new(dir, "link-mac.json");
        let saved: Saved = store.load();
        store.save(&saved)?;
        let endpoint = super::bind(saved.key.clone(), reach, true).await?;
        let state = State {
            phones: saved.phones,
            offer: None,
            connected: HashSet::new(),
        };
        let shared = Arc::new(Shared {
            endpoint,
            key: saved.key,
            reach,
            name,
            store,
            engine,
            changed,
            state: Mutex::new(state),
        });
        tokio::spawn(accept(shared.clone()));
        Ok(MacLink { shared })
    }

    /// A fresh pairing code; any earlier one stops working.
    pub async fn offer(&self) -> Offer {
        let shared = &self.shared;
        // The first addresses can take a moment after start; the code still works by key without them.
        let _ = tokio::time::timeout(Duration::from_secs(3), shared.endpoint.online()).await;
        let address = shared.endpoint.addr();
        let mut addrs: Vec<SocketAddr> = address.ip_addrs().copied().collect();
        if shared.reach == Reach::ThisComputer {
            addrs.extend(
                shared
                    .endpoint
                    .bound_sockets()
                    .into_iter()
                    .map(|socket| SocketAddr::new([127, 0, 0, 1].into(), socket.port())),
            );
        }
        let secret = super::random_hex(16);
        shared.state().offer = Some((secret.clone(), Instant::now() + OFFER_LIFETIME));
        Offer {
            mac: shared.key.public(),
            name: shared.name.clone(),
            secret,
            addrs,
            relay: address.relay_urls().next().cloned(),
        }
    }

    pub fn phones(&self) -> Vec<PhoneInfo> {
        self.shared.phones()
    }

    /// Unpairs a phone and drops its connection; it has to scan a new code to come back.
    pub fn forget(&self, id: &str) -> Result<(), String> {
        let shared = &self.shared;
        {
            let mut state = shared.state();
            state.phones.retain(|phone| phone.id.to_string() != id);
            shared.save(&state)?;
        }
        shared.announce();
        Ok(())
    }

    pub async fn close(&self) {
        self.shared.endpoint.close().await;
    }
}

impl Shared {
    /// The link's state. A panic while it was held leaves no half update behind that matters
    /// more than keeping the link up, so a poisoned lock is taken over rather than passed on.
    fn state(&self) -> MutexGuard<'_, State> {
        self.state.lock().unwrap_or_else(PoisonError::into_inner)
    }

    fn phones(&self) -> Vec<PhoneInfo> {
        let state = self.state();
        state
            .phones
            .iter()
            .map(|phone| PhoneInfo {
                id: phone.id.to_string(),
                name: phone.name.clone(),
                paired_at: phone.paired_at,
                connected: state.connected.contains(&phone.id),
            })
            .collect()
    }

    fn save(&self, state: &State) -> Result<(), String> {
        self.store.save(&Saved {
            key: self.key.clone(),
            phones: state.phones.clone(),
        })
    }

    fn announce(&self) {
        (self.changed)(self.phones());
    }

    fn paired(&self, id: &EndpointId) -> bool {
        self.state().phones.iter().any(|phone| &phone.id == id)
    }

    /// Lets the phone in when it is paired, or pairs it when it brings the current code.
    fn admit(&self, id: EndpointId, hello: &Hello) -> Result<(), String> {
        let mut state = self.state();
        if let Some(phone) = state.phones.iter_mut().find(|phone| phone.id == id) {
            phone.name = hello.name.clone();
            return Ok(());
        }
        let offered = match (&state.offer, &hello.secret) {
            (Some((secret, until)), Some(given)) => {
                Instant::now() < *until && same_secret(secret, given)
            }
            _ => false,
        };
        if !offered {
            return Err(match hello.secret {
                Some(_) => "That pairing code has expired or was already used. Show a fresh one on the Mac.".into(),
                None => "This phone is no longer paired with the Mac. Scan a fresh code on the Mac to pair again.".into(),
            });
        }
        state.offer = None;
        let paired_at = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map_or(0, |since| since.as_secs());
        state.phones.push(PairedPhone {
            id,
            name: hello.name.clone(),
            paired_at,
        });
        self.save(&state)
    }

    fn set_connected(&self, id: EndpointId, connected: bool) {
        {
            let mut state = self.state();
            if connected {
                state.connected.insert(id)
            } else {
                state.connected.remove(&id)
            };
        }
        self.announce();
    }

    async fn engine(&self) -> Option<(SocketAddr, String)> {
        let deadline = Instant::now() + ENGINE_WAIT;
        loop {
            if let Some(engine) = (self.engine)() {
                return Some(engine);
            }
            if Instant::now() > deadline {
                return None;
            }
            tokio::time::sleep(Duration::from_millis(200)).await;
        }
    }
}

async fn accept(shared: Arc<Shared>) {
    while let Some(incoming) = shared.endpoint.accept().await {
        let shared = shared.clone();
        tokio::spawn(async move {
            if let Ok(connection) = incoming.await {
                serve(shared, connection).await;
            }
        });
    }
}

/// One phone's connection: the hello first, then pipes until it closes or the phone is forgotten.
async fn serve(shared: Arc<Shared>, connection: Connection) {
    let id = connection.remote_id();
    let Ok((mut send, recv)) = connection.accept_bi().await else {
        return;
    };
    let mut recv = tokio::io::BufReader::new(recv);
    let mut tag = [0u8; 1];
    if recv.read_exact(&mut tag).await.is_err() || tag[0] != CONTROL {
        return connection.close(1u32.into(), b"control first");
    }
    let Ok(hello) = read_line::<Hello>(&mut recv).await else {
        return connection.close(1u32.into(), b"bad hello");
    };
    let answer = match shared.admit(id, &hello) {
        Err(reason) => Err(reason),
        Ok(()) => match shared.engine().await {
            Some(engine) => Ok(engine),
            None => Err(
                "Flawlezz on the Mac could not start its tutor. Open it on the Mac to see why."
                    .into(),
            ),
        },
    };
    let engine = match answer {
        Ok((engine, token)) => {
            let welcome = Answer::Welcome {
                token,
                mac: shared.name.clone(),
            };
            if let Err(error) = write_line(&mut send, &welcome).await {
                crate::journal::problem(format!("link: the welcome did not reach {id}: {error}"));
            }
            engine
        }
        Err(reason) => {
            let _ = write_line(&mut send, &Answer::Refused { reason }).await;
            let _ = send.finish();
            // Closing drops whatever has not arrived yet, so wait until the phone has the answer.
            let _ = tokio::time::timeout(Duration::from_secs(5), send.stopped()).await;
            return connection.close(2u32.into(), b"refused");
        }
    };
    // Also announces a phone that has just paired.
    shared.set_connected(id, true);

    loop {
        tokio::select! {
            stream = connection.accept_bi() => {
                let Ok((send, mut recv)) = stream else { break };
                if !shared.paired(&id) {
                    break;
                }
                tokio::spawn(async move {
                    let mut tag = [0u8; 1];
                    if recv.read_exact(&mut tag).await.is_err() || tag[0] != PIPE {
                        return;
                    }
                    if let Ok(tcp) = TcpStream::connect(engine).await {
                        super::pipe(send, recv, tcp).await;
                    }
                });
            }
            // Checks now and then whether the phone was forgotten meanwhile.
            _ = tokio::time::sleep(Duration::from_secs(2)) => {
                if !shared.paired(&id) {
                    break;
                }
            }
        }
    }
    connection.close(3u32.into(), b"closed");
    shared.set_connected(id, false);
}
