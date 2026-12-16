//! Appairage : jetons à usage unique, clés d'appareil, limitation de débit.

pub mod devices;
pub mod rate_limit;
pub mod token;

pub use devices::{DeviceRecord, DeviceStore};
pub use rate_limit::RateLimiter;
pub use token::{PairingManager, PairingToken, TOKEN_TTL_SECS};
