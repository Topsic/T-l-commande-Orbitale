//! Fil système dédié à l'injection : les appels au système sont bloquants.

use tokio::sync::mpsc;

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
            while let Some(cmd) = rx.blocking_recv() {
                if let Err(e) = dispatcher.apply(cmd) {
                    eprintln!("injection : {e:#}");
                }
            }
            let _ = dispatcher.apply(InputCommand::ReleaseAll);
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

    fn wait_for(calls: &Arc<Mutex<Vec<Call>>>, n: usize) -> Vec<Call> {
        let start = Instant::now();
        while calls.lock().unwrap().len() < n && start.elapsed() < Duration::from_secs(2) {
            std::thread::sleep(Duration::from_millis(5));
        }
        calls.lock().unwrap().clone()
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
        assert_eq!(
            wait_for(&calls, 3),
            [
                Call::Move(5, -3),
                Call::Button(MouseBtn::Left, true),
                Call::Button(MouseBtn::Left, false),
            ]
        );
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
