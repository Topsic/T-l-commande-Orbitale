//! Thème de la fenêtre, reçu du téléphone et gardé entre deux lancements.

use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

/// Thème choisi sur le téléphone. `accent` absent = couleur du thème.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ThemeChoice {
    pub id: String,
    #[serde(default)]
    pub accent: Option<String>,
}

impl Default for ThemeChoice {
    fn default() -> Self {
        Self {
            id: "orbit".into(),
            accent: None,
        }
    }
}

pub struct ThemeStore {
    path: PathBuf,
}

impl ThemeStore {
    pub fn new(data_dir: &Path) -> Self {
        Self {
            path: data_dir.join("theme.json"),
        }
    }

    /// Thème enregistré, ou celui par défaut si le fichier manque ou est abîmé.
    pub fn load(&self) -> ThemeChoice {
        std::fs::read(&self.path)
            .ok()
            .and_then(|bytes| serde_json::from_slice(&bytes).ok())
            .unwrap_or_default()
    }

    pub fn save(&self, theme: &ThemeChoice) -> std::io::Result<()> {
        let json = serde_json::to_vec_pretty(theme).map_err(std::io::Error::other)?;
        std::fs::write(&self.path, json)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn missing_file_gives_the_default_theme() {
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(ThemeStore::new(dir.path()).load(), ThemeChoice::default());
    }

    #[test]
    fn a_saved_theme_is_loaded_back() {
        let dir = tempfile::tempdir().unwrap();
        let store = ThemeStore::new(dir.path());
        let theme = ThemeChoice {
            id: "aurora".into(),
            accent: Some("#34d399".into()),
        };
        store.save(&theme).unwrap();
        assert_eq!(ThemeStore::new(dir.path()).load(), theme);
    }

    #[test]
    fn a_damaged_file_gives_the_default_theme() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(dir.path().join("theme.json"), "{pas du json").unwrap();
        assert_eq!(ThemeStore::new(dir.path()).load(), ThemeChoice::default());
    }
}
