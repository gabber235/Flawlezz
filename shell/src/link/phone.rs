//! The phone's side of the link: pairs with a Mac once, keeps a connection to it whenever it
//! can, and serves the Mac's engine on a local port for the screen.

use super::store::{self, Store};
use super::{Answer, Hello, Offer, PIPE, Reach, open_control, read_line};
use iroh::{Endpoint, EndpointAddr, SecretKey, endpoint::Connection};
use serde::{Deserialize, Serialize};
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;
use tokio::io::AsyncWriteExt;
use tokio::net::TcpListener;
use tokio::sync::{Notify, watch};

/// How long one try to reach the Mac may take before it counts as away.
const DIAL_TIMEOUT: Duration = Duration::from_secs(12);
/// Waits between tries while the Mac is away; the last one repeats.
const RETRY: [Duration; 5] = [
    Duration::from_millis(500),
    Duration::from_secs(1),
    Duration::from_secs(2),
    Duration::from_secs(5),
    Duration::from_secs(10),
];

/// Where the link stands, as the screen shows it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
#[serde(tag = "state", rename_all = "camelCase")]
pub enum LinkState {
    /// No Mac yet: the screen offers pairing.
    Unpaired,
    /// Trying a pairing code.
    Pairing,
    #[serde(rename_all = "camelCase")]
    Connecting { mac: String },
    /// The engine answers at `url` with `token`. `slow` when the only route is the relay.
    #[serde(rename_all = "camelCase")]
    Connected {
        /// The Mac's name, for the screen to show.
        mac: String,
        /// The local address that carries every request to the engine on the Mac.
        url: String,
        /// The engine's token for those requests.
        token: String,
        /// The only route is the relay, so answers come slower.
        slow: bool,
    },
    /// The Mac does not answer: asleep, off, or out of reach. Tries again by itself.
    #[serde(rename_all = "camelCase")]
    Away { mac: String },
    /// The Mac refused, or a pairing code did not work; `reason` is for the learner.
    #[serde(rename_all = "camelCase")]
    Refused { mac: Option<String>, reason: String },
}

/// Hears every change of state, for the screen.
pub type StateChanged = Arc<dyn Fn(LinkState) + Send + Sync>;

#[derive(Clone, Serialize, Deserialize)]
struct PairedMac {
    id: iroh::EndpointId,
    name: String,
}

#[derive(Serialize, Deserialize)]
struct Saved {
    #[serde(with = "store::key")]
    key: SecretKey,
    #[serde(default)]
    mac: Option<PairedMac>,
}

impl Default for Saved {
    fn default() -> Saved {
        Saved {
            key: store::new_key(),
            mac: None,
        }
    }
}

/// What the connect loop works toward: the paired Mac, or a code to pair with.
#[derive(Clone)]
enum Goal {
    None,
    Mac(PairedMac),
    Pair(Offer),
}

struct Shared {
    endpoint: Endpoint,
    key: SecretKey,
    name: String,
    store: Store,
    port: u16,
    changed: StateChanged,
    /// What to reach; the connect loop follows every change.
    goal: watch::Sender<Goal>,
    state: watch::Sender<LinkState>,
    connection: watch::Sender<Option<Connection>>,
    /// Cuts a wait between tries short.
    retry: Notify,
}

/// Owns the phone's endpoint and local port for the app's lifetime.
#[derive(Clone)]
pub struct PhoneLink {
    shared: Arc<Shared>,
}

impl PhoneLink {
    /// Opens the endpoint and the local port, then keeps reaching the saved Mac, if any, in
    /// the background. `changed` hears every new state.
    pub async fn start(
        dir: &Path,
        name: String,
        reach: Reach,
        changed: StateChanged,
    ) -> Result<PhoneLink, String> {
        let store = Store::new(dir, "link-phone.json");
        let saved: Saved = store.load();
        store.save(&saved)?;
        let endpoint = super::bind(saved.key.clone(), reach, false).await?;
        let listener = TcpListener::bind(("127.0.0.1", 0))
            .await
            .map_err(|error| format!("could not open the local port: {error}"))?;
        let port = listener
            .local_addr()
            .map_err(|error| error.to_string())?
            .port();
        // A phone with a saved Mac is never unpaired, not even for the moment before the first dial.
        let first = saved
            .mac
            .as_ref()
            .map_or(LinkState::Unpaired, |mac| LinkState::Connecting {
                mac: mac.name.clone(),
            });
        let goal = saved.mac.map_or(Goal::None, Goal::Mac);
        let shared = Arc::new(Shared {
            endpoint,
            key: saved.key,
            name,
            store,
            port,
            changed,
            goal: watch::Sender::new(goal),
            state: watch::Sender::new(first),
            connection: watch::Sender::new(None),
            retry: Notify::new(),
        });
        tokio::spawn(serve_locally(shared.clone(), listener));
        tokio::spawn(keep_connected(shared.clone()));
        Ok(PhoneLink { shared })
    }

