//! Injection de la souris et du clavier.

pub mod dispatcher;
pub mod mock;

pub use dispatcher::Dispatcher;
pub use mock::{Call, MockBackend};

use crate::protocol::{KeyName, Modifier, MouseBtn};

/// Ce que le système d'exploitation doit savoir faire.
pub trait InputBackend {
    fn move_rel(&mut self, dx: i32, dy: i32) -> anyhow::Result<()>;
    fn button(&mut self, b: MouseBtn, down: bool) -> anyhow::Result<()>;
    fn scroll(&mut self, dx: i32, dy: i32) -> anyhow::Result<()>;
    fn text(&mut self, s: &str) -> anyhow::Result<()>;
    fn key(&mut self, k: &KeyName, down: bool) -> anyhow::Result<()>;
    fn modifier(&mut self, m: Modifier, down: bool) -> anyhow::Result<()>;
}
