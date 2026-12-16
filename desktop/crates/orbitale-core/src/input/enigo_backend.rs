//! Backend réel : enigo (Windows d'abord).
//!
//! Pas de test automatique : il déplace la vraie souris. Vérification
//! manuelle avec l'exemple `fake_phone`.

use anyhow::Context;
use enigo::{Axis, Button, Coordinate, Direction, Enigo, Key, Keyboard, Mouse, Settings};

use super::InputBackend;
use crate::protocol::{KeyName, Modifier, MouseBtn};

pub struct EnigoBackend {
    enigo: Enigo,
}

impl EnigoBackend {
    pub fn new() -> anyhow::Result<Self> {
        let enigo = Enigo::new(&Settings::default()).context("initialisation d'enigo")?;
        Ok(Self { enigo })
    }
}

fn direction(down: bool) -> Direction {
    if down {
        Direction::Press
    } else {
        Direction::Release
    }
}

fn key_of(k: &KeyName) -> Key {
    match k {
        KeyName::Escape => Key::Escape,
        KeyName::Tab => Key::Tab,
        KeyName::Enter => Key::Return,
        KeyName::Backspace => Key::Backspace,
        KeyName::Delete => Key::Delete,
        KeyName::Up => Key::UpArrow,
        KeyName::Down => Key::DownArrow,
        KeyName::Left => Key::LeftArrow,
        KeyName::Right => Key::RightArrow,
        KeyName::Space => Key::Space,
        KeyName::VolumeUp => Key::VolumeUp,
        KeyName::VolumeDown => Key::VolumeDown,
        KeyName::VolumeMute => Key::VolumeMute,
        KeyName::PlayPause => Key::MediaPlayPause,
        KeyName::NextTrack => Key::MediaNextTrack,
        KeyName::PrevTrack => Key::MediaPrevTrack,
        KeyName::PrintScreen => Key::PrintScr,
        KeyName::Home => Key::Home,
        KeyName::End => Key::End,
        KeyName::PageUp => Key::PageUp,
        KeyName::PageDown => Key::PageDown,
        KeyName::F(n) => [
            Key::F1,
            Key::F2,
            Key::F3,
            Key::F4,
            Key::F5,
            Key::F6,
            Key::F7,
            Key::F8,
            Key::F9,
            Key::F10,
            Key::F11,
            Key::F12,
        ][usize::from(n.clamp(&1, &12) - 1)],
        KeyName::Char(c) => Key::Unicode(*c),
    }
}

fn modifier_of(m: Modifier) -> Key {
    match m {
        Modifier::Ctrl => Key::Control,
        Modifier::Alt => Key::Alt,
        Modifier::Shift => Key::Shift,
        Modifier::Meta => Key::Meta,
    }
}

impl InputBackend for EnigoBackend {
    fn move_rel(&mut self, dx: i32, dy: i32) -> anyhow::Result<()> {
        Ok(self.enigo.move_mouse(dx, dy, Coordinate::Rel)?)
    }

    fn button(&mut self, b: MouseBtn, down: bool) -> anyhow::Result<()> {
        let button = match b {
            MouseBtn::Left => Button::Left,
            MouseBtn::Right => Button::Right,
            MouseBtn::Middle => Button::Middle,
        };
        Ok(self.enigo.button(button, direction(down))?)
    }

    fn scroll(&mut self, dx: i32, dy: i32) -> anyhow::Result<()> {
        if dy != 0 {
            self.enigo.scroll(dy, Axis::Vertical)?;
        }
        if dx != 0 {
            self.enigo.scroll(dx, Axis::Horizontal)?;
        }
        Ok(())
    }

    fn text(&mut self, s: &str) -> anyhow::Result<()> {
        Ok(self.enigo.text(s)?)
    }

    fn key(&mut self, k: &KeyName, down: bool) -> anyhow::Result<()> {
        Ok(self.enigo.key(key_of(k), direction(down))?)
    }

    fn modifier(&mut self, m: Modifier, down: bool) -> anyhow::Result<()> {
        Ok(self.enigo.key(modifier_of(m), direction(down))?)
    }
}
