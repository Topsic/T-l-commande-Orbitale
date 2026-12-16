//! Serveur WSS : accepte un téléphone à la fois et transmet ses commandes.

mod session;

use std::net::{IpAddr, Ipv4Addr};
use std::sync::atomic::AtomicU64;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use tokio::net::TcpListener;
use tokio::sync::mpsc;
use tokio_rustls::TlsAcceptor;
use tokio_util::sync::CancellationToken;

use crate::input::gamepad::PadBackend;
use crate::net::{bind_with_fallback, DEFAULT_PORT, LAST_FALLBACK_PORT};
use crate::pairing::{PairingManager, RateLimiter};
use crate::protocol::{BtnAction, KeyAction, KeyName, Modifier, MouseBtn, PadStatus, PcInfo};

/// Taille maximale d'un message ou d'une trame WebSocket.
pub const MAX_FRAME_BYTES: usize = 16 * 1024;

/// Réglages du serveur.
#[derive(Debug, Clone)]
pub struct ServerConfig {
    /// Premier et dernier port essayés, inclus. `(0, 0)` : port choisi par le système.
    pub port_range: (u16, u16),
    pub bind: IpAddr,
    pub pc: PcInfo,
    /// Délai pour recevoir `pair` ou `hello` après la connexion.
    pub first_message_timeout: Duration,
    /// Silence du téléphone au-delà duquel la session est fermée.
    pub idle_timeout: Duration,
    pub ping_interval: Duration,
}

impl ServerConfig {
    /// Valeurs de production (`docs/protocol.md`).
    pub fn lan(pc: PcInfo) -> Self {
        Self {
            port_range: (DEFAULT_PORT, LAST_FALLBACK_PORT),
            bind: IpAddr::V4(Ipv4Addr::UNSPECIFIED),
            pc,
            first_message_timeout: Duration::from_secs(5),
            idle_timeout: Duration::from_secs(15),
            ping_interval: Duration::from_secs(5),
        }
    }
}

/// Commande à injecter sur le PC.
#[derive(Debug, Clone, PartialEq)]
pub enum InputCommand {
    Move {
        dx: f32,
        dy: f32,
    },
    Button {
        btn: MouseBtn,
        action: BtnAction,
    },
    Scroll {
        dx: f32,
        dy: f32,
    },
    Text(String),
    Key {
        key: KeyName,
        mods: Vec<Modifier>,
        action: KeyAction,
    },
    /// Relâcher tout bouton ou touche encore enfoncé (fin de session).
    ReleaseAll,
}

/// Événement destiné à l'interface du PC.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ServerEvent {
    Paired {
        device_id: String,
        name: String,
    },
    Connected {
        device_id: String,
    },
    Disconnected {
        device_id: String,
    },
    /// Un autre appareil a pris le contrôle.
    Replaced {
        device_id: String,
    },
    /// Le téléphone connecté a choisi un thème.
    Theme {
        id: String,
        accent: Option<String>,
    },
    /// La manette virtuelle n'a pas pu être branchée.
    PadUnavailable {
        status: PadStatus,
    },
}

/// Serveur démarré ; il s'arrête quand la poignée est abandonnée.
pub struct ServerHandle {
    pub port: u16,
    shutdown: CancellationToken,
    shared: Arc<Shared>,
}

impl ServerHandle {
    pub fn stop(&self) {
        self.shutdown.cancel();
    }

    /// Ferme la session de `device_id` si c'est l'appareil connecté (après
    /// une révocation, par exemple). Renvoie `true` si une session a été fermée.
    pub fn kick(&self, device_id: &str) -> bool {
        let active = self.shared.active.lock().expect("verrou de session");
        match active.as_ref() {
            Some(a) if a.device_id == device_id => {
                a.cancel.cancel();
                true
            }
            _ => false,
        }
    }

    /// Identifiant de l'appareil actuellement connecté.
    pub fn connected_device(&self) -> Option<String> {
        let active = self.shared.active.lock().expect("verrou de session");
        active.as_ref().map(|a| a.device_id.clone())
    }
}

impl Drop for ServerHandle {
    fn drop(&mut self) {
        self.shutdown.cancel();
    }
}

struct Active {
    session: u64,
    device_id: String,
    cancel: CancellationToken,
}

struct Shared {
    cfg: ServerConfig,
    pairing: Arc<Mutex<PairingManager>>,
    limiter: Mutex<RateLimiter>,
    input: mpsc::Sender<InputCommand>,
    events: mpsc::Sender<ServerEvent>,
    pads: Arc<dyn PadBackend>,
    active: Mutex<Option<Active>>,
    next_session: AtomicU64,
}

impl Shared {
    fn emit(&self, event: ServerEvent) {
        // L'interface peut être lente ou absente : on ne bloque jamais la session.
        let _ = self.events.try_send(event);
    }
}

/// Démarre le serveur en tâche de fond.
pub async fn start(
    cfg: ServerConfig,
    tls: Arc<rustls::ServerConfig>,
    pairing: Arc<Mutex<PairingManager>>,
    input: mpsc::Sender<InputCommand>,
    events: mpsc::Sender<ServerEvent>,
    pads: Arc<dyn PadBackend>,
) -> anyhow::Result<ServerHandle> {
    let (listener, port) = bind_with_fallback(cfg.bind, cfg.port_range.0, cfg.port_range.1).await?;
    let shutdown = CancellationToken::new();
    let shared = Arc::new(Shared {
        cfg,
        pairing,
        limiter: Mutex::new(RateLimiter::default()),
        input,
        events,
        pads,
        active: Mutex::new(None),
        next_session: AtomicU64::new(1),
    });
    tokio::spawn(accept_loop(
        listener,
        shared.clone(),
        TlsAcceptor::from(tls),
        shutdown.clone(),
    ));
    Ok(ServerHandle {
        port,
        shutdown,
        shared,
    })
}

async fn accept_loop(
    listener: TcpListener,
    shared: Arc<Shared>,
    acceptor: TlsAcceptor,
    shutdown: CancellationToken,
) {
    loop {
        tokio::select! {
            _ = shutdown.cancelled() => break,
            accepted = listener.accept() => {
                let Ok((tcp, peer)) = accepted else { continue };
                // Les déplacements sont de petits messages fréquents : sans
                // ça, Nagle les retient jusqu'à 200 ms (curseur saccadé).
                let _ = tcp.set_nodelay(true);
                tokio::spawn(session::run(
                    shared.clone(),
                    tcp,
                    peer,
                    acceptor.clone(),
                    shutdown.child_token(),
                ));
            }
        }
    }
}
