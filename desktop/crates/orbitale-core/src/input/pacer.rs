//! Étale les déplacements arrivés groupés.
//!
//! Le Wi-Fi livre parfois plusieurs messages de déplacement d'un coup après
//! un trou. Appliqués d'un bloc, ils font sauter le curseur. Le régulateur
//! émet la moitié du reste à chaque pas (toutes les [`STEP`]), et tout le
//! reste quand il passe sous un pixel : un paquet est étalé sur ~10 ms.

use std::time::Duration;

/// Intervalle entre deux pas.
pub const STEP: Duration = Duration::from_millis(4);

#[derive(Debug, Default)]
pub struct Pacer {
    x: f32,
    y: f32,
}

impl Pacer {
    pub fn add(&mut self, dx: f32, dy: f32) {
        self.x += dx;
        self.y += dy;
    }

    pub fn is_idle(&self) -> bool {
        self.x == 0.0 && self.y == 0.0
    }

    /// Déplacement à appliquer maintenant, ou `None` s'il ne reste rien.
    pub fn step(&mut self) -> Option<(f32, f32)> {
        if self.is_idle() {
            return None;
        }
        if self.x.hypot(self.y) < 1.0 {
            return self.drain();
        }
        let (x, y) = (self.x / 2.0, self.y / 2.0);
        self.x -= x;
        self.y -= y;
        Some((x, y))
    }

    /// Tout le reste, d'un coup (avant un clic, pour garder l'ordre).
    pub fn drain(&mut self) -> Option<(f32, f32)> {
        if self.is_idle() {
            return None;
        }
        let out = (self.x, self.y);
        self.x = 0.0;
        self.y = 0.0;
        Some(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(p: &mut Pacer) -> Vec<(f32, f32)> {
        std::iter::from_fn(|| p.step()).collect()
    }

    #[test]
    fn idle_pacer_emits_nothing() {
        let mut p = Pacer::default();
        assert!(p.is_idle());
        assert_eq!(p.step(), None);
        assert_eq!(p.drain(), None);
    }

    #[test]
    fn a_burst_is_spread_over_several_steps_and_sums_exactly() {
        let mut p = Pacer::default();
        p.add(10.0, -6.0);
        let steps = run(&mut p);
        assert_eq!(steps[0], (5.0, -3.0));
        assert!(steps.len() >= 3 && steps.len() <= 6, "{steps:?}");
        let (sx, sy) = steps
            .iter()
            .fold((0.0, 0.0), |(a, b), (x, y)| (a + x, b + y));
        assert_eq!((sx, sy), (10.0, -6.0));
        assert!(p.is_idle());
    }

    #[test]
    fn under_one_pixel_goes_out_at_once() {
        let mut p = Pacer::default();
        p.add(0.6, 0.3);
        assert_eq!(p.step(), Some((0.6, 0.3)));
        assert_eq!(p.step(), None);
    }

    #[test]
    fn drain_takes_everything() {
        let mut p = Pacer::default();
        p.add(40.0, 2.0);
        p.step();
        assert_eq!(p.drain(), Some((20.0, 1.0)));
        assert!(p.is_idle());
    }
}
