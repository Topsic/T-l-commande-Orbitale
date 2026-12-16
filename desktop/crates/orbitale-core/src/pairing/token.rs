//! Jetons d'appairage et authentification des appareils.

use std::io;

use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;
use sha2::{Digest, Sha256};
use subtle::ConstantTimeEq;

use super::devices::{DeviceRecord, DeviceStore};
use crate::protocol::{DeviceInfo, ErrorCode};

/// Durée de validité d'un jeton d'appairage, en secondes.
pub const TOKEN_TTL_SECS: u64 = 300;

/// Jeton affiché dans le QR code.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PairingToken {
    pub value: String,
    pub expires_at: u64,
}

/// Gère le jeton courant et les appareils appairés.
pub struct PairingManager {
    store: DeviceStore,
    devices: Vec<DeviceRecord>,
    token: Option<PairingToken>,
}

impl PairingManager {
    pub fn new(store: DeviceStore) -> io::Result<Self> {
        let devices = store.load()?;
        Ok(Self {
            store,
            devices,
            token: None,
        })
    }

    /// Jeton en cours, ou un nouveau si aucun n'est valide à `now`.
    pub fn current_token(&mut self, now: u64) -> PairingToken {
        match &self.token {
            Some(t) if now < t.expires_at => t.clone(),
            _ => self.refresh_token(now),
        }
    }

    /// Remplace le jeton, même s'il était encore valide.
    pub fn refresh_token(&mut self, now: u64) -> PairingToken {
        let token = PairingToken {
            value: random_b64(16),
            expires_at: now + TOKEN_TTL_SECS,
        };
        self.token = Some(token.clone());
        token
    }

    /// Échange le jeton contre une clé d'appareil durable. Le jeton est consommé.
    pub fn redeem(
        &mut self,
        token: &str,
        device: &DeviceInfo,
        now: u64,
    ) -> Result<String, ErrorCode> {
        let current = self.token.as_ref().ok_or(ErrorCode::BadToken)?;
        if !bool::from(current.value.as_bytes().ct_eq(token.as_bytes())) {
            return Err(ErrorCode::BadToken);
        }
        if now >= current.expires_at {
            self.token = None;
            return Err(ErrorCode::Expired);
        }
        self.token = None;

        let key = random_b64(32);
        self.devices.retain(|d| d.id != device.id);
        self.devices.push(DeviceRecord {
            id: device.id.clone(),
            name: device.name.clone(),
            key_hash: hash_key(&key),
            paired_at: now,
            last_seen: Some(now),
            revoked: false,
        });
        self.persist();
        Ok(key)
    }

    /// Vérifie la clé d'un appareil qui se reconnecte.
    pub fn authenticate(&self, device_id: &str, device_key: &str) -> Result<(), ErrorCode> {
        let record = self
            .devices
            .iter()
            .find(|d| d.id == device_id)
            .ok_or(ErrorCode::BadToken)?;
        let hash = hash_key(device_key);
        if !bool::from(record.key_hash.as_bytes().ct_eq(hash.as_bytes())) {
            return Err(ErrorCode::BadToken);
        }
        if record.revoked {
            return Err(ErrorCode::Revoked);
        }
        Ok(())
    }

    /// Révoque un appareil. `false` s'il n'y avait rien à révoquer.
    pub fn revoke(&mut self, device_id: &str) -> bool {
        let Some(record) = self
            .devices
            .iter_mut()
            .find(|d| d.id == device_id && !d.revoked)
        else {
            return false;
        };
        record.revoked = true;
        self.persist();
        true
    }

    /// Appareils actifs (non révoqués).
    pub fn devices(&self) -> Vec<DeviceRecord> {
        self.devices
            .iter()
            .filter(|d| !d.revoked)
            .cloned()
            .collect()
    }

    fn persist(&self) {
        if let Err(e) = self.store.save(&self.devices) {
            eprintln!("impossible d'enregistrer les appareils : {e}");
        }
    }
}

fn random_b64(len: usize) -> String {
    let mut buf = vec![0u8; len];
    getrandom::fill(&mut buf).expect("générateur aléatoire du système indisponible");
    URL_SAFE_NO_PAD.encode(buf)
}

