//! Tests d'intégration du serveur WSS : poignée de main, délais, remplacement.

use std::net::{IpAddr, Ipv4Addr, SocketAddr};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use futures_util::{SinkExt, StreamExt};
use orbitale_core::client::{connect_pinned, PhoneSocket};
use orbitale_core::input::gamepad::{FakePads, PadCall, PadReport};
use orbitale_core::pairing::{DeviceStore, PairingManager};
use orbitale_core::protocol::{DeviceInfo, PcInfo};
use orbitale_core::server::{start, InputCommand, ServerConfig, ServerEvent, ServerHandle};
use orbitale_core::tls::{fingerprint, load_or_create_identity, server_config};
use serde_json::{json, Value};
use tokio::sync::mpsc;
use tokio::time::timeout;
use tokio_tungstenite::tungstenite::Message;

struct Harness {
    _dir: tempfile::TempDir,
    handle: ServerHandle,
    fp: String,
    pairing: Arc<Mutex<PairingManager>>,
    input: mpsc::Receiver<InputCommand>,
    events: mpsc::Receiver<ServerEvent>,
    pads: FakePads,
}

impl Harness {
    async fn new() -> Self {
        Self::with_pads(FakePads::working()).await
    }

    async fn with_pads(pads: FakePads) -> Self {
        let dir = tempfile::tempdir().unwrap();
        let id = load_or_create_identity(dir.path()).unwrap();
        let store = DeviceStore::open(dir.path().join("appareils.json"));
        let pairing = Arc::new(Mutex::new(PairingManager::new(store).unwrap()));
        let (in_tx, input) = mpsc::channel(64);
        let (ev_tx, events) = mpsc::channel(64);
        let cfg = ServerConfig {
            port_range: (0, 0),
            bind: IpAddr::V4(Ipv4Addr::LOCALHOST),
            pc: PcInfo {
                id: "pc-1".into(),
                name: "Bureau".into(),
            },
            first_message_timeout: Duration::from_millis(400),
            idle_timeout: Duration::from_millis(600),
            ping_interval: Duration::from_millis(150),
        };
        let handle = start(
            cfg,
            server_config(&id).unwrap(),
            pairing.clone(),
            in_tx,
            ev_tx,
            Arc::new(pads.clone()),
        )
        .await
        .unwrap();
        Self {
            _dir: dir,
            handle,
            fp: fingerprint(&id.cert_der),
            pairing,
            input,
            events,
            pads,
        }
    }

    /// Attend que la manette factice ait reçu `n` appels.
    async fn pad_calls(&self, n: usize) -> Vec<PadCall> {
        for _ in 0..200 {
            let log = self.pads.log();
            if log.len() >= n {
                return log;
            }
            tokio::time::sleep(Duration::from_millis(10)).await;
        }
        panic!("manette : {:?}, {n} appels attendus", self.pads.log());
    }

    /// Téléphone v2 connecté et authentifié, événement `Connected` consommé.
    async fn connected(&mut self) -> PhoneSocket {
        self.connected_with_proto(2).await
    }

    async fn connected_with_proto(&mut self, proto: u32) -> PhoneSocket {
        let key = self.pre_paired_key("a");
        let mut ws = self.connect().await;
        send(
            &mut ws,
            json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": proto}),
        )
        .await;
        recv(&mut ws).await.unwrap();
        assert!(matches!(
            self.next_event().await,
            ServerEvent::Connected { .. }
        ));
        ws
    }

    fn addr(&self) -> SocketAddr {
        SocketAddr::new(IpAddr::V4(Ipv4Addr::LOCALHOST), self.handle.port)
    }

    async fn connect(&self) -> PhoneSocket {
        connect_pinned(self.addr(), &self.fp).await.unwrap()
    }

    fn token(&self) -> String {
        self.pairing.lock().unwrap().current_token(now()).value
    }

    fn pre_paired_key(&self, id: &str) -> String {
        let mut m = self.pairing.lock().unwrap();
        let t = m.current_token(now()).value;
        m.redeem(
            &t,
            &DeviceInfo {
                id: id.into(),
                name: "Pixel".into(),
            },
            now(),
        )
        .unwrap()
    }

    async fn next_event(&mut self) -> ServerEvent {
        timeout(Duration::from_secs(2), self.events.recv())
            .await
            .unwrap()
            .unwrap()
    }

    async fn next_input(&mut self) -> InputCommand {
        timeout(Duration::from_secs(2), self.input.recv())
            .await
            .unwrap()
            .unwrap()
    }
}

fn now() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap()
        .as_secs()
}

