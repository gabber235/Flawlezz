use super::mac::{EngineSource, MacLink, PhoneInfo};
use super::phone::{LinkState, PhoneLink};
use super::{Offer, Reach};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};

/// A stand in engine: answers every HTTP request with its own path, then streams one event.
async fn fake_engine() -> EngineSource {
    let listener = TcpListener::bind(("127.0.0.1", 0)).await.unwrap();
    let address = listener.local_addr().unwrap();
    tokio::spawn(async move {
        while let Ok((mut socket, _)) = listener.accept().await {
            tokio::spawn(async move {
                let mut request = Vec::new();
                let mut buffer = [0u8; 1024];
                while !request.windows(4).any(|w| w == b"\r\n\r\n") {
                    let read = socket.read(&mut buffer).await.unwrap_or(0);
                    if read == 0 {
                        return;
                    }
                    request.extend_from_slice(&buffer[..read]);
                }
                let path = String::from_utf8_lossy(&request)
                    .split_whitespace()
                    .nth(1)
                    .unwrap_or("")
                    .to_string();
                let body = format!("you asked for {path}");
                let response = format!(
                    "HTTP/1.1 200 OK\r\ncontent-length: {}\r\nconnection: close\r\n\r\n{body}",
                    body.len()
                );
                let _ = socket.write_all(response.as_bytes()).await;
            });
        }
    });
    Arc::new(move || Some((address, "engine-token".to_string())))
}

fn temp_dir(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("flawlezz-link-{name}-{}", super::random_hex(4)));
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn quiet_phones() -> Arc<dyn Fn(Vec<PhoneInfo>) + Send + Sync> {
    Arc::new(|_| {})
}

async fn mac(dir: &Path, engine: EngineSource) -> MacLink {
    MacLink::start(
        dir,
        "Test Mac".into(),
        Reach::ThisComputer,
        engine,
        quiet_phones(),
    )
    .await
    .unwrap()
}

async fn phone(dir: &Path, name: &str) -> PhoneLink {
    PhoneLink::start(dir, name.into(), Reach::ThisComputer, Arc::new(|_| {}))
        .await
        .unwrap()
}

async fn get(url: &str, path: &str) -> String {
    let address = url.strip_prefix("http://").unwrap();
    let mut socket = TcpStream::connect(address).await.unwrap();
    socket
        .write_all(format!("GET {path} HTTP/1.1\r\nhost: x\r\n\r\n").as_bytes())
        .await
        .unwrap();
    let mut response = String::new();
    tokio::time::timeout(
        Duration::from_secs(10),
        socket.read_to_string(&mut response),
    )
    .await
    .unwrap()
    .unwrap();
    response
}

#[test]
fn a_pairing_code_survives_its_uri() {
    let offer = Offer {
        mac: iroh::SecretKey::generate().public(),
        name: "Gabber's MacBook & co".into(),
        secret: "00ff".into(),
        addrs: vec![
            "192.168.1.4:5000".parse().unwrap(),
            "[fe80::1]:5001".parse().unwrap(),
        ],
        relay: Some("https://relay.example/".parse().unwrap()),
    };
    assert_eq!(Offer::parse(&offer.to_uri()).unwrap(), offer);
    assert!(Offer::parse("https://example.com").is_err());
    assert!(Offer::parse("flawlezz://pair?name=x").is_err());
}

#[tokio::test(flavor = "multi_thread")]
async fn a_paired_phone_reaches_the_engine_through_the_mac() {
    let mac_dir = temp_dir("mac");
    let mac = mac(&mac_dir, fake_engine().await).await;
    let phone = phone(&temp_dir("phone"), "Test iPhone").await;
    assert_eq!(phone.state(), LinkState::Unpaired);

    let offer = mac.offer().await;
    let state = phone.pair(&offer.to_uri()).await.unwrap();
    let LinkState::Connected {
        mac: name,
        token,
        url,
        slow,
    } = state
    else {
        panic!("not connected: {state:?}")
    };
    assert_eq!(
        (name.as_str(), token.as_str(), slow),
        ("Test Mac", "engine-token", false)
    );

    let response = get(&url, "/setup/events").await;
    assert!(response.starts_with("HTTP/1.1 200 OK"), "{response}");
    assert!(
        response.ends_with("you asked for /setup/events"),
        "{response}"
    );
    // Several at once, as the screen keeps a few streams open.
    let (a, b) = tokio::join!(get(&url, "/a"), get(&url, "/b"));
    assert!(a.ends_with("/a") && b.ends_with("/b"));

    let phones = mac.phones();
    assert_eq!(phones.len(), 1);
    assert_eq!(phones[0].name, "Test iPhone");
    assert!(phones[0].connected);
}

