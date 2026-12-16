//! Vérifie le protocole contre les fixtures partagées avec l'app mobile.

use orbitale_core::protocol::{parse_client, ServerMsg};
use serde_json::Value;

#[derive(serde::Deserialize)]
struct Fixture {
    name: String,
    json: Value,
}

fn load(raw: &str) -> Vec<Fixture> {
    serde_json::from_str(raw).expect("fixture file must be valid JSON")
}

#[test]
fn valid_client_messages_parse() {
    let fixtures = load(include_str!(
        "../../../../protocol/fixtures/client_messages_valid.json"
    ));
    assert!(!fixtures.is_empty());
    for f in fixtures {
        let text = f.json.to_string();
        assert!(
            parse_client(&text).is_ok(),
            "{} should parse: {text}",
            f.name
        );
    }
}

#[test]
fn invalid_client_messages_rejected() {
    let fixtures = load(include_str!(
        "../../../../protocol/fixtures/client_messages_invalid.json"
    ));
    assert!(!fixtures.is_empty());
    for f in fixtures {
        let text = f.json.to_string();
        assert!(
            parse_client(&text).is_err(),
            "{} should be rejected: {text}",
            f.name
        );
    }
}

#[test]
fn server_messages_roundtrip() {
    let fixtures = load(include_str!(
        "../../../../protocol/fixtures/server_messages.json"
    ));
    assert!(!fixtures.is_empty());
    for f in fixtures {
        let msg: ServerMsg = serde_json::from_value(f.json.clone())
            .unwrap_or_else(|e| panic!("{} should deserialize: {e}", f.name));
        assert_eq!(serde_json::to_value(&msg).unwrap(), f.json, "{}", f.name);
    }
}

#[test]
fn rejects_out_of_range() {
    assert!(parse_client(r#"{"t":"m","dx":1e9,"dy":0}"#).is_err());
    assert!(parse_client(r#"{"t":"m","dx":NaN,"dy":0}"#).is_err());
    assert!(parse_client(r#"{"t":"s","dx":0,"dy":-1000.5}"#).is_err());
    assert!(parse_client(r#"{"t":"m","dx":-1000,"dy":1000}"#).is_ok());
}
