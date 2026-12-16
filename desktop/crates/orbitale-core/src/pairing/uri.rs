//! URI d'appairage `orbitale://pair?...` et son QR code.

use std::net::Ipv4Addr;

use url::form_urlencoded::byte_serialize;
use url::Url;

/// Version du format de l'URI d'appairage, distincte de celle des messages :
/// le contenu du QR code n'a pas changé en v2.
pub const URI_VERSION: u32 = 1;

/// Contenu du QR code (`docs/protocol.md`, §2).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PairingUri {
    pub hosts: Vec<Ipv4Addr>,
    pub port: u16,
    pub token: String,
    pub fingerprint: String,
    pub pc_name: String,
}

/// URI d'appairage invalide.
#[derive(Debug, thiserror::Error)]
#[error("URI d'appairage invalide : {0}")]
pub struct InvalidUri(pub &'static str);

impl PairingUri {
    pub fn to_uri(&self) -> String {
        let hosts: Vec<String> = self.hosts.iter().map(Ipv4Addr::to_string).collect();
        let name: String = byte_serialize(self.pc_name.as_bytes())
            .collect::<String>()
            .replace('+', "%20");
        format!(
            "orbitale://pair?v={URI_VERSION}&h={}&p={}&t={}&f={}&n={name}",
            hosts.join(","),
            self.port,
            self.token,
            self.fingerprint,
        )
    }

    pub fn parse(s: &str) -> Result<Self, InvalidUri> {
        let url = Url::parse(s).map_err(|_| InvalidUri("syntaxe"))?;
        if url.scheme() != "orbitale" || url.host_str() != Some("pair") {
            return Err(InvalidUri("schéma ou hôte"));
        }
        let param = |key: &str| {
            url.query_pairs()
                .find(|(k, _)| k == key)
                .map(|(_, v)| v.into_owned())
                .ok_or(InvalidUri("paramètre manquant"))
        };
        if param("v")? != URI_VERSION.to_string() {
            return Err(InvalidUri("version"));
        }
        let hosts = param("h")?
            .split(',')
            .map(|h| h.parse::<Ipv4Addr>().map_err(|_| InvalidUri("adresse")))
            .collect::<Result<Vec<_>, _>>()?;
        if hosts.is_empty() || !hosts.iter().all(Ipv4Addr::is_private) {
            return Err(InvalidUri("adresse non privée"));
        }
        let port: u16 = param("p")?.parse().map_err(|_| InvalidUri("port"))?;
        if port == 0 {
            return Err(InvalidUri("port"));
        }
        let token = param("t")?;
        let b64url = |c: char| c.is_ascii_alphanumeric() || c == '-' || c == '_';
        if token.len() != 22 || !token.chars().all(b64url) {
            return Err(InvalidUri("jeton"));
        }
        let fingerprint = param("f")?;
        let lower_hex = |c: char| c.is_ascii_digit() || ('a'..='f').contains(&c);
        if fingerprint.len() != 64 || !fingerprint.chars().all(lower_hex) {
            return Err(InvalidUri("empreinte"));
        }
        Ok(Self {
            hosts,
            port,
            token,
            fingerprint,
            pc_name: param("n")?,
        })
    }
}

/// QR code de l'URI, en SVG.
pub fn qr_svg(uri: &str) -> Result<String, qrcode::types::QrError> {
    let code = qrcode::QrCode::new(uri.as_bytes())?;
    Ok(code
        .render::<qrcode::render::svg::Color>()
        .min_dimensions(280, 280)
        .dark_color(qrcode::render::svg::Color("#070a1a"))
        .light_color(qrcode::render::svg::Color("#ffffff"))
        .build())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::Value;

    fn fixtures() -> Value {
        serde_json::from_str(include_str!(
            "../../../../../protocol/fixtures/pairing_uris.json"
        ))
        .unwrap()
    }

    #[test]
    fn valid_fixture_uris_parse() {
        for case in fixtures()["valid"].as_array().unwrap() {
            let uri = PairingUri::parse(case["uri"].as_str().unwrap()).unwrap();
            let e = &case["expected"];
            let hosts: Vec<String> = uri.hosts.iter().map(|h| h.to_string()).collect();
            assert_eq!(serde_json::json!(hosts), e["hosts"]);
            assert_eq!(uri.port as u64, e["port"].as_u64().unwrap());
            assert_eq!(uri.token, e["token"].as_str().unwrap());
            assert_eq!(uri.fingerprint, e["fingerprint"].as_str().unwrap());
            assert_eq!(uri.pc_name, e["pcName"].as_str().unwrap());
        }
    }

    #[test]
    fn invalid_fixture_uris_are_rejected() {
        for case in fixtures()["invalid"].as_array().unwrap() {
            assert!(
                PairingUri::parse(case["uri"].as_str().unwrap()).is_err(),
                "should reject: {}",
                case["reason"]
            );
        }
    }

    fn sample() -> PairingUri {
        PairingUri {
            hosts: vec!["192.168.1.20".parse().unwrap(), "10.0.0.5".parse().unwrap()],
            port: 47_800,
            token: "q3Z8xK2mN5pR7tV9wY1aBc".into(),
            fingerprint: "0123456789abcdef".repeat(4),
            pc_name: "PC de Jérôme".into(),
        }
    }

    #[test]
    fn uri_roundtrip() {
        let uri = sample();
        assert_eq!(PairingUri::parse(&uri.to_uri()).unwrap(), uri);
    }

    #[test]
    fn pc_name_with_accents_is_percent_encoded() {
        let text = sample().to_uri();
        assert!(text.starts_with("orbitale://pair?v=1&"));
        assert!(text.contains("J%C3%A9r%C3%B4me"), "{text}");
    }

    #[test]
    fn qr_svg_contains_svg_tag() {
        let svg = qr_svg(&sample().to_uri()).unwrap();
        assert!(svg.contains("<svg"));
    }
}
