//! Fil système dédié à l'injection : les appels au système sont bloquants.

use std::time::Instant;

use tokio::sync::mpsc;
use tokio::sync::mpsc::error::TryRecvError;

use super::pacer::{Pacer, STEP};
use super::{Dispatcher, InputBackend};
use crate::server::InputCommand;

/// Taille du tampon de commandes : quelques secondes de mouvements à 120 Hz.
const QUEUE: usize = 512;

/// Démarre le fil d'injection et rend le canal qui l'alimente.
///
/// Le backend est créé dans le fil lui-même (certains backends ne sont pas
/// `Send`). Si sa création échoue, le fil s'arrête et le canal se ferme.
pub fn spawn_input_worker<B: InputBackend + 'static>(
    backend_factory: impl FnOnce() -> anyhow::Result<B> + Send + 'static,
) -> mpsc::Sender<InputCommand> {
    let (tx, mut rx) = mpsc::channel::<InputCommand>(QUEUE);
    std::thread::Builder::new()
        .name("orbitale-input".into())
        .spawn(move || {
            let backend = match backend_factory() {
                Ok(b) => b,
                Err(e) => {
                    eprintln!("injection indisponible : {e:#}");
                    return;
                }
            };
            let mut dispatcher = Dispatcher::new(backend);
            let mut pacer = Pacer::default();
            let mut last_step = Instant::now() - STEP;
            let apply = |d: &mut Dispatcher<B>, cmd| {
                if let Err(e) = d.apply(cmd) {
                    eprintln!("injection : {e:#}");
                }
            };
            loop {
                let cmd = if pacer.is_idle() {
                    match rx.blocking_recv() {
                        Some(cmd) => cmd,
                        None => break,
                    }
                } else {
                    match rx.try_recv() {
                        Ok(cmd) => cmd,
                        Err(TryRecvError::Empty) => {
                            std::thread::sleep(STEP.saturating_sub(last_step.elapsed()));
                            if let Some((dx, dy)) = pacer.step() {
                                apply(&mut dispatcher, InputCommand::Move { dx, dy });
                            }
                            last_step = Instant::now();
                            continue;
                        }
                        Err(TryRecvError::Disconnected) => break,
                    }
                };
                match cmd {
                    InputCommand::Move { dx, dy } => {
                        pacer.add(dx, dy);
                        // Premier pas tout de suite : pas de retard ajouté
                        // quand les messages arrivent régulièrement.
                        if last_step.elapsed() >= STEP {
                            if let Some((dx, dy)) = pacer.step() {
                                apply(&mut dispatcher, InputCommand::Move { dx, dy });
                            }
                            last_step = Instant::now();
                        }
                    }
                    other => {
                        // Le mouvement en attente passe avant le clic.
                        if let Some((dx, dy)) = pacer.drain() {
                            apply(&mut dispatcher, InputCommand::Move { dx, dy });
                        }
                        apply(&mut dispatcher, other);
                    }
                }
            }
            if let Some((dx, dy)) = pacer.drain() {
                apply(&mut dispatcher, InputCommand::Move { dx, dy });
            }
            apply(&mut dispatcher, InputCommand::ReleaseAll);
        })
        .expect("création du fil d'injection");
    tx
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::input::{Call, InputBackend};
    use crate::protocol::{KeyName, Modifier, MouseBtn};
    use crate::server::InputCommand;
    use std::sync::{Arc, Mutex};
    use std::time::{Duration, Instant};

    struct SharedMock(Arc<Mutex<Vec<Call>>>);

    impl InputBackend for SharedMock {
        fn move_rel(&mut self, dx: i32, dy: i32) -> anyhow::Result<()> {
            self.0.lock().unwrap().push(Call::Move(dx, dy));
            Ok(())
        }
        fn button(&mut self, b: MouseBtn, down: bool) -> anyhow::Result<()> {
            self.0.lock().unwrap().push(Call::Button(b, down));
            Ok(())
        }
        fn scroll(&mut self, dx: i32, dy: i32) -> anyhow::Result<()> {
            self.0.lock().unwrap().push(Call::Scroll(dx, dy));
            Ok(())
        }
        fn text(&mut self, s: &str) -> anyhow::Result<()> {
            self.0.lock().unwrap().push(Call::Text(s.into()));
            Ok(())
        }
        fn key(&mut self, k: &KeyName, down: bool) -> anyhow::Result<()> {
            self.0.lock().unwrap().push(Call::Key(*k, down));
            Ok(())
        }
        fn modifier(&mut self, m: Modifier, down: bool) -> anyhow::Result<()> {
            self.0.lock().unwrap().push(Call::Mod(m, down));
            Ok(())
        }
    }

    fn moved(calls: &[Call]) -> (i32, i32) {
        calls.iter().fold((0, 0), |(x, y), c| match c {
            Call::Move(dx, dy) => (x + dx, y + dy),
            _ => (x, y),
        })
    }

    #[test]
    fn worker_forwards_to_backend() {
        let calls = Arc::new(Mutex::new(Vec::new()));
        let shared = calls.clone();
        let tx = spawn_input_worker(move || Ok(SharedMock(shared)));
        tx.blocking_send(InputCommand::Move { dx: 5.0, dy: -3.0 })
            .unwrap();
        tx.blocking_send(InputCommand::Button {
            btn: MouseBtn::Left,
            action: crate::protocol::BtnAction::Down,
        })
        .unwrap();
        tx.blocking_send(InputCommand::ReleaseAll).unwrap();
        let start = Instant::now();
        while !calls
            .lock()
            .unwrap()
            .contains(&Call::Button(MouseBtn::Left, false))
            && start.elapsed() < Duration::from_secs(2)
        {
            std::thread::sleep(Duration::from_millis(5));
        }
        let got = calls.lock().unwrap().clone();
        let n = got.len();
        assert_eq!(moved(&got), (5, -3));
        assert_eq!(
            got[n - 2..],
            [
                Call::Button(MouseBtn::Left, true),
                Call::Button(MouseBtn::Left, false),
            ]
        );
    }

    #[test]
    fn a_burst_of_moves_is_spread_out() {
        let calls = Arc::new(Mutex::new(Vec::new()));
        let shared = calls.clone();
        let tx = spawn_input_worker(move || Ok(SharedMock(shared)));
        tx.blocking_send(InputCommand::Move { dx: 40.0, dy: 0.0 })
            .unwrap();
        let start = Instant::now();
        while moved(&calls.lock().unwrap()) != (40, 0) && start.elapsed() < Duration::from_secs(2) {
            std::thread::sleep(Duration::from_millis(5));
        }
        let got = calls.lock().unwrap().clone();
        assert_eq!(moved(&got), (40, 0));
        assert!(got.len() >= 3, "burst applied in one jump: {got:?}");
        assert!(got
            .iter()
            .all(|c| matches!(c, Call::Move(dx, _) if *dx <= 20)));
    }

    #[test]
    fn worker_survives_failing_factory() {
        let tx =
            spawn_input_worker(|| -> anyhow::Result<SharedMock> { anyhow::bail!("pas d'accès") });
        // Le fil s'arrête proprement : l'envoi échoue au lieu de bloquer.
        let start = Instant::now();
        while tx.blocking_send(InputCommand::ReleaseAll).is_ok() {
            assert!(
                start.elapsed() < Duration::from_secs(2),
                "worker should have stopped"
            );
            std::thread::sleep(Duration::from_millis(5));
        }
    }
}