async fn send(ws: &mut PhoneSocket, v: Value) {
    ws.send(Message::Text(v.to_string().into())).await.unwrap();
}

/// Prochain message JSON non-ping, ou `None` si la connexion se ferme.
async fn recv(ws: &mut PhoneSocket) -> Option<Value> {
    loop {
        match timeout(Duration::from_secs(2), ws.next()).await.ok()? {
            Some(Ok(Message::Text(t))) => {
                let v: Value = serde_json::from_str(t.as_str()).unwrap();
                if v["t"] != "ping" {
                    return Some(v);
                }
            }
            Some(Ok(Message::Close(_))) | None | Some(Err(_)) => return None,
            Some(Ok(_)) => {}
        }
    }
}

fn pair_msg(token: &str, id: &str) -> Value {
    json!({"t": "pair", "token": token, "device": {"id": id, "name": "Pixel"}, "proto": 1})
}

#[tokio::test]
async fn pair_then_move_reaches_input_channel() {
    let mut h = Harness::new().await;
    let mut ws = h.connect().await;
    send(&mut ws, pair_msg(&h.token(), "a")).await;
    let reply = recv(&mut ws).await.unwrap();
    assert_eq!(reply["t"], "paired");
    assert_eq!(reply["deviceKey"].as_str().unwrap().len(), 43);
    assert_eq!(reply["pc"]["name"], "Bureau");
    assert!(matches!(h.next_event().await, ServerEvent::Paired { .. }));
    assert!(matches!(
        h.next_event().await,
        ServerEvent::Connected { .. }
    ));

    send(&mut ws, json!({"t": "m", "dx": 3.5, "dy": -2})).await;
    assert_eq!(
        h.next_input().await,
        InputCommand::Move { dx: 3.5, dy: -2.0 }
    );
}

#[tokio::test]
async fn wrong_token_gets_error_bad_token_and_close() {
    let h = Harness::new().await;
    h.token();
    let mut ws = h.connect().await;
    send(&mut ws, pair_msg("AAAAAAAAAAAAAAAAAAAAAA", "a")).await;
    assert_eq!(
        recv(&mut ws).await.unwrap(),
        json!({"t": "error", "code": "bad_token"})
    );
    assert_eq!(recv(&mut ws).await, None, "server closes after an error");
}

#[tokio::test]
async fn hello_with_saved_key_gets_welcome() {
    let mut h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1}),
    )
    .await;
    assert_eq!(recv(&mut ws).await.unwrap(), json!({"t": "welcome"}));
    assert!(
        matches!(h.next_event().await, ServerEvent::Connected { device_id } if device_id == "a")
    );
}

#[tokio::test]
async fn hello_proto_2_gets_welcome() {
    let h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 2}),
    )
    .await;
    assert_eq!(recv(&mut ws).await.unwrap(), json!({"t": "welcome"}));
}

#[tokio::test]
async fn theme_message_reaches_the_ui() {
    let mut h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 2}),
    )
    .await;
    recv(&mut ws).await.unwrap();
    assert!(matches!(
        h.next_event().await,
        ServerEvent::Connected { .. }
    ));
    send(
        &mut ws,
        json!({"t": "theme", "id": "nebula", "accent": "#a78bfa"}),
    )
    .await;
    assert_eq!(
        h.next_event().await,
        ServerEvent::Theme {
            id: "nebula".into(),
            accent: Some("#a78bfa".into()),
        }
    );
}

#[tokio::test]
async fn ping_gets_pong() {
    let h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1}),
    )
    .await;
    recv(&mut ws).await.unwrap();
    send(&mut ws, json!({"t": "ping"})).await;
    assert_eq!(recv(&mut ws).await.unwrap(), json!({"t": "pong"}));
}

#[tokio::test]
async fn no_first_message_closes_after_timeout() {
    let h = Harness::new().await;
    let mut ws = h.connect().await;
    assert_eq!(recv(&mut ws).await, None);
}

#[tokio::test]
async fn idle_session_times_out() {
    let mut h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1}),
    )
    .await;
    recv(&mut ws).await.unwrap();
    // Le client ne répond pas aux pings : la session doit expirer.
    assert_eq!(recv(&mut ws).await, None);
    assert_eq!(h.next_input().await, InputCommand::ReleaseAll);
}

