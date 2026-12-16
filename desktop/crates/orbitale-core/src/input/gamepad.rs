//! Manette Xbox 360 virtuelle, branchée par le pilote ViGEmBus.
//!
//! Le serveur branche une manette à la première trame `pad` d'une session et
//! la débranche à `padEnd` ou à la fin de la session (abandon de la valeur).

use std::sync::{Arc, Mutex};

use crate::protocol::PadStatus;

/// Rapport XInput : boutons, sticks en i16, gâchettes en u8.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct PadReport {
    pub buttons: u16,
    pub lx: i16,
    pub ly: i16,
    pub rx: i16,
    pub ry: i16,
    pub lt: u8,
    pub rt: u8,
}

impl PadReport {
    /// Convertit un message `pad` déjà validé (axes dans [-1, 1], gâchettes
    /// dans [0, 1]).
    pub fn from_message(b: u16, axes: [f32; 4], lt: f32, rt: f32) -> Self {
        Self {
            buttons: b,
            lx: axis(axes[0]),
            ly: axis(axes[1]),
            rx: axis(axes[2]),
            ry: axis(axes[3]),
            lt: trigger(lt),
            rt: trigger(rt),
        }
    }
}

fn axis(v: f32) -> i16 {
    (v.clamp(-1.0, 1.0) * f32::from(i16::MAX)).round() as i16
}

fn trigger(v: f32) -> u8 {
    (v.clamp(0.0, 1.0) * f32::from(u8::MAX)).round() as u8
}

/// Manette branchée ; la débrancher = l'abandonner.
pub trait VirtualPad: Send {
    fn update(&mut self, report: &PadReport) -> Result<(), PadStatus>;
}

/// Reçoit les vibrations demandées par les jeux : (gros moteur, petit
/// moteur), de 0 à 255. Peut être appelé depuis un autre fil, y compris
/// juste après le débranchement.
pub type RumbleSink = Box<dyn Fn(u8, u8) + Send + Sync>;

/// Sait brancher des manettes virtuelles.
pub trait PadBackend: Send + Sync {
    fn plug(&self, rumble: RumbleSink) -> Result<Box<dyn VirtualPad>, PadStatus>;
}

/// Pour les systèmes sans ViGEmBus : le pilote manque toujours.
pub struct NoPads;

impl PadBackend for NoPads {
    fn plug(&self, _rumble: RumbleSink) -> Result<Box<dyn VirtualPad>, PadStatus> {
        Err(PadStatus::NoDriver)
    }
}

#[cfg(windows)]
pub use vigem::VigemPads;

#[cfg(windows)]
mod vigem {
    use super::{PadBackend, PadReport, PadStatus, RumbleSink, VirtualPad};
    use vigem_client::{Client, Error, TargetId, XButtons, XGamepad, Xbox360Wired};

    /// Manettes ViGEmBus.
    pub struct VigemPads;

    struct Pad(Xbox360Wired<Client>);

    fn status(e: &Error) -> PadStatus {
        match e {
            Error::BusNotFound => PadStatus::NoDriver,
            _ => PadStatus::Failed,
        }
    }

    impl PadBackend for VigemPads {
        fn plug(&self, rumble: RumbleSink) -> Result<Box<dyn VirtualPad>, PadStatus> {
            let client = Client::connect().map_err(|e| status(&e))?;
            let mut target = Xbox360Wired::new(client, TargetId::XBOX360_WIRED);
            target.plugin().map_err(|e| status(&e))?;
            target.wait_ready().map_err(|e| status(&e))?;
            // Sans notifications, la manette marche quand même, sans vibrer.
            // Le fil s'arrête tout seul quand la manette est débranchée.
            if let Ok(requests) = target.request_notification() {
                drop(requests.spawn_thread(move |_, n| rumble(n.large_motor, n.small_motor)));
            }
            Ok(Box::new(Pad(target)))
        }
    }

    impl VirtualPad for Pad {
        fn update(&mut self, r: &PadReport) -> Result<(), PadStatus> {
            let report = XGamepad {
                buttons: XButtons { raw: r.buttons },
                left_trigger: r.lt,
                right_trigger: r.rt,
                thumb_lx: r.lx,
                thumb_ly: r.ly,
                thumb_rx: r.rx,
                thumb_ry: r.ry,
            };
            self.0.update(&report).map_err(|e| status(&e))
        }
    }
}

/// Ce que la manette factice a reçu.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PadCall {
    Plugged,
    PlugFailed,
    Update(PadReport),
    Unplugged,
}

/// Manettes factices pour les tests : journal partagé des appels.
#[derive(Clone)]
pub struct FakePads {
    fail: Option<PadStatus>,
    log: Arc<Mutex<Vec<PadCall>>>,
    /// Gardé après le débranchement, comme une notification tardive du pilote.
    rumble: Arc<Mutex<Option<RumbleSink>>>,
}

impl FakePads {
    pub fn working() -> Self {
        Self {
            fail: None,
            log: Arc::default(),
            rumble: Arc::default(),
        }
    }

    pub fn no_driver() -> Self {
        Self {
            fail: Some(PadStatus::NoDriver),
            ..Self::working()
        }
    }

    /// Simule un jeu qui fait vibrer la dernière manette branchée.
    pub fn rumble(&self, large: u8, small: u8) {
        if let Some(sink) = self.rumble.lock().expect("vibrations").as_ref() {
            sink(large, small);
        }
    }

    pub fn log(&self) -> Vec<PadCall> {
        self.log.lock().expect("journal").clone()
    }

    fn push(&self, call: PadCall) {
        self.log.lock().expect("journal").push(call);
    }
}

impl PadBackend for FakePads {
    fn plug(&self, rumble: RumbleSink) -> Result<Box<dyn VirtualPad>, PadStatus> {
        if let Some(status) = self.fail {
            self.push(PadCall::PlugFailed);
            return Err(status);
        }
        *self.rumble.lock().expect("vibrations") = Some(rumble);
        self.push(PadCall::Plugged);
        Ok(Box::new(FakePad(self.clone())))
    }
}

struct FakePad(FakePads);

impl VirtualPad for FakePad {
    fn update(&mut self, report: &PadReport) -> Result<(), PadStatus> {
        self.0.push(PadCall::Update(*report));
        Ok(())
    }
}

impl Drop for FakePad {
    fn drop(&mut self) {
        self.0.push(PadCall::Unplugged);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn axes_cover_the_full_i16_range_and_up_is_positive() {
        let r = PadReport::from_message(0, [1.0, -1.0, 0.5, 0.0], 0.0, 0.0);
        assert_eq!((r.lx, r.ly, r.rx, r.ry), (32767, -32767, 16384, 0));
    }

    #[test]
    fn triggers_map_to_u8() {
        let r = PadReport::from_message(0, [0.0; 4], 1.0, 0.5);
        assert_eq!((r.lt, r.rt), (255, 128));
    }

    #[test]
    fn buttons_pass_through_as_xinput_bits() {
        let r = PadReport::from_message(0x1000 | 0x0001, [0.0; 4], 0.0, 0.0);
        assert_eq!(r.buttons, 0x1001);
    }

    #[test]
    fn out_of_range_values_are_clamped() {
        let r = PadReport::from_message(0, [2.0, -3.0, 0.0, 0.0], 9.0, -1.0);
        assert_eq!((r.lx, r.ly, r.lt, r.rt), (32767, -32767, 255, 0));
    }
}
