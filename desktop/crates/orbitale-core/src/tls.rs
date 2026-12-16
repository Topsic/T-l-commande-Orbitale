//! Identité TLS du PC : certificat auto-signé, empreinte épinglée par le QR.

use std::fs;
use std::path::Path;
use std::sync::Arc;

use anyhow::Context;
use rustls::pki_types::{CertificateDer, PrivateKeyDer, PrivatePkcs8KeyDer};

use crate::pairing::token::sha256_hex;

/// Certificat et clé privée du PC, au format DER.
#[derive(Clone)]
pub struct Identity {
    pub cert_der: Vec<u8>,
    pub key_der: Vec<u8>,
}

/// Charge l'identité depuis `dir`, ou la crée au premier lancement.
pub fn load_or_create_identity(dir: &Path) -> anyhow::Result<Identity> {
    let cert_path = dir.join("cert.der");
    let key_path = dir.join("key.der");
    if cert_path.exists() && key_path.exists() {
        return Ok(Identity {
            cert_der: fs::read(&cert_path).context("lecture de cert.der")?,
            key_der: fs::read(&key_path).context("lecture de key.der")?,
        });
    }
    let generated = rcgen::generate_simple_self_signed(vec!["orbitale.local".to_owned()])
        .context("génération du certificat")?;
    let identity = Identity {
        cert_der: generated.cert.der().to_vec(),
        key_der: generated.key_pair.serialize_der(),
    };
    fs::create_dir_all(dir).context("création du dossier de données")?;
    fs::write(&key_path, &identity.key_der).context("écriture de key.der")?;
    fs::write(&cert_path, &identity.cert_der).context("écriture de cert.der")?;
    Ok(identity)
}

/// Empreinte SHA-256 du certificat, en hex minuscule (64 caractères).
pub fn fingerprint(cert_der: &[u8]) -> String {
    sha256_hex(cert_der)
}

/// Configuration du serveur TLS, limitée à TLS 1.3.
pub fn server_config(id: &Identity) -> anyhow::Result<Arc<rustls::ServerConfig>> {
    // `ring` n'offre pas l'échange de clés post-quantique, mais aws-lc-rs exige
    // CMake et NASM pour compiler sous Windows. Sur un réseau local avec un
    // certificat épinglé, ce compromis est acceptable pour la v1.
    #[allow(deprecated)]
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let config = rustls::ServerConfig::builder_with_provider(provider)
        .with_protocol_versions(&[&rustls::version::TLS13])
        .context("versions TLS")?
        .with_no_client_auth()
        .with_single_cert(
            vec![CertificateDer::from(id.cert_der.clone())],
            PrivateKeyDer::Pkcs8(PrivatePkcs8KeyDer::from(id.key_der.clone())),
        )
        .context("certificat du serveur")?;
    Ok(Arc::new(config))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn creates_then_reloads_same_identity() {
        let dir = tempfile::tempdir().unwrap();
        let a = load_or_create_identity(dir.path()).unwrap();
        let b = load_or_create_identity(dir.path()).unwrap();
        assert_eq!(fingerprint(&a.cert_der), fingerprint(&b.cert_der));
        assert!(dir.path().join("cert.der").exists());
        assert!(dir.path().join("key.der").exists());
    }

    #[test]
    fn fingerprint_is_64_lower_hex() {
        let fp = fingerprint(b"anything");
        assert_eq!(fp.len(), 64);
        assert!(fp
            .chars()
            .all(|c| c.is_ascii_digit() || ('a'..='f').contains(&c)));
    }

    #[test]
    fn fingerprint_known_vector() {
        assert_eq!(
            fingerprint(b"orbitale"),
            "77c7611a66bec0a1a6d7399c296749e2bde1e4b965b235aaae49ff14f862200e"
        );
    }

    #[test]
    fn server_config_builds_from_identity() {
        let dir = tempfile::tempdir().unwrap();
        let id = load_or_create_identity(dir.path()).unwrap();
        assert!(server_config(&id).is_ok());
    }
}
