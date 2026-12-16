//! Faux backend qui enregistre les appels, pour les tests.

use super::InputBackend;
use crate::protocol::{KeyName, Modifier, MouseBtn};

/// Un appel reçu par le backend.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Call {
    Move(i32, i32),
    Button(MouseBtn, bool),
    Scroll(i32, i32),
    Text(String),
    Key(KeyName, bool),
    Mod(Modifier, bool),
}

#[derive(Debug, Default)]
pub struct MockBackend {
    pub calls: Vec<Call>,
    /// Fait échouer chaque appel à `key` (après l'avoir enregistré).
    pub fail_keys: bool,
}

impl InputBackend for MockBackend {
    fn move_rel(&mut self, dx: i32, dy: i32) -> anyhow::Result<()> {
        self.calls.push(Call::Move(dx, dy));
        Ok(())
    }
    fn button(&mut self, b: MouseBtn, down: bool) -> anyhow::Result<()> {
        self.calls.push(Call::Button(b, down));
        Ok(())
    }
    fn scroll(&mut self, dx: i32, dy: i32) -> anyhow::Result<()> {
        self.calls.push(Call::Scroll(dx, dy));
        Ok(())
    }
    fn text(&mut self, s: &str) -> anyhow::Result<()> {
        self.calls.push(Call::Text(s.to_owned()));
        Ok(())
    }
    fn key(&mut self, k: &KeyName, down: bool) -> anyhow::Result<()> {
        self.calls.push(Call::Key(*k, down));
        if self.fail_keys {
            anyhow::bail!("injection refusée");
        }
        Ok(())
    }
    fn modifier(&mut self, m: Modifier, down: bool) -> anyhow::Result<()> {
        self.calls.push(Call::Mod(m, down));
        Ok(())
    }
}