    pub fn state(&self) -> LinkState {
        self.shared.state.borrow().clone()
    }

    /// Pairs with the Mac whose code this is, replacing any earlier Mac once it works.
    /// Answers with the state the try ended in: connected, or refused with why.
    pub async fn pair(&self, code: &str) -> Result<LinkState, String> {
        let offer = Offer::parse(code)?;
        // Pairing is set before waiting, so an earlier refusal is not taken for this try's answer.
        self.shared.set(LinkState::Pairing);
        let mut states = self.shared.state.subscribe();
        self.shared.goal.send_replace(Goal::Pair(offer));
        let settled = states.wait_for(|state| {
            matches!(
                state,
                LinkState::Connected { .. } | LinkState::Refused { .. }
            )
        });
        let state = tokio::time::timeout(DIAL_TIMEOUT + Duration::from_secs(3), settled)
            .await
            .map_err(|_| "The Mac did not answer. Check that Flawlezz is open on it.".to_string())?
            .map_err(|_| "The link stopped.".to_string())?
            .clone();
        Ok(state)
    }

    /// Forgets the Mac; the phone has to pair again.
    pub fn forget(&self) -> Result<(), String> {
        self.shared.store.save(&Saved {
            key: self.shared.key.clone(),
            mac: None,
        })?;
        self.shared.goal.send_replace(Goal::None);
        Ok(())
    }

    /// Tries an away Mac again now, for example when the app comes back to the front.
    pub fn retry(&self) {
        self.shared.retry.notify_one();
    }
}

impl Shared {
    fn set(&self, state: LinkState) {
        if *self.state.borrow() != state {
            self.state.send_replace(state.clone());
            (self.changed)(state);
        }
    }
}

/// Carries each local connection to the engine on the Mac. Without a connection the socket
/// closes at once, and the screen's own retrying takes it from there.
async fn serve_locally(shared: Arc<Shared>, listener: TcpListener) {
    while let Ok((mut tcp, _)) = listener.accept().await {
        let connection = shared.connection.borrow().clone();
        tokio::spawn(async move {
            let Some(connection) = connection else {
                return drop(tcp.shutdown().await);
            };
            let Ok((mut send, recv)) = connection.open_bi().await else {
                return;
            };
            if send.write_all(&[PIPE]).await.is_ok() {
                super::pipe(send, recv, tcp).await;
            }
        });
    }
}

/// Why one try to reach the Mac ended without a connection.
enum Failed {
    /// No answer from the Mac. Why does not change what the learner sees, so the cause is dropped.
    Away,
    Refused(String),
}

