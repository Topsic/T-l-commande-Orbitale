//! Commandes appelées par l'interface de la fenêtre.

use std::net::Ipv4Addr;
use std::time::{SystemTime, UNIX_EPOCH};

use orbitale_core::pairing::{qr_svg, PairingManager, PairingUri};
use serde::Serialize;
use tauri::State;

use crate::state::AppState;

/// Ce qu'il faut pour construire l'URI d'appairage, hors jeton.
#[derive(Debug, Clone)]
pub struct PairingContext {
    pub hosts: Vec<Ipv4Addr>,
    pub port: u16,
    pub fingerprint: String,
    pub pc_name: String,
}

/// QR code et informations affichées dans la fenêtre.
#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PairingView {
    pub svg: String,
    pub uri: String,
    pub expires_at: u64,
    pub port: u16,
    pub hosts: Vec<String>,
    pub pc_name: String,
}

pub fn now_secs() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs())
}

/// Vue du jeton courant ; `refresh` force un nouveau jeton.
pub fn pairing_view(
    pairing: &mut PairingManager,
    ctx: &PairingContext,
    now: u64,
    refresh: bool,
) -> anyhow::Result<PairingView> {
    let token = if refresh {
        pairing.refresh_token(now)
    } else {
        pairing.current_token(now)
    };
    let uri = PairingUri {
        hosts: ctx.hosts.clone(),
        port: ctx.port,
        token: token.value,
        fingerprint: ctx.fingerprint.clone(),
        pc_name: ctx.pc_name.clone(),
    }
    .to_uri();
    Ok(PairingView {
        svg: qr_svg(&uri)?,
        uri,
        expires_at: token.expires_at,
        port: ctx.port,
        hosts: ctx.hosts.iter().map(Ipv4Addr::to_string).collect(),
        pc_name: ctx.pc_name.clone(),
    })
}

fn view_from_state(state: &AppState, refresh: bool) -> Result<PairingView, String> {
    let mut pairing = state.pairing.lock().map_err(|e| e.to_string())?;
    let view = pairing_view(&mut pairing, &state.context(), now_secs(), refresh)
        .map_err(|e| e.to_string())?;
    // En développement, l'URI est affichée pour l'exemple `fake_phone`.
    #[cfg(debug_assertions)]
    eprintln!("URI d'appairage : {}", view.uri);
    Ok(view)
}

#[tauri::command]
pub fn get_pairing(state: State<'_, AppState>) -> Result<PairingView, String> {
    view_from_state(&state, false)
}

#[tauri::command]
pub fn refresh_pairing(state: State<'_, AppState>) -> Result<PairingView, String> {
    view_from_state(&state, true)
}

#[cfg(test)]
mod tests {
    use super::*;
    use orbitale_core::pairing::{DeviceStore, PairingManager};

    #[test]
    fn pairing_view_contains_current_token_and_port() {
        let dir = tempfile::tempdir().unwrap();
        let mut pairing =
            PairingManager::new(DeviceStore::open(dir.path().join("a.json"))).unwrap();
        let ctx = PairingContext {
            hosts: vec!["192.168.1.20".parse().unwrap()],
            port: 47_803,
            fingerprint: "ab".repeat(32),
            pc_name: "Bureau".into(),
        };
        let view = pairing_view(&mut pairing, &ctx, 1_000, false).unwrap();
        let token = pairing.current_token(1_000).value;
        assert!(view.uri.contains(&format!("t={token}")), "{}", view.uri);
        assert!(view.uri.contains("p=47803"));
        assert_eq!(view.port, 47_803);
        assert_eq!(view.expires_at, 1_300);
        assert!(view.svg.contains("<svg"));
    }

    #[test]
    fn refreshed_view_has_a_new_token() {
        let dir = tempfile::tempdir().unwrap();
        let mut pairing =
            PairingManager::new(DeviceStore::open(dir.path().join("a.json"))).unwrap();
        let ctx = PairingContext {
            hosts: vec!["10.0.0.5".parse().unwrap()],
            port: 47_800,
            fingerprint: "cd".repeat(32),
            pc_name: "Bureau".into(),
        };
        let a = pairing_view(&mut pairing, &ctx, 1_000, false).unwrap();
        let b = pairing_view(&mut pairing, &ctx, 1_001, true).unwrap();
        assert_ne!(a.uri, b.uri);
    }
}
