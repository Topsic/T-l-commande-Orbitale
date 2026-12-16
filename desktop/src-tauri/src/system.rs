//! Intégration à Windows : barre des tâches, notifications, pare-feu.

use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Manager};
use tauri_plugin_notification::NotificationExt;

/// Nom de la règle de pare-feu créée par l'installeur (hook NSIS).
pub const FIREWALL_RULE_NAME: &str = "Télécommande Orbitale";

/// Argument passé au lancement automatique : démarrer sans fenêtre.
pub const HIDDEN_ARG: &str = "--hidden";

pub fn paired_notice(device_name: &str) -> String {
    format!("{device_name} est maintenant appairé")
}

/// Notification système après un appairage réussi.
pub fn notify_paired(app: &AppHandle, device_name: &str) {
    let _ = app
        .notification()
        .builder()
        .title("Télécommande Orbitale")
        .body(paired_notice(device_name))
        .show();
}

/// Ramène la fenêtre principale au premier plan.
pub fn show_main_window(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.show();
        let _ = window.unminimize();
        let _ = window.set_focus();
    }
}

/// Icône dans la zone de notification, avec le menu Afficher / Quitter.
pub fn install_tray(app: &AppHandle) -> tauri::Result<()> {
    let show = MenuItem::with_id(app, "show", "Afficher", true, None::<&str>)?;
    let quit = MenuItem::with_id(app, "quit", "Quitter", true, None::<&str>)?;
    let menu = Menu::with_items(app, &[&show, &quit])?;
    let mut tray = TrayIconBuilder::with_id("main")
        .tooltip("Télécommande Orbitale")
        .menu(&menu)
        .show_menu_on_left_click(false)
        .on_menu_event(|app, event| match event.id().as_ref() {
            "show" => show_main_window(app),
            "quit" => app.exit(0),
            _ => {}
        })
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::Click {
                button: MouseButton::Left,
                button_state: MouseButtonState::Up,
                ..
            } = event
            {
                show_main_window(tray.app_handle());
            }
        });
    if let Some(icon) = app.default_window_icon() {
        tray = tray.icon(icon.clone());
    }
    tray.build(app)?;
    Ok(())
}

/// Vrai si la règle de pare-feu de l'installeur existe. Sans elle, Windows
/// bloque les connexions entrantes du téléphone.
#[cfg(windows)]
pub fn firewall_rule_present() -> bool {
    use std::os::windows::process::CommandExt;
    const CREATE_NO_WINDOW: u32 = 0x0800_0000;
    std::process::Command::new("netsh")
        .args(["advfirewall", "firewall", "show", "rule"])
        .arg(format!("name={FIREWALL_RULE_NAME}"))
        .creation_flags(CREATE_NO_WINDOW)
        .output()
        .is_ok_and(|out| out.status.success())
}

#[cfg(not(windows))]
pub fn firewall_rule_present() -> bool {
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn paired_notice_names_the_device() {
        assert_eq!(paired_notice("Pixel 9"), "Pixel 9 est maintenant appairé");
    }

    #[test]
    fn firewall_rule_name_matches_the_installer() {
        assert_eq!(FIREWALL_RULE_NAME, "Télécommande Orbitale");
    }
}
