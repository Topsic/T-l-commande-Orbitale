//! Traduit les commandes du téléphone en appels au backend.

use super::InputBackend;
use crate::protocol::{BtnAction, KeyAction, KeyName, Modifier, MouseBtn};
use crate::server::InputCommand;

/// Cumule les fractions de pixel ; rend la partie entière à émettre.
#[derive(Debug, Default)]
struct Accumulator {
    x: f64,
    y: f64,
}

impl Accumulator {
    fn add(&mut self, dx: f32, dy: f32) -> (i32, i32) {
        self.x += f64::from(dx);
        self.y += f64::from(dy);
        // Une marge absorbe les erreurs d'arrondi (0.4 + 0.4 + 0.4 ≈ 1.2).
        let take = |v: &mut f64| {
            let whole = (*v + v.signum() * 1e-6).trunc();
            *v -= whole;
            whole as i32
        };
        (take(&mut self.x), take(&mut self.y))
    }
}

/// Applique les commandes et retient ce qui est tenu enfoncé.
pub struct Dispatcher<B: InputBackend> {
    backend: B,
    moves: Accumulator,
    scrolls: Accumulator,
    held_buttons: Vec<MouseBtn>,
    held_keys: Vec<KeyName>,
    held_mods: Vec<Modifier>,
}

impl<B: InputBackend> Dispatcher<B> {
    pub fn new(backend: B) -> Self {
        Self {
            backend,
            moves: Accumulator::default(),
            scrolls: Accumulator::default(),
            held_buttons: Vec::new(),
            held_keys: Vec::new(),
            held_mods: Vec::new(),
        }
    }

    pub fn backend(&self) -> &B {
        &self.backend
    }

    pub fn apply(&mut self, cmd: InputCommand) -> anyhow::Result<()> {
        match cmd {
            InputCommand::Move { dx, dy } => {
                let (x, y) = self.moves.add(dx, dy);
                if (x, y) != (0, 0) {
                    self.backend.move_rel(x, y)?;
                }
            }
            InputCommand::Scroll { dx, dy } => {
                let (x, y) = self.scrolls.add(dx, dy);
                if (x, y) != (0, 0) {
                    self.backend.scroll(x, y)?;
                }
            }
            InputCommand::Button { btn, action } => match action {
                BtnAction::Click => {
                    self.backend.button(btn, true)?;
                    self.backend.button(btn, false)?;
                }
                BtnAction::Down => {
                    self.backend.button(btn, true)?;
                    hold(&mut self.held_buttons, btn);
                }
                BtnAction::Up => {
                    self.backend.button(btn, false)?;
                    self.held_buttons.retain(|b| *b != btn);
                }
            },
            InputCommand::Text(s) => self.backend.text(&s)?,
            InputCommand::Key { key, mods, action } => {
                if matches!(action, KeyAction::Press | KeyAction::Down) {
                    for m in &mods {
                        self.backend.modifier(*m, true)?;
                        hold(&mut self.held_mods, *m);
                    }
                    self.backend.key(&key, true)?;
                    hold(&mut self.held_keys, key);
                }
                if matches!(action, KeyAction::Press | KeyAction::Up) {
                    self.backend.key(&key, false)?;
                    self.held_keys.retain(|k| *k != key);
                    for m in mods.iter().rev() {
                        self.backend.modifier(*m, false)?;
                        self.held_mods.retain(|h| h != m);
                    }
                }
            }
            InputCommand::ReleaseAll => self.release_all()?,
        }
        Ok(())
    }

    /// Relâche tout ce qui est tenu. Continue même si un relâchement échoue.
    fn release_all(&mut self) -> anyhow::Result<()> {
        let mut first_err = None;
        let mut note = |r: anyhow::Result<()>| {
            if let Err(e) = r {
                first_err.get_or_insert(e);
            }
        };
        for key in std::mem::take(&mut self.held_keys).iter().rev() {
            note(self.backend.key(key, false));
        }
        for btn in std::mem::take(&mut self.held_buttons) {
            note(self.backend.button(btn, false));
        }
        for m in std::mem::take(&mut self.held_mods).into_iter().rev() {
            note(self.backend.modifier(m, false));
        }
        self.moves = Accumulator::default();
        self.scrolls = Accumulator::default();
        first_err.map_or(Ok(()), Err)
    }
}

