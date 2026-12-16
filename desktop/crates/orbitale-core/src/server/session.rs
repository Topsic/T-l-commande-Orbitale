//! Une connexion : authentification, puis relais des commandes.

use std::net::{IpAddr, SocketAddr};
use std::sync::atomic::Ordering;
use std::sync::Arc;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use futures_util::{SinkExt, StreamExt};
use tokio::io::{AsyncRead, AsyncWrite};
use tokio::net::TcpStream;
use tokio::sync::mpsc;
use tokio::time::{interval, timeout, MissedTickBehavior};
use tokio_rustls::TlsAcceptor;
use tokio_tungstenite::tungstenite::protocol::WebSocketConfig;
use tokio_tungstenite::tungstenite::Message;
use tokio_tungstenite::WebSocketStream;
use tokio_util::sync::CancellationToken;

use super::{Active, InputCommand, ServerEvent, Shared, MAX_FRAME_BYTES};
use crate::input::gamepad::{PadReport, RumbleSink, VirtualPad};
use crate::net::is_allowed_peer;
use crate::protocol::{
    parse_client, ClientMsg, ErrorCode, PadStatus, ServerMsg, MIN_PROTO_VERSION, PROTO_VERSION,
};

fn now_secs() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs())
}

/// Résultat d'une authentification réussie.
struct Authenticated {
    device_id: String,
    proto: u32,
    reply: ServerMsg,
    /// Nom de l'appareil s'il vient d'être appairé.
    new_device: Option<String>,
}

pub(super) async fn run(
    shared: Arc<Shared>,
    tcp: TcpStream,
    peer: SocketAddr,
    acceptor: TlsAcceptor,
    shutdown: CancellationToken,
) {
    if !is_allowed_peer(peer.ip()) {
        return;
    }
    let deadline = shared.cfg.first_message_timeout;
    let Ok(Ok(tls)) = timeout(deadline, acceptor.accept(tcp)).await else {
        return;
    };
    let ws_cfg = WebSocketConfig::default()
        .max_message_size(Some(MAX_FRAME_BYTES))
        .max_frame_size(Some(MAX_FRAME_BYTES));
    let Ok(Ok(mut ws)) = timeout(
        deadline,
        tokio_tungstenite::accept_async_with_config(tls, Some(ws_cfg)),
    )
    .await
    else {
        return;
    };

    let Ok(Some(first)) = timeout(deadline, next_text(&mut ws)).await else {
        close(&mut ws).await;
        return;
    };
    let auth = match authenticate(&shared, peer.ip(), &first) {
        Ok(auth) => auth,
        Err(code) => {
            let _ = send(&mut ws, &ServerMsg::Error { code }).await;
            close(&mut ws).await;
            return;
        }
    };

    let session = shared.next_session.fetch_add(1, Ordering::Relaxed);
    let cancel = shutdown.child_token();
    let previous = shared
        .active
        .lock()
        .expect("verrou de session")
        .replace(Active {
            session,
            device_id: auth.device_id.clone(),
            cancel: cancel.clone(),
        });
    if let Some(old) = previous {
        old.cancel.cancel();
        shared.emit(ServerEvent::Replaced {
            device_id: old.device_id,
        });
    }

    if send(&mut ws, &auth.reply).await.is_ok() {
        if let Some(name) = auth.new_device {
            shared.emit(ServerEvent::Paired {
                device_id: auth.device_id.clone(),
                name,
            });
        }
        shared.emit(ServerEvent::Connected {
            device_id: auth.device_id.clone(),
        });
        relay(&shared, &mut ws, &cancel, auth.proto).await;
    }
    close(&mut ws).await;

    let _ = shared.input.send(InputCommand::ReleaseAll).await;
    let mut active = shared.active.lock().expect("verrou de session");
    if active.as_ref().is_some_and(|a| a.session == session) {
        *active = None;
        drop(active);
        shared.emit(ServerEvent::Disconnected {
            device_id: auth.device_id,
        });
    }
}

