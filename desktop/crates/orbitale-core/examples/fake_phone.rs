//! Faux téléphone pour les tests manuels.
//!
//! Lancez l'appli (`npm run tauri dev`), copiez l'URI d'appairage affichée
//! dans la console, puis :
//!
//! ```text
//! cargo run --example fake_phone -- "orbitale://pair?..." [--text "Été"]
//! ```
//!
//! Le curseur dessine un carré de 200 px. Avec `--text`, le texte est tapé
//! dans la fenêtre active : placez d'abord le focus dans le Bloc-notes.

use std::net::SocketAddr;
use std::time::Duration;

use anyhow::{bail, Context};
use futures_util::{SinkExt, StreamExt};
use orbitale_core::client::connect_pinned;
use orbitale_core::pairing::PairingUri;
use serde_json::{json, Value};
use tokio_tungstenite::tungstenite::Message;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let Some(uri) = args.first() else {
        bail!("usage : fake_phone <uri> [--text <texte>]");
    };
    let text = args
        .iter()
        .position(|a| a == "--text")
        .and_then(|i| args.get(i + 1));
    let uri = PairingUri::parse(uri)?;
    let host = uri.hosts.first().context("aucune adresse dans l'URI")?;
    let addr = SocketAddr::new((*host).into(), uri.port);

    let mut ws = connect_pinned(addr, &uri.fingerprint).await?;
    let pair = json!({
        "t": "pair",
        "token": uri.token,
        "device": {"id": "fake-phone", "name": "Faux téléphone"},
        "proto": 1,
    });
    ws.send(Message::Text(pair.to_string().into())).await?;
    let reply = match ws.next().await {
        Some(Ok(Message::Text(t))) => serde_json::from_str::<Value>(t.as_str())?,
        other => bail!("réponse inattendue : {other:?}"),
    };
    println!("réponse du PC : {reply}");
    if reply["t"] != "paired" {
        bail!("appairage refusé");
    }

    for (dx, dy) in [(4.0, 0.0), (0.0, 4.0), (-4.0, 0.0), (0.0, -4.0)] {
        for _ in 0..50 {
            let m = json!({"t": "m", "dx": dx, "dy": dy});
            ws.send(Message::Text(m.to_string().into())).await?;
            tokio::time::sleep(Duration::from_millis(8)).await;
        }
    }
    if let Some(text) = text {
        let t = json!({"t": "txt", "v": text});
        ws.send(Message::Text(t.to_string().into())).await?;
    }
    tokio::time::sleep(Duration::from_millis(200)).await;
    ws.close(None).await?;
    println!("terminé");
    Ok(())
}