fn hold<T: PartialEq>(held: &mut Vec<T>, item: T) {
    if !held.contains(&item) {
        held.push(item);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::input::{Call, MockBackend};
    use crate::protocol::{BtnAction, KeyAction, KeyName, Modifier, MouseBtn};
    use crate::server::InputCommand;

    fn dispatcher() -> Dispatcher<MockBackend> {
        Dispatcher::new(MockBackend::default())
    }

    fn calls(d: &Dispatcher<MockBackend>) -> &[Call] {
        &d.backend().calls
    }

    #[test]
    fn subpixel_moves_accumulate() {
        let mut d = dispatcher();
        for _ in 0..2 {
            d.apply(InputCommand::Move { dx: 0.4, dy: 0.0 }).unwrap();
        }
        assert!(calls(&d).is_empty(), "0.8 px: nothing emitted yet");
        d.apply(InputCommand::Move { dx: 0.4, dy: 0.0 }).unwrap();
        assert_eq!(calls(&d), [Call::Move(1, 0)]);
    }

    #[test]
    fn negative_moves_accumulate_toward_zero() {
        let mut d = dispatcher();
        d.apply(InputCommand::Move { dx: -1.5, dy: 2.7 }).unwrap();
        d.apply(InputCommand::Move { dx: -0.5, dy: 0.3 }).unwrap();
        assert_eq!(calls(&d), [Call::Move(-1, 2), Call::Move(-1, 1)]);
    }

    #[test]
    fn subpixel_scroll_accumulates() {
        let mut d = dispatcher();
        d.apply(InputCommand::Scroll { dx: 0.0, dy: 0.6 }).unwrap();
        d.apply(InputCommand::Scroll { dx: 0.0, dy: 0.6 }).unwrap();
        assert_eq!(calls(&d), [Call::Scroll(0, 1)]);
    }

    #[test]
    fn click_is_down_up() {
        let mut d = dispatcher();
        d.apply(InputCommand::Button {
            btn: MouseBtn::Left,
            action: BtnAction::Click,
        })
        .unwrap();
        assert_eq!(
            calls(&d),
            [
                Call::Button(MouseBtn::Left, true),
                Call::Button(MouseBtn::Left, false)
            ]
        );
    }

    #[test]
    fn ctrl_c_press_order() {
        let mut d = dispatcher();
        d.apply(InputCommand::Key {
            key: KeyName::Char('c'),
            mods: vec![Modifier::Ctrl],
            action: KeyAction::Press,
        })
        .unwrap();
        assert_eq!(
            calls(&d),
            [
                Call::Mod(Modifier::Ctrl, true),
                Call::Key(KeyName::Char('c'), true),
                Call::Key(KeyName::Char('c'), false),
                Call::Mod(Modifier::Ctrl, false),
            ]
        );
    }

    #[test]
    fn modifiers_release_in_reverse_order() {
        let mut d = dispatcher();
        d.apply(InputCommand::Key {
            key: KeyName::Tab,
            mods: vec![Modifier::Ctrl, Modifier::Shift],
            action: KeyAction::Press,
        })
        .unwrap();
        assert_eq!(calls(&d)[4], Call::Mod(Modifier::Shift, false));
        assert_eq!(calls(&d)[5], Call::Mod(Modifier::Ctrl, false));
    }

    #[test]
    fn text_is_forwarded() {
        let mut d = dispatcher();
        d.apply(InputCommand::Text("Été".into())).unwrap();
        assert_eq!(calls(&d), [Call::Text("Été".into())]);
    }

    #[test]
    fn release_all_on_disconnect() {
        let mut d = dispatcher();
        d.apply(InputCommand::Button {
            btn: MouseBtn::Left,
            action: BtnAction::Down,
        })
        .unwrap();
        d.apply(InputCommand::Key {
            key: KeyName::Char('a'),
            mods: vec![Modifier::Shift],
            action: KeyAction::Down,
        })
        .unwrap();
        let before = calls(&d).len();
        d.apply(InputCommand::ReleaseAll).unwrap();
        let released = &calls(&d)[before..];
        assert!(released.contains(&Call::Button(MouseBtn::Left, false)));
        assert!(released.contains(&Call::Key(KeyName::Char('a'), false)));
        assert!(released.contains(&Call::Mod(Modifier::Shift, false)));
        assert_eq!(released.len(), 3);

        d.apply(InputCommand::ReleaseAll).unwrap();
        assert_eq!(
            calls(&d).len(),
            before + 3,
            "state cleared after release-all"
        );
    }

    #[test]
    fn up_forgets_held_button() {
        let mut d = dispatcher();
        d.apply(InputCommand::Button {
            btn: MouseBtn::Right,
            action: BtnAction::Down,
        })
        .unwrap();
        d.apply(InputCommand::Button {
            btn: MouseBtn::Right,
            action: BtnAction::Up,
        })
        .unwrap();
        d.apply(InputCommand::ReleaseAll).unwrap();
        assert_eq!(calls(&d).len(), 2);
    }

    #[test]
    fn release_all_when_nothing_held_is_noop() {
        let mut d = dispatcher();
        d.apply(InputCommand::ReleaseAll).unwrap();
        assert!(calls(&d).is_empty());
    }
}