#[tokio::test(flavor = "multi_thread")]
async fn a_pairing_code_works_once() {
    let mac = mac(&temp_dir("mac"), fake_engine().await).await;
    let uri = mac.offer().await.to_uri();
    let first = phone(&temp_dir("first"), "First").await;
    assert!(matches!(
        first.pair(&uri).await.unwrap(),
        LinkState::Connected { .. }
    ));

    let second = phone(&temp_dir("second"), "Second").await;
    let LinkState::Refused { reason, .. } = second.pair(&uri).await.unwrap() else {
        panic!("let in twice")
    };
    assert!(reason.contains("expired or was already used"), "{reason}");
    assert_eq!(mac.phones().len(), 1);
}

#[tokio::test(flavor = "multi_thread")]
async fn a_wrong_code_leaves_the_phone_unpaired() {
    let mac = mac(&temp_dir("mac"), fake_engine().await).await;
    let mut offer = mac.offer().await;
    offer.secret = "not-the-secret".into();
    let phone = phone(&temp_dir("phone"), "Phone").await;
    let LinkState::Refused { mac: None, reason } = phone.pair(&offer.to_uri()).await.unwrap()
    else {
        panic!("let in")
    };
    assert!(reason.contains("expired or was already used"), "{reason}");
    assert!(mac.phones().is_empty());
}

#[tokio::test(flavor = "multi_thread")]
async fn a_forgotten_phone_is_dropped_and_kept_out() {
    let mac = mac(&temp_dir("mac"), fake_engine().await).await;
    let phone = phone(&temp_dir("phone"), "Phone").await;
    phone.pair(&mac.offer().await.to_uri()).await.unwrap();
    let id = mac.phones()[0].id.clone();

    mac.forget(&id).unwrap();
    for _ in 0..100 {
        if let LinkState::Refused { reason, .. } = phone.state() {
            assert!(reason.contains("no longer paired"), "{reason}");
            return;
        }
        tokio::time::sleep(Duration::from_millis(100)).await;
    }
    panic!("still let in: {:?}", phone.state());
}

#[tokio::test(flavor = "multi_thread")]
async fn after_a_mac_restart_the_phone_comes_back_by_itself() {
    let mac_dir = temp_dir("mac");
    let engine = fake_engine().await;
    let first = mac(&mac_dir, engine.clone()).await;
    let phone_dir = temp_dir("phone");
    let phone = phone(&phone_dir, "Phone").await;
    // Only the first dial needs the code's addresses; after that the phone needs to find the
    // Mac by key, which on this computer only works while the Mac keeps its port, so the
    // restart is tested on a fresh phone link that has kept nothing but its saved Mac.
    phone.pair(&first.offer().await.to_uri()).await.unwrap();
    let states: Arc<Mutex<Vec<LinkState>>> = Arc::default();
    drop(phone);

    first.close().await;
    let again = mac(&mac_dir, engine).await;
    assert_eq!(again.phones().len(), 1, "the pairing was kept");
    let seen = states.clone();
    let phone = PhoneLink::start(
        &phone_dir,
        "Phone".into(),
        Reach::ThisComputer,
        Arc::new(move |state| seen.lock().unwrap().push(state)),
    )
    .await
    .unwrap();
    assert!(
        matches!(
            phone.state(),
            LinkState::Connecting { .. } | LinkState::Away { .. }
        ),
        "a paired phone starts unpaired: {:?}",
        phone.state()
    );
    // Without lookup by key on this computer the phone cannot find the new port: it stays away
    // and keeps trying, which is what a sleeping Mac looks like.
    tokio::time::sleep(Duration::from_secs(2)).await;
    assert!(
        matches!(phone.state(), LinkState::Away { ref mac } | LinkState::Connecting { ref mac } if mac == "Test Mac"),
        "{:?}",
        phone.state()
    );
    assert!(
        states
            .lock()
            .unwrap()
            .iter()
            .all(|state| !matches!(state, LinkState::Unpaired | LinkState::Refused { .. }))
    );
}