/// Reaches the Mac whenever there is one to reach, and tries again after every drop.
async fn keep_connected(shared: Arc<Shared>) {
    let mut goals = shared.goal.subscribe();
    let mut attempt = 0usize;
    // After a failed code the phone goes back to its earlier Mac, if any.
    let fall_back = |goals: &mut watch::Receiver<Goal>| {
        let saved: Saved = shared.store.load();
        shared
            .goal
            .send_replace(saved.mac.map_or(Goal::None, Goal::Mac));
        goals.borrow_and_update();
    };
    loop {
        let goal = goals.borrow_and_update().clone();
        let (target, secret, known) = match &goal {
            Goal::None => {
                shared.set(LinkState::Unpaired);
                let _ = goals.changed().await;
                continue;
            }
            Goal::Mac(mac) => {
                shared.set(LinkState::Connecting {
                    mac: mac.name.clone(),
                });
                (
                    EndpointAddr::from_parts(mac.id, []),
                    None,
                    Some(mac.name.clone()),
                )
            }
            Goal::Pair(offer) => {
                shared.set(LinkState::Pairing);
                (offer.target(), Some(offer.secret.clone()), None)
            }
        };

        match dial(&shared, target, secret).await {
            Ok((connection, token, mac_name)) => {
                attempt = 0;
                if let Goal::Pair(offer) = &goal {
                    let mac = PairedMac {
                        id: offer.mac,
                        name: mac_name.clone(),
                    };
                    if let Err(error) = shared.store.save(&Saved {
                        key: shared.key.clone(),
                        mac: Some(mac.clone()),
                    }) {
                        crate::journal::problem(format!("link: {error}"));
                    }
                    shared.goal.send_replace(Goal::Mac(mac));
                    goals.borrow_and_update();
                }
                let url = format!("http://127.0.0.1:{}", shared.port);
                shared.connection.send_replace(Some(connection.clone()));
                let mut slow = relayed(&connection);
                shared.set(LinkState::Connected {
                    mac: mac_name.clone(),
                    url: url.clone(),
                    token: token.clone(),
                    slow,
                });
                loop {
                    tokio::select! {
                        _ = connection.closed() => break,
                        _ = goals.changed() => {
                            if !matches!(&*goals.borrow_and_update(), Goal::Mac(mac) if mac.id == connection.remote_id()) {
                                break;
                            }
                        }
                        // The route can change while connected: say so when only the relay is left.
                        _ = tokio::time::sleep(Duration::from_secs(3)) => {
                            if relayed(&connection) != slow {
                                slow = !slow;
                                shared.set(LinkState::Connected { mac: mac_name.clone(), url: url.clone(), token: token.clone(), slow });
                            }
                        }
                    }
                }
                shared.connection.send_replace(None);
                connection.close(0u32.into(), b"bye");
            }
            Err(Failed::Refused(reason)) => {
                if matches!(goal, Goal::Pair(_)) {
                    fall_back(&mut goals);
                }
                // Stays refused until the learner pairs again or forgets this Mac.
                shared.set(LinkState::Refused { mac: known, reason });
                let _ = goals.changed().await;
            }
            Err(Failed::Away) => {
                if matches!(goal, Goal::Pair(_)) {
                    fall_back(&mut goals);
                    shared.set(LinkState::Refused { mac: None, reason: "The Mac did not answer. Check that Flawlezz is open on it and try again.".into() });
                    let _ = goals.changed().await;
                    continue;
                }
                shared.set(LinkState::Away {
                    mac: known.unwrap_or_default(),
                });
                let wait = RETRY[attempt.min(RETRY.len() - 1)];
                attempt += 1;
                tokio::select! {
                    _ = tokio::time::sleep(wait) => {}
                    _ = shared.retry.notified() => attempt = 0,
                    _ = goals.changed() => attempt = 0,
                }
            }
        }
    }
}

/// One try: connect, say hello, and read the Mac's answer.
async fn dial(
    shared: &Shared,
    target: EndpointAddr,
    secret: Option<String>,
) -> Result<(Connection, String, String), Failed> {
    let hello = Hello {
        name: shared.name.clone(),
        secret,
    };
    let attempt = async {
        let connection = shared
            .endpoint
            .connect(target, super::ALPN)
            .await
            .map_err(|_unreachable| Failed::Away)?;
        let (_send, mut recv) = open_control(&connection, &hello)
            .await
            .map_err(|_unreachable| Failed::Away)?;
        match read_line::<Answer>(&mut recv)
            .await
            .map_err(|_unreachable| Failed::Away)?
        {
            Answer::Welcome { token, mac } => Ok((connection, token, mac)),
            Answer::Refused { reason } => Err(Failed::Refused(reason)),
        }
    };
    tokio::time::timeout(DIAL_TIMEOUT, attempt)
        .await
        .unwrap_or(Err(Failed::Away))
}

/// The connection only has the relay to go through.
fn relayed(connection: &Connection) -> bool {
    connection
        .paths()
        .iter()
        .find(iroh::endpoint::Path::is_selected)
        .is_some_and(|path| path.is_relay())
}
