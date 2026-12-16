// Masque la console Windows en release.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod commands;
mod state;

use orbitale_core::server::ServerEvent;
use serde::Serialize;
use tauri::{AppHandle, Emitter, Manager};

use crate::state::{AppState, ServerChannels};

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
struct DevicePayload {
    device_id: String,
    name: Option<String>,
}

fn main() {
    eprintln!("Télécommande Orbitale {}", orbitale_core::version());
    tauri::Builder::default()
        .setup(|app| {
            let data_dir = app.path().app_data_dir()?;
            let (state, channels) = tauri::async_runtime::block_on(AppState::start(&data_dir))?;
            app.manage(state);
            relay(app.handle().clone(), channels);
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            commands::get_pairing,
            commands::refresh_pairing
        ])
        .run(tauri::generate_context!())
        .expect("erreur au lancement de Télécommande Orbitale");
}

/// Relaie les événements du serveur vers la fenêtre.
fn relay(app: AppHandle, channels: ServerChannels) {
    let ServerChannels {
        mut input,
        mut events,
    } = channels;
    // L'injection arrive avec feature/input-injection : d'ici là, on vide le canal.
    tauri::async_runtime::spawn(async move { while input.recv().await.is_some() {} });
    tauri::async_runtime::spawn(async move {
        while let Some(event) = events.recv().await {
            let name = |id: &str| app.state::<AppState>().device_name(id);
            let _ = match event {
                ServerEvent::Paired { .. } => app.emit("pairing-changed", ()),
                ServerEvent::Connected { device_id } => {
                    let name = name(&device_id);
                    app.emit("device-connected", DevicePayload { device_id, name })
                }
                ServerEvent::Disconnected { device_id } | ServerEvent::Replaced { device_id } => {
                    app.emit(
                        "device-disconnected",
                        DevicePayload {
                            device_id,
                            name: None,
                        },
                    )
                }
            };
        }
    });
}
