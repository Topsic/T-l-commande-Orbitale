//! Limitation des échecs d'authentification par adresse IP.

use std::collections::HashMap;
use std::net::IpAddr;

/// Nombre d'échecs tolérés dans la fenêtre.
pub const MAX_FAILURES: usize = 5;
/// Durée de la fenêtre, en secondes.
pub const WINDOW_SECS: u64 = 60;

/// Retient les échecs récents de chaque adresse.
#[derive(Debug, Default)]
pub struct RateLimiter {
    failures: HashMap<IpAddr, Vec<u64>>,
}

impl RateLimiter {
    /// `true` si cette adresse peut encore tenter de s'authentifier.
    pub fn check(&mut self, ip: IpAddr, now: u64) -> bool {
        self.prune(ip, now);
        self.failures.get(&ip).map_or(0, Vec::len) < MAX_FAILURES
    }

    pub fn record_failure(&mut self, ip: IpAddr, now: u64) {
        self.prune(ip, now);
        self.failures.entry(ip).or_default().push(now);
    }

    fn prune(&mut self, ip: IpAddr, now: u64) {
        if let Some(list) = self.failures.get_mut(&ip) {
            list.retain(|t| now.saturating_sub(*t) < WINDOW_SECS);
            if list.is_empty() {
                self.failures.remove(&ip);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::net::{IpAddr, Ipv4Addr};

    const IP: IpAddr = IpAddr::V4(Ipv4Addr::new(192, 168, 1, 30));
    const OTHER: IpAddr = IpAddr::V4(Ipv4Addr::new(192, 168, 1, 31));

    #[test]
    fn rate_limiter_blocks_6th_failure_within_60s() {
        let mut r = RateLimiter::default();
        for i in 0..5 {
            assert!(r.check(IP, 100 + i), "attempt {i} allowed");
            r.record_failure(IP, 100 + i);
        }
        assert!(!r.check(IP, 110));
        assert!(r.check(OTHER, 110), "other addresses are not affected");
    }

    #[test]
    fn rate_limiter_resets_after_60s() {
        let mut r = RateLimiter::default();
        for _ in 0..5 {
            r.record_failure(IP, 100);
        }
        assert!(!r.check(IP, 159));
        assert!(r.check(IP, 160));
    }
}
