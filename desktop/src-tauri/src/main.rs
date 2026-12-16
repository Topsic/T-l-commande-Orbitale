// Masque la console Windows en release.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod commands;
mod state;
mod system;
mod theme;

use orbitale_core::input::{spawn_input_worker, EnigoBackend};
use orbitale_core::server::ServerEvent;
use serde::Serialize;
use tauri::{AppHandle, Emitter, Manager, WindowEvent};
use tauri_plugin_autostart::MacosLauncher;

use crate::state::AppState;
use crate::theme::ThemeChoice;

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
struct DevicePayload {
    device_id: String,
    name: Option<String>,
}

fn main() {
    eprintln!("Télécommande Orbitale {}", orbitale_core::version());
    tauri::Builder::default()
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_autostart::init(
            MacosLauncher::LaunchAgent,
            Some(vec![system::HIDDEN_ARG]),
        ))
        // Fermer la fenêtre la masque : l'appli reste joignable depuis la
        // zone de notification.
        .on_window_event(|window, event| {
            if let WindowEvent::CloseRequested { api, .. } = event {
                api.prevent_close();
                let _ = window.hide();
            }
        })
        .setup(|app| {
            let data_dir = app.path().app_data_dir()?;
            let input = spawn_input_worker(EnigoBackend::new);
            let (state, events) =
                tauri::async_runtime::block_on(AppState::start(&data_dir, input))?;
            app.manage(state);
            system::install_tray(app.handle())?;
            if std::env::args().any(|a| a == system::HIDDEN_ARG) {
                if let Some(window) = app.get_webview_window("main") {
                    window.hide()?;
                }
            }
            relay(app.handle().clone(), events);
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            commands::get_pairing,
            commands::refresh_pairing,
            commands::list_devices,
            commands::revoke_device,
            commands::get_autostart,
            commands::set_autostart,
            commands::firewall_rule_present,
            commands::get_theme
        ])
        .run(tauri::generate_context!())
        .expect("erreur au lancement de Télécommande Orbitale");
}

/// Relaie les événements du serveur vers la fenêtre.
fn relay(app: AppHandle, mut events: tokio::sync::mpsc::Receiver<ServerEvent>) {
    tauri::async_runtime::spawn(async move {
        while let Some(event) = events.recv().await {
            let name = |id: &str| app.state::<AppState>().device_name(id);
            if let ServerEvent::Theme { id, accent } = event {
                let theme = ThemeChoice { id, accent };
                if let Err(e) = app.state::<AppState>().theme.save(&theme) {
                    eprintln!("enregistrement du thème : {e}");
                }
                let _ = app.emit("theme-changed", theme);
                continue;
            }
            // La liste des appareils (appairé, connecté) change à chaque événement.
            let _ = app.emit("devices-changed", ());
            let _ = match event {
                ServerEvent::Paired { name, .. } => {
                    system::notify_paired(&app, &name);
                    app.emit("pairing-changed", ())
                }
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
                ServerEvent::PadUnavailable { status } => app.emit("pad-unavailable", status),
                ServerEvent::Theme { .. } => unreachable!("traité plus haut"),
            };
        }
    });
}
