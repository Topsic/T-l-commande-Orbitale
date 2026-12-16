//! Logique de l'appli PC Télécommande Orbitale, indépendante de Tauri.

pub mod client;
pub mod input;
pub mod net;
pub mod pairing;
pub mod protocol;
pub mod server;
pub mod tls;

/// Version de la bibliothèque (celle du workspace).
pub fn version() -> &'static str {
    env!("CARGO_PKG_VERSION")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn version_matches_crate_version() {
        assert_eq!(version(), env!("CARGO_PKG_VERSION"));
    }
}
