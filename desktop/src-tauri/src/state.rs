//! État partagé de l'appli : appairage, serveur et identité.

use orbitale_core::input::gamepad::PadBackend;
use std::path::Path;
use std::sync::{Arc, Mutex};

use anyhow::Context;
use orbitale_core::net::private_ipv4s;
use orbitale_core::pairing::{DeviceStore, PairingManager};
use orbitale_core::protocol::PcInfo;
use orbitale_core::server::{start, InputCommand, ServerConfig, ServerEvent, ServerHandle};
use orbitale_core::tls::{fingerprint, load_or_create_identity, server_config};
use tokio::sync::mpsc;

use crate::commands::PairingContext;
use crate::theme::ThemeStore;

pub struct AppState {
    pub pairing: Arc<Mutex<PairingManager>>,
    pub server: ServerHandle,
    pub identity_fp: String,
    pub pc_name: String,
    pub theme: ThemeStore,
}

impl AppState {
    /// Charge l'identité et les appareils depuis `data_dir`, puis démarre le serveur.
    /// Les commandes reçues partent vers `input` ; les événements sont rendus.
    pub async fn start(
        data_dir: &Path,
        input: mpsc::Sender<InputCommand>,
    ) -> anyhow::Result<(Self, mpsc::Receiver<ServerEvent>)> {
        let identity = load_or_create_identity(data_dir)?;
        let identity_fp = fingerprint(&identity.cert_der);
        let store = DeviceStore::open(data_dir.join("appareils.json"));
        let pairing = Arc::new(Mutex::new(
            PairingManager::new(store).context("lecture de appareils.json")?,
        ));
        let pc_name = pc_name();
        let pc = PcInfo {
            // L'empreinte identifie ce PC de façon stable, sans fichier de plus.
            id: identity_fp[..16].to_owned(),
            name: pc_name.clone(),
        };
        let (events_tx, events) = mpsc::channel(64);
        let server = start(
            ServerConfig::lan(pc),
            server_config(&identity)?,
            pairing.clone(),
            input,
            events_tx,
            pad_backend(),
        )
        .await?;
        let state = Self {
            pairing,
            server,
            identity_fp,
            pc_name,
            theme: ThemeStore::new(data_dir),
        };
        Ok((state, events))
    }

    /// Les adresses sont relues à chaque fois : le Wi-Fi peut changer.
    pub fn context(&self) -> PairingContext {
        PairingContext {
            hosts: private_ipv4s(),
            port: self.server.port,
            fingerprint: self.identity_fp.clone(),
            pc_name: self.pc_name.clone(),
        }
    }

    /// Nom affiché d'un appareil appairé.
    pub fn device_name(&self, device_id: &str) -> Option<String> {
        let pairing = self.pairing.lock().ok()?;
        pairing
            .devices()
            .into_iter()
            .find(|d| d.id == device_id)
            .map(|d| d.name)
    }
}

fn pc_name() -> String {
    std::env::var("COMPUTERNAME")
        .or_else(|_| std::env::var("HOSTNAME"))
        .unwrap_or_else(|_| "PC".to_owned())
}

/// Manettes ViGEmBus sous Windows ; ailleurs, pilote toujours absent.
fn pad_backend() -> Arc<dyn PadBackend> {
    #[cfg(windows)]
    return Arc::new(orbitale_core::input::gamepad::VigemPads);
    #[cfg(not(windows))]
    return Arc::new(orbitale_core::input::gamepad::NoPads);
}