fn authenticate(shared: &Shared, ip: IpAddr, text: &str) -> Result<Authenticated, ErrorCode> {
    let msg = parse_client(text).map_err(|_| ErrorCode::InvalidMessage)?;
    let proto = match &msg {
        ClientMsg::Pair { proto, .. } | ClientMsg::Hello { proto, .. } => *proto,
        _ => return Err(ErrorCode::InvalidMessage),
    };
    if !(MIN_PROTO_VERSION..=PROTO_VERSION).contains(&proto) {
        return Err(ErrorCode::ProtoMismatch);
    }
    let now = now_secs();
    if !shared.limiter.lock().expect("verrou").check(ip, now) {
        return Err(ErrorCode::RateLimited);
    }
    let mut pairing = shared.pairing.lock().expect("verrou d'appairage");
    let result = match msg {
        ClientMsg::Pair { token, device, .. } => {
            pairing
                .redeem(&token, &device, now)
                .map(|device_key| Authenticated {
                    device_id: device.id,
                    proto,
                    reply: ServerMsg::Paired {
                        device_key,
                        pc: shared.cfg.pc.clone(),
                    },
                    new_device: Some(device.name),
                })
        }
        ClientMsg::Hello {
            device_id,
            device_key,
            ..
        } => pairing
            .authenticate(&device_id, &device_key)
            .map(|()| Authenticated {
                device_id,
                proto,
                reply: ServerMsg::Welcome,
                new_device: None,
            }),
        _ => unreachable!("filtré plus haut"),
    };
    drop(pairing);
    if result.is_err() {
        shared
            .limiter
            .lock()
            .expect("verrou")
            .record_failure(ip, now);
    }
    result
}

/// Première version du protocole qui reçoit `rumble`.
const RUMBLE_PROTO: u32 = 3;

fn motor(raw: u8) -> f32 {
    f32::from(raw) / f32::from(u8::MAX)
}

/// Manette de la session.
enum PadSlot {
    Idle,
    Plugged(Box<dyn VirtualPad>),
    /// Échec signalé une fois ; pas de nouvel essai avant `padEnd`.
    Unavailable,
}

/// Branche la manette au besoin puis lui transmet l'état. Renvoie le statut
/// à signaler au téléphone, la première fois seulement.
fn drive_pad(
    shared: &Shared,
    slot: &mut PadSlot,
    report: &PadReport,
    rumble: impl FnOnce() -> RumbleSink,
) -> Option<PadStatus> {
    if matches!(slot, PadSlot::Idle) {
        match shared.pads.plug(rumble()) {
            Ok(pad) => *slot = PadSlot::Plugged(pad),
            Err(status) => {
                *slot = PadSlot::Unavailable;
                return Some(status);
            }
        }
    }
    if let PadSlot::Plugged(pad) = slot {
        if let Err(status) = pad.update(report) {
            *slot = PadSlot::Unavailable;
            return Some(status);
        }
    }
    None
}

