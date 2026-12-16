//! Messages du protocole v3 (voir `docs/protocol.md`, §4).

use serde::{Deserialize, Serialize};

use super::keys::{BtnAction, KeyAction, KeyName, Modifier, MouseBtn};

/// Version du protocole parlée par cette appli.
pub const PROTO_VERSION: u32 = 3;

/// Plus ancienne version encore acceptée (téléphones pas encore à jour).
pub const MIN_PROTO_VERSION: u32 = 1;

/// Longueur maximale d'un identifiant de thème.
pub const MAX_THEME_ID: usize = 32;

/// Amplitude maximale d'un déplacement ou d'un défilement, par message.
pub const MAX_DELTA: f32 = 1000.0;

/// Boutons de manette connus : les bits XInput, sauf 0x0800 (inutilisé).
pub const PAD_BUTTONS_MASK: u16 = 0xF7FF;

/// Longueur maximale d'un message `txt`, en caractères.
pub const MAX_TEXT_CHARS: usize = 1024;

/// Appareil qui demande l'appairage.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DeviceInfo {
    pub id: String,
    pub name: String,
}

/// Identité du PC envoyée au téléphone.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PcInfo {
    pub id: String,
    pub name: String,
}

/// Message envoyé par le téléphone.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "t", rename_all = "lowercase", rename_all_fields = "camelCase")]
pub enum ClientMsg {
    Pair {
        token: String,
        device: DeviceInfo,
        proto: u32,
    },
    Hello {
        device_id: String,
        device_key: String,
        proto: u32,
    },
    #[serde(rename = "m")]
    Move {
        dx: f32,
        dy: f32,
    },
    #[serde(rename = "b")]
    Button {
        btn: MouseBtn,
        a: BtnAction,
    },
    #[serde(rename = "s")]
    Scroll {
        dx: f32,
        dy: f32,
    },
    Txt {
        v: String,
    },
    #[serde(rename = "k")]
    Key {
        key: KeyName,
        #[serde(default)]
        mods: Vec<Modifier>,
        a: KeyAction,
    },
    /// Thème choisi sur le téléphone, pour la fenêtre du PC (v2).
    Theme {
        id: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        accent: Option<String>,
    },
    /// État de la manette (v2). `b` : boutons, bits XInput. Axes dans
    /// [-1, 1], vers le haut et la droite positifs ; gâchettes dans [0, 1].
    Pad {
        b: u16,
        lx: f32,
        ly: f32,
        rx: f32,
        ry: f32,
        lt: f32,
        rt: f32,
    },
    /// Le téléphone quitte l'écran manette (v2).
    #[serde(rename = "padEnd")]
    PadEnd,
    Ping,
    Pong,
}

/// Message envoyé par le PC.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "t", rename_all = "lowercase", rename_all_fields = "camelCase")]
pub enum ServerMsg {
    Paired {
        device_key: String,
        pc: PcInfo,
    },
    Welcome,
    Error {
        code: ErrorCode,
    },
    /// La manette ne peut pas être branchée (v2).
    #[serde(rename = "padStatus")]
    PadStatus {
        state: PadStatus,
    },
    /// Vibration demandée par un jeu, de 0 à 1 par moteur (v3).
    Rumble {
        l: f32,
        r: f32,
    },
    Ping,
    Pong,
}

/// Pourquoi la manette virtuelle n'est pas disponible.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PadStatus {
    /// Le pilote ViGEmBus n'est pas installé sur le PC.
    NoDriver,
    /// Le pilote est là, mais la manette n'a pas pu être branchée.
    Failed,
}

/// Raison d'un refus (`docs/protocol.md`, §6).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ErrorCode {
    BadToken,
    Expired,
    Revoked,
    ProtoMismatch,
    Busy,
    RateLimited,
    InvalidMessage,
}

/// Message reçu illisible ou hors limites.
#[derive(Debug, thiserror::Error)]
pub enum ProtocolError {
    #[error("JSON invalide ou message inconnu : {0}")]
    Json(#[from] serde_json::Error),
    #[error("valeur hors limites : {0}")]
    OutOfRange(&'static str),
}

/// Lit et valide un message du téléphone.
pub fn parse_client(text: &str) -> Result<ClientMsg, ProtocolError> {
    let msg: ClientMsg = serde_json::from_str(text)?;
    msg.validate()?;
    Ok(msg)
}

impl ClientMsg {
    /// Vérifie les limites que serde ne peut pas exprimer.
    pub fn validate(&self) -> Result<(), ProtocolError> {
        match self {
            ClientMsg::Move { dx, dy } | ClientMsg::Scroll { dx, dy } => {
                if !delta_ok(*dx) || !delta_ok(*dy) {
                    return Err(ProtocolError::OutOfRange("dx/dy"));
                }
            }
            ClientMsg::Txt { v } => {
                let n = v.chars().count();
                if n == 0 || n > MAX_TEXT_CHARS {
                    return Err(ProtocolError::OutOfRange("txt.v"));
                }
            }
            ClientMsg::Theme { id, accent } => {
                let id_ok = !id.is_empty()
                    && id.len() <= MAX_THEME_ID
                    && id.chars().all(|c| c.is_ascii_lowercase());
                if !id_ok {
                    return Err(ProtocolError::OutOfRange("theme.id"));
                }
                if accent.as_deref().is_some_and(|a| !is_hex_color(a)) {
                    return Err(ProtocolError::OutOfRange("theme.accent"));
                }
            }
            ClientMsg::Pad {
                b,
                lx,
                ly,
                rx,
                ry,
                lt,
                rt,
            } => {
                if b & !PAD_BUTTONS_MASK != 0 {
                    return Err(ProtocolError::OutOfRange("pad.b"));
                }
                if ![lx, ly, rx, ry].iter().all(|v| in_range(**v, -1.0, 1.0)) {
                    return Err(ProtocolError::OutOfRange("pad axes"));
                }
                if !in_range(*lt, 0.0, 1.0) || !in_range(*rt, 0.0, 1.0) {
                    return Err(ProtocolError::OutOfRange("pad triggers"));
                }
            }
            _ => {}
        }
        Ok(())
    }
}

/// `#rrggbb`, chiffres hexadécimaux.
fn is_hex_color(s: &str) -> bool {
    s.len() == 7 && s.starts_with('#') && s[1..].chars().all(|c| c.is_ascii_hexdigit())
}

fn in_range(v: f32, min: f32, max: f32) -> bool {
    v.is_finite() && (min..=max).contains(&v)
}

fn delta_ok(v: f32) -> bool {
    v.is_finite() && v.abs() <= MAX_DELTA
}
