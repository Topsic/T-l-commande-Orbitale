//! Touches, modificateurs et boutons de souris.

use std::fmt;
use std::str::FromStr;

use serde::{Deserialize, Serialize};

/// Touche du clavier : un nom de touche spéciale ou un caractère unique.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(try_from = "String", into = "String")]
pub enum KeyName {
    Escape,
    Tab,
    Enter,
    Backspace,
    Delete,
    Up,
    Down,
    Left,
    Right,
    Space,
    VolumeUp,
    VolumeDown,
    VolumeMute,
    PlayPause,
    NextTrack,
    PrevTrack,
    PrintScreen,
    Home,
    End,
    PageUp,
    PageDown,
    /// Touche de fonction F1 à F12 (protocole v3).
    F(u8),
    Char(char),
}

/// Nom de touche inconnu ou vide.
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
#[error("touche inconnue : {0:?}")]
pub struct UnknownKey(pub String);

const NAMED: [(&str, KeyName); 21] = [
    ("escape", KeyName::Escape),
    ("tab", KeyName::Tab),
    ("enter", KeyName::Enter),
    ("backspace", KeyName::Backspace),
    ("delete", KeyName::Delete),
    ("up", KeyName::Up),
    ("down", KeyName::Down),
    ("left", KeyName::Left),
    ("right", KeyName::Right),
    ("space", KeyName::Space),
    ("volumeUp", KeyName::VolumeUp),
    ("volumeDown", KeyName::VolumeDown),
    ("volumeMute", KeyName::VolumeMute),
    ("playPause", KeyName::PlayPause),
    ("nextTrack", KeyName::NextTrack),
    ("prevTrack", KeyName::PrevTrack),
    ("printScreen", KeyName::PrintScreen),
    ("home", KeyName::Home),
    ("end", KeyName::End),
    ("pageUp", KeyName::PageUp),
    ("pageDown", KeyName::PageDown),
];

impl FromStr for KeyName {
    type Err = UnknownKey;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        let mut chars = s.chars();
        if let (Some(c), None) = (chars.next(), chars.next()) {
            return Ok(KeyName::Char(c));
        }
        if let Some(n) = s.strip_prefix('f') {
            // « f1 » à « f12 », sans zéro devant.
            if !n.starts_with('0') {
                if let Ok(n @ 1..=12) = n.parse::<u8>() {
                    return Ok(KeyName::F(n));
                }
            }
        }
        NAMED
            .iter()
            .find(|(name, _)| *name == s)
            .map(|(_, key)| *key)
            .ok_or_else(|| UnknownKey(s.to_owned()))
    }
}

impl fmt::Display for KeyName {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            KeyName::Char(c) => write!(f, "{c}"),
            KeyName::F(n) => write!(f, "f{n}"),
            named => {
                let name = NAMED
                    .iter()
                    .find(|(_, key)| key == named)
                    .map(|(name, _)| *name)
                    .unwrap_or("?");
                f.write_str(name)
            }
        }
    }
}

impl TryFrom<String> for KeyName {
    type Error = UnknownKey;

    fn try_from(value: String) -> Result<Self, Self::Error> {
        value.parse()
    }
}

impl From<KeyName> for String {
    fn from(key: KeyName) -> Self {
        key.to_string()
    }
}

/// Modificateur maintenu pendant une touche.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Modifier {
    Ctrl,
    Alt,
    Shift,
    /// Touche Windows.
    Meta,
}

/// Bouton de souris.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum MouseBtn {
    Left,
    Right,
    Middle,
}

/// Action sur un bouton de souris.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum BtnAction {
    Click,
    Down,
    Up,
}

/// Action sur une touche.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum KeyAction {
    Press,
    Down,
    Up,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn named_key_parses() {
        assert_eq!("enter".parse::<KeyName>(), Ok(KeyName::Enter));
        assert_eq!("escape".parse::<KeyName>(), Ok(KeyName::Escape));
        assert_eq!("space".parse::<KeyName>(), Ok(KeyName::Space));
    }

    #[test]
    fn media_and_navigation_keys_round_trip() {
        for name in [
            "volumeUp",
            "volumeDown",
            "volumeMute",
            "playPause",
            "nextTrack",
            "prevTrack",
            "printScreen",
            "home",
            "end",
            "pageUp",
            "pageDown",
        ] {
            let key: KeyName = name.parse().unwrap_or_else(|_| panic!("{name}"));
            assert!(!matches!(key, KeyName::Char(_)), "{name}");
            assert_eq!(key.to_string(), name);
        }
    }

    #[test]
    fn single_char_parses_as_char() {
        assert_eq!("c".parse::<KeyName>(), Ok(KeyName::Char('c')));
        assert_eq!("f".parse::<KeyName>(), Ok(KeyName::Char('f')));
        assert_eq!("f1".parse::<KeyName>(), Ok(KeyName::F(1)));
        assert_eq!("f12".parse::<KeyName>(), Ok(KeyName::F(12)));
        assert_eq!(KeyName::F(7).to_string(), "f7");
        assert_eq!("é".parse::<KeyName>(), Ok(KeyName::Char('é')));
    }

    #[test]
    fn unknown_or_empty_key_is_rejected() {
        assert!("enterr".parse::<KeyName>().is_err());
        assert!("f0".parse::<KeyName>().is_err());
        assert!("f13".parse::<KeyName>().is_err());
        assert!("f01".parse::<KeyName>().is_err());
        assert!("".parse::<KeyName>().is_err());
        assert!("ab".parse::<KeyName>().is_err());
    }

    #[test]
    fn key_name_serde_roundtrip() {
        assert_eq!(serde_json::to_string(&KeyName::Char('c')).unwrap(), "\"c\"");
        assert_eq!(
            serde_json::to_string(&KeyName::Backspace).unwrap(),
            "\"backspace\""
        );
        let k: KeyName = serde_json::from_str("\"delete\"").unwrap();
        assert_eq!(k, KeyName::Delete);
        assert!(serde_json::from_str::<KeyName>("\"enterr\"").is_err());
    }

    #[test]
    fn modifiers_and_buttons_use_lowercase_json() {
        assert_eq!(serde_json::to_string(&Modifier::Meta).unwrap(), "\"meta\"");
        assert_eq!(
            serde_json::from_str::<MouseBtn>("\"middle\"").unwrap(),
            MouseBtn::Middle
        );
        assert_eq!(
            serde_json::from_str::<BtnAction>("\"down\"").unwrap(),
            BtnAction::Down
        );
        assert_eq!(
            serde_json::from_str::<KeyAction>("\"press\"").unwrap(),
            KeyAction::Press
        );
        assert!(serde_json::from_str::<Modifier>("\"hyper\"").is_err());
    }
}