#[tokio::test]
async fn second_device_replaces_first() {
    let mut h = Harness::new().await;
    let key_a = h.pre_paired_key("a");
    let key_b = h.pre_paired_key("b");
    let mut a = h.connect().await;
    send(
        &mut a,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key_a, "proto": 1}),
    )
    .await;
    recv(&mut a).await.unwrap();
    let mut b = h.connect().await;
    send(
        &mut b,
        json!({"t": "hello", "deviceId": "b", "deviceKey": key_b, "proto": 1}),
    )
    .await;
    assert_eq!(recv(&mut b).await.unwrap(), json!({"t": "welcome"}));
    assert_eq!(recv(&mut a).await, None, "first device is disconnected");

    let mut replaced = false;
    for _ in 0..6 {
        if let ServerEvent::Replaced { device_id } = h.next_event().await {
            assert_eq!(device_id, "a");
            replaced = true;
            break;
        }
    }
    assert!(replaced);
}

#[tokio::test]
async fn malformed_message_closes_session() {
    let mut h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1}),
    )
    .await;
    recv(&mut ws).await.unwrap();
    ws.send(Message::Text("{not json".into())).await.unwrap();
    assert_eq!(recv(&mut ws).await, None);
    assert_eq!(h.next_input().await, InputCommand::ReleaseAll);

    // Le serveur accepte toujours de nouvelles connexions.
    let mut again = h.connect().await;
    send(
        &mut again,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1}),
    )
    .await;
    assert_eq!(recv(&mut again).await.unwrap(), json!({"t": "welcome"}));
}

#[tokio::test]
async fn malformed_first_message_gets_invalid_message() {
    let h = Harness::new().await;
    let mut ws = h.connect().await;
    ws.send(Message::Text("{not json".into())).await.unwrap();
    assert_eq!(
        recv(&mut ws).await.unwrap(),
        json!({"t": "error", "code": "invalid_message"})
    );
}

#[tokio::test]
async fn proto_mismatch_rejected() {
    let h = Harness::new().await;
    let mut ws = h.connect().await;
    let mut msg = pair_msg(&h.token(), "a");
    msg["proto"] = json!(4);
    send(&mut ws, msg).await;
    assert_eq!(
        recv(&mut ws).await.unwrap(),
        json!({"t": "error", "code": "proto_mismatch"})
    );
}

#[tokio::test]
async fn repeated_failures_are_rate_limited() {
    let h = Harness::new().await;
    for _ in 0..5 {
        let mut ws = h.connect().await;
        send(
            &mut ws,
            json!({"t": "hello", "deviceId": "x", "deviceKey": "bad", "proto": 1}),
        )
        .await;
        assert_eq!(recv(&mut ws).await.unwrap()["code"], "bad_token");
    }
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "x", "deviceKey": "bad", "proto": 1}),
    )
    .await;
    assert_eq!(recv(&mut ws).await.unwrap()["code"], "rate_limited");
}

#[tokio::test]
async fn wrong_fingerprint_is_refused_by_client() {
    let h = Harness::new().await;
    let bad = "f".repeat(64);
    assert!(connect_pinned(h.addr(), &bad).await.is_err());
}

#[tokio::test]
async fn revoked_device_is_kicked_and_cannot_hello() {
    let mut h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let hello = json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1});
    let mut ws = h.connect().await;
    send(&mut ws, hello.clone()).await;
    assert_eq!(recv(&mut ws).await.unwrap(), json!({"t": "welcome"}));
    assert_eq!(h.handle.connected_device().as_deref(), Some("a"));

    assert!(h.pairing.lock().unwrap().revoke("a"));
    assert!(h.handle.kick("a"));
    assert_eq!(recv(&mut ws).await, None, "session is closed");

    let mut disconnected = false;
    for _ in 0..4 {
        if let ServerEvent::Disconnected { device_id } = h.next_event().await {
            assert_eq!(device_id, "a");
            disconnected = true;
            break;
        }
    }
    assert!(disconnected);
    assert_eq!(h.handle.connected_device(), None);

    let mut again = h.connect().await;
    send(&mut again, hello).await;
    assert_eq!(
        recv(&mut again).await.unwrap(),
        json!({"t": "error", "code": "revoked"})
    );
}

#[tokio::test]
async fn kick_of_another_device_does_nothing() {
    let h = Harness::new().await;
    let key = h.pre_paired_key("a");
    let mut ws = h.connect().await;
    send(
        &mut ws,
        json!({"t": "hello", "deviceId": "a", "deviceKey": key, "proto": 1}),
    )
    .await;
    recv(&mut ws).await.unwrap();
    assert!(!h.handle.kick("b"));
    send(&mut ws, json!({"t": "ping"})).await;
    assert_eq!(recv(&mut ws).await.unwrap(), json!({"t": "pong"}));
}