/// SHA-256 en hex minuscule.
pub(crate) fn sha256_hex(data: &[u8]) -> String {
    Sha256::digest(data)
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

fn hash_key(key: &str) -> String {
    sha256_hex(key.as_bytes())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::protocol::{DeviceInfo, ErrorCode};

    fn manager() -> (tempfile::TempDir, PairingManager) {
        let dir = tempfile::tempdir().unwrap();
        let store = DeviceStore::open(dir.path().join("appareils.json"));
        (dir, PairingManager::new(store).unwrap())
    }

    fn phone(id: &str) -> DeviceInfo {
        DeviceInfo {
            id: id.into(),
            name: "Pixel 9".into(),
        }
    }

    #[test]
    fn token_is_22_chars_base64url() {
        let (_d, mut m) = manager();
        let t = m.current_token(1_000);
        assert_eq!(t.value.len(), 22);
        assert!(t
            .value
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_'));
        assert_eq!(t.expires_at, 1_000 + TOKEN_TTL_SECS);
    }

    #[test]
    fn current_token_is_stable_until_expiry() {
        let (_d, mut m) = manager();
        let a = m.current_token(1_000);
        assert_eq!(m.current_token(1_299), a);
        assert_ne!(m.current_token(1_300), a);
    }

    #[test]
    fn refresh_token_always_changes() {
        let (_d, mut m) = manager();
        let a = m.current_token(1_000);
        assert_ne!(m.refresh_token(1_001).value, a.value);
    }

    #[test]
    fn redeem_once_then_bad_token() {
        let (_d, mut m) = manager();
        let t = m.current_token(1_000).value;
        let key = m.redeem(&t, &phone("a"), 1_010).unwrap();
        assert_eq!(key.len(), 43);
        assert_eq!(m.redeem(&t, &phone("b"), 1_011), Err(ErrorCode::BadToken));
    }

    #[test]
    fn redeem_after_300s_is_expired() {
        let (_d, mut m) = manager();
        let t = m.current_token(1_000).value;
        assert_eq!(m.redeem(&t, &phone("a"), 1_300), Err(ErrorCode::Expired));
    }

    #[test]
    fn redeem_wrong_token_is_bad_token() {
        let (_d, mut m) = manager();
        m.current_token(1_000);
        assert_eq!(
            m.redeem("AAAAAAAAAAAAAAAAAAAAAA", &phone("a"), 1_001),
            Err(ErrorCode::BadToken)
        );
    }

    #[test]
    fn authenticate_with_returned_key_ok() {
        let (_d, mut m) = manager();
        let t = m.current_token(1_000).value;
        let key = m.redeem(&t, &phone("a"), 1_001).unwrap();
        assert_eq!(m.authenticate("a", &key), Ok(()));
    }

    #[test]
    fn authenticate_wrong_key_bad_token() {
        let (_d, mut m) = manager();
        let t = m.current_token(1_000).value;
        m.redeem(&t, &phone("a"), 1_001).unwrap();
        assert_eq!(m.authenticate("a", "nope"), Err(ErrorCode::BadToken));
        assert_eq!(m.authenticate("unknown", "nope"), Err(ErrorCode::BadToken));
    }

    #[test]
    fn revoked_device_gets_revoked() {
        let (_d, mut m) = manager();
        let t = m.current_token(1_000).value;
        let key = m.redeem(&t, &phone("a"), 1_001).unwrap();
        assert!(m.revoke("a"));
        assert_eq!(m.authenticate("a", &key), Err(ErrorCode::Revoked));
        assert!(
            m.devices().is_empty(),
            "revoked devices are hidden from the list"
        );
        assert!(!m.revoke("a"), "revoking twice reports nothing to revoke");
    }

    #[test]
    fn re_pairing_same_device_id_replaces_record() {
        let (_d, mut m) = manager();
        let t1 = m.current_token(1_000).value;
        let old_key = m.redeem(&t1, &phone("a"), 1_001).unwrap();
        m.revoke("a");
        let t2 = m.current_token(1_002).value;
        let new_key = m.redeem(&t2, &phone("a"), 1_003).unwrap();
        assert_eq!(m.devices().len(), 1);
        assert_eq!(m.authenticate("a", &new_key), Ok(()));
        assert_eq!(m.authenticate("a", &old_key), Err(ErrorCode::BadToken));
    }

    #[test]
    fn devices_survive_restart() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("appareils.json");
        let key = {
            let mut m = PairingManager::new(DeviceStore::open(&path)).unwrap();
            let t = m.current_token(1_000).value;
            m.redeem(&t, &phone("a"), 1_001).unwrap()
        };
        let m = PairingManager::new(DeviceStore::open(&path)).unwrap();
        assert_eq!(m.authenticate("a", &key), Ok(()));
    }

    #[test]
    fn store_never_contains_plain_key() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("appareils.json");
        let mut m = PairingManager::new(DeviceStore::open(&path)).unwrap();
        let t = m.current_token(1_000).value;
        let key = m.redeem(&t, &phone("a"), 1_001).unwrap();
        let raw = std::fs::read_to_string(&path).unwrap();
        assert!(!raw.contains(&key));
        assert!(raw.contains("Pixel 9"));
    }
}