/// Boucle de session : relaie les commandes jusqu'à fermeture, silence ou remplacement.
async fn relay<S>(
    shared: &Shared,
    ws: &mut WebSocketStream<S>,
    cancel: &CancellationToken,
    proto: u32,
) where
    S: AsyncRead + AsyncWrite + Unpin,
{
    let mut ping = interval(shared.cfg.ping_interval);
    ping.set_missed_tick_behavior(MissedTickBehavior::Delay);
    ping.tick().await;
    let mut last_seen = Instant::now();
    // Débranchée à la sortie de la fonction, quelle qu'en soit la raison.
    let mut pad = PadSlot::Idle;
    // Vibrations : chaque branchement a son numéro, pour ignorer les
    // notifications tardives d'une manette déjà débranchée.
    let (rumble_tx, mut rumble_rx) = mpsc::unbounded_channel::<(u64, u8, u8)>();
    let mut plug_gen: u64 = 0;
    let mut rumbling = false;
    let wants_rumble = proto >= RUMBLE_PROTO;
    loop {
        tokio::select! {
            _ = cancel.cancelled() => return,
            Some((g, large, small)) = rumble_rx.recv() => {
                if g != plug_gen || !wants_rumble || !matches!(pad, PadSlot::Plugged(_)) {
                    continue;
                }
                rumbling = large > 0 || small > 0;
                let msg = ServerMsg::Rumble { l: motor(large), r: motor(small) };
                if send(ws, &msg).await.is_err() {
                    return;
                }
            }
            _ = ping.tick() => {
                if last_seen.elapsed() >= shared.cfg.idle_timeout
                    || send(ws, &ServerMsg::Ping).await.is_err()
                {
                    return;
                }
            }
            frame = ws.next() => {
                let text = match frame {
                    Some(Ok(Message::Text(t))) => t,
                    Some(Ok(Message::Ping(_) | Message::Pong(_) | Message::Frame(_))) => {
                        last_seen = Instant::now();
                        continue;
                    }
                    // Binaire, fermeture, erreur ou fin de flux : on arrête.
                    _ => return,
                };
                last_seen = Instant::now();
                let Ok(msg) = parse_client(text.as_str()) else { return };
                let command = match msg {
                    ClientMsg::Move { dx, dy } => InputCommand::Move { dx, dy },
                    ClientMsg::Button { btn, a } => InputCommand::Button { btn, action: a },
                    ClientMsg::Scroll { dx, dy } => InputCommand::Scroll { dx, dy },
                    ClientMsg::Txt { v } => InputCommand::Text(v),
                    ClientMsg::Key { key, mods, a } => InputCommand::Key { key, mods, action: a },
                    ClientMsg::Ping => {
                        if send(ws, &ServerMsg::Pong).await.is_err() {
                            return;
                        }
                        continue;
                    }
                    ClientMsg::Pong => continue,
                    ClientMsg::Theme { id, accent } => {
                        shared.emit(ServerEvent::Theme { id, accent });
                        continue;
                    }
                    ClientMsg::Pad { b, lx, ly, rx, ry, lt, rt } => {
                        let report = PadReport::from_message(b, [lx, ly, rx, ry], lt, rt);
                        let sink = || -> RumbleSink {
                            plug_gen += 1;
                            let (g, tx) = (plug_gen, rumble_tx.clone());
                            Box::new(move |large, small| {
                                let _ = tx.send((g, large, small));
                            })
                        };
                        if let Some(status) = drive_pad(shared, &mut pad, &report, sink) {
                            shared.emit(ServerEvent::PadUnavailable { status });
                            if send(ws, &ServerMsg::PadStatus { state: status }).await.is_err() {
                                return;
                            }
                        }
                        continue;
                    }
                    ClientMsg::PadEnd => {
                        let was_rumbling = rumbling && matches!(pad, PadSlot::Plugged(_));
                        pad = PadSlot::Idle;
                        rumbling = false;
                        if was_rumbling && wants_rumble {
                            let stop = ServerMsg::Rumble { l: 0.0, r: 0.0 };
                            if send(ws, &stop).await.is_err() {
                                return;
                            }
                        }
                        continue;
                    }
                    ClientMsg::Pair { .. } | ClientMsg::Hello { .. } => return,
                };
                if shared.input.send(command).await.is_err() {
                    return;
                }
            }
        }
    }
}

/// Prochain message texte ; un message binaire compte comme invalide.
async fn next_text<S>(ws: &mut WebSocketStream<S>) -> Option<String>
where
    S: AsyncRead + AsyncWrite + Unpin,
{
    loop {
        match ws.next().await? {
            Ok(Message::Text(t)) => return Some(t.as_str().to_owned()),
            Ok(Message::Binary(_)) => return Some(String::new()),
            Ok(Message::Ping(_) | Message::Pong(_) | Message::Frame(_)) => {}
            Ok(Message::Close(_)) | Err(_) => return None,
        }
    }
}

async fn send<S>(ws: &mut WebSocketStream<S>, msg: &ServerMsg) -> Result<(), ()>
where
    S: AsyncRead + AsyncWrite + Unpin,
{
    let json = serde_json::to_string(msg).map_err(|_| ())?;
    ws.send(Message::Text(json.into())).await.map_err(|_| ())
}

async fn close<S>(ws: &mut WebSocketStream<S>)
where
    S: AsyncRead + AsyncWrite + Unpin,
{
    let _ = timeout(Duration::from_secs(1), ws.close(None)).await;
}