fn pad_msg(b: u16, lx: f32) -> Value {
    json!({"t": "pad", "b": b, "lx": lx, "ly": 0, "rx": 0, "ry": 0, "lt": 0, "rt": 1})
}

#[tokio::test]
async fn first_pad_frame_plugs_a_controller_then_updates_it() {
    let mut h = Harness::new().await;
    let mut ws = h.connected().await;
    send(&mut ws, pad_msg(0x1000, 1.0)).await;
    send(&mut ws, pad_msg(0, 0.0)).await;
    let calls = h.pad_calls(3).await;
    assert_eq!(calls[0], PadCall::Plugged);
    assert_eq!(
        calls[1],
        PadCall::Update(PadReport {
            buttons: 0x1000,
            lx: 32767,
            ly: 0,
            rx: 0,
            ry: 0,
            lt: 0,
            rt: 255,
        })
    );
    assert!(matches!(calls[2], PadCall::Update(r) if r.buttons == 0));
}

#[tokio::test]
async fn pad_end_unplugs_the_controller() {
    let mut h = Harness::new().await;
    let mut ws = h.connected().await;
    send(&mut ws, pad_msg(0, 0.0)).await;
    send(&mut ws, json!({"t": "padEnd"})).await;
    assert_eq!(h.pad_calls(3).await[2], PadCall::Unplugged);
}

#[tokio::test]
async fn closing_the_session_unplugs_the_controller() {
    let mut h = Harness::new().await;
    let mut ws = h.connected().await;
    send(&mut ws, pad_msg(0, 0.0)).await;
    h.pad_calls(2).await;
    ws.close(None).await.unwrap();
    assert_eq!(h.pad_calls(3).await[2], PadCall::Unplugged);
}

#[tokio::test]
async fn missing_driver_is_reported_once() {
    let mut h = Harness::with_pads(FakePads::no_driver()).await;
    let mut ws = h.connected().await;
    for _ in 0..3 {
        send(&mut ws, pad_msg(0, 0.0)).await;
    }
    send(&mut ws, json!({"t": "ping"})).await;
    assert_eq!(
        recv(&mut ws).await.unwrap(),
        json!({"t": "padStatus", "state": "no_driver"})
    );
    assert_eq!(recv(&mut ws).await.unwrap(), json!({"t": "pong"}));
    assert_eq!(
        h.next_event().await,
        ServerEvent::PadUnavailable {
            status: orbitale_core::protocol::PadStatus::NoDriver
        }
    );
    assert_eq!(h.pads.log(), vec![PadCall::PlugFailed]);
}

/// Envoie un ping et renvoie tout ce qui arrive avant le pong.
async fn until_pong(ws: &mut PhoneSocket) -> Vec<Value> {
    send(ws, json!({"t": "ping"})).await;
    let mut seen = Vec::new();
    loop {
        let v = recv(ws).await.expect("pong attendu");
        if v["t"] == "pong" {
            return seen;
        }
        seen.push(v);
    }
}

#[tokio::test]
async fn rumble_reaches_a_v3_phone() {
    let mut h = Harness::new().await;
    let mut ws = h.connected_with_proto(3).await;
    send(&mut ws, pad_msg(0, 0.0)).await;
    h.pad_calls(2).await;
    h.pads.rumble(255, 0);
    assert_eq!(
        recv(&mut ws).await.unwrap(),
        json!({"t": "rumble", "l": 1.0, "r": 0.0})
    );
}

#[tokio::test]
async fn rumble_is_not_sent_to_a_v2_phone() {
    let mut h = Harness::new().await;
    let mut ws = h.connected().await;
    send(&mut ws, pad_msg(0, 0.0)).await;
    h.pad_calls(2).await;
    h.pads.rumble(255, 255);
    tokio::time::sleep(Duration::from_millis(50)).await;
    assert_eq!(until_pong(&mut ws).await, Vec::<Value>::new());
}

#[tokio::test]
async fn unplug_sends_zero_once_and_nothing_after() {
    let mut h = Harness::new().await;
    let mut ws = h.connected_with_proto(3).await;
    send(&mut ws, pad_msg(0, 0.0)).await;
    h.pad_calls(2).await;
    h.pads.rumble(0, 128);
    recv(&mut ws).await.unwrap();
    send(&mut ws, json!({"t": "padEnd"})).await;
    h.pad_calls(3).await;
    // Une notification tardive du pilote ne doit plus rien envoyer.
    h.pads.rumble(255, 255);
    tokio::time::sleep(Duration::from_millis(50)).await;
    assert_eq!(
        until_pong(&mut ws).await,
        vec![json!({"t": "rumble", "l": 0.0, "r": 0.0})]
    );
}
