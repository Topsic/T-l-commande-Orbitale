// Masque la console Windows en release.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    eprintln!("Télécommande Orbitale {}", orbitale_core::version());
    tauri::Builder::default()
        .run(tauri::generate_context!())
        .expect("erreur au lancement de Télécommande Orbitale");
}
