//! Commandes appelées par l'interface de la fenêtre.

use std::net::Ipv4Addr;
use std::time::{SystemTime, UNIX_EPOCH};

use orbitale_core::pairing::{qr_svg, DeviceRecord, PairingManager, PairingUri};
use serde::Serialize;
use tauri::{AppHandle, Emitter, State};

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

/// Appareil appairé, tel qu'affiché dans la fenêtre.
#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceView {
    pub id: String,
    pub name: String,
    pub paired_at: u64,
    pub last_seen: Option<u64>,
    pub connected: bool,
}

/// Appareils non révoqués, le plus récemment appairé d'abord.
pub fn device_views(devices: Vec<DeviceRecord>, connected: Option<&str>) -> Vec<DeviceView> {
    let mut views: Vec<DeviceView> = devices
        .into_iter()
        .map(|d| DeviceView {
            connected: connected == Some(d.id.as_str()),
            id: d.id,
            name: d.name,
            paired_at: d.paired_at,
            last_seen: d.last_seen,
        })
        .collect();
    views.sort_by_key(|v| std::cmp::Reverse(v.paired_at));
    views
}

#[tauri::command]
pub fn list_devices(state: State<'_, AppState>) -> Result<Vec<DeviceView>, String> {
    let devices = state.pairing.lock().map_err(|e| e.to_string())?.devices();
    Ok(device_views(
        devices,
        state.server.connected_device().as_deref(),
    ))
}

/// Révoque un appareil : sa clé est refusée et sa session éventuelle fermée.
#[tauri::command]
pub fn revoke_device(
    app: AppHandle,
    state: State<'_, AppState>,
    id: String,
) -> Result<bool, String> {
    let revoked = state.pairing.lock().map_err(|e| e.to_string())?.revoke(&id);
    state.server.kick(&id);
    let _ = app.emit("devices-changed", ());
    Ok(revoked)
}

#[tauri::command]
pub fn get_autostart(app: AppHandle) -> Result<bool, String> {
    use tauri_plugin_autostart::ManagerExt;
    app.autolaunch().is_enabled().map_err(|e| e.to_string())
}

#[tauri::command]
pub fn set_autostart(app: AppHandle, enabled: bool) -> Result<(), String> {
    use tauri_plugin_autostart::ManagerExt;
    let launcher = app.autolaunch();
    let result = if enabled {
        launcher.enable()
    } else {
        launcher.disable()
    };
    result.map_err(|e| e.to_string())
}

#[tauri::command]
pub fn firewall_rule_present() -> bool {
    crate::system::firewall_rule_present()
}

/// Thème courant de la fenêtre, lu au démarrage de l'interface.
#[tauri::command]
pub fn get_theme(state: State<'_, AppState>) -> crate::theme::ThemeChoice {
    state.theme.load()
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
    fn device_views_mark_the_connected_device() {
        use orbitale_core::pairing::DeviceRecord;
        let record = |id: &str, paired_at| DeviceRecord {
            id: id.into(),
            name: format!("Tel {id}"),
            key_hash: String::new(),
            paired_at,
            last_seen: None,
            revoked: false,
        };
        let views = device_views(vec![record("a", 10), record("b", 20)], Some("b"));
        assert_eq!(views.len(), 2);
        assert_eq!(views[0].id, "b", "most recently paired first");
        assert!(views[0].connected);
        assert!(!views[1].connected);
        assert_eq!(views[1].name, "Tel a");
        assert_eq!(views[1].paired_at, 10);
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
