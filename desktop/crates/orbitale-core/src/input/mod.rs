//! Injection de la souris, du clavier et de la manette.

pub mod dispatcher;
pub mod enigo_backend;
pub mod gamepad;
pub mod mock;
pub mod pacer;
pub mod worker;

pub use dispatcher::Dispatcher;
pub use enigo_backend::EnigoBackend;
pub use mock::{Call, MockBackend};
pub use worker::spawn_input_worker;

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
