//! Réseau local : adresses autorisées, IP à annoncer, choix du port.

use std::io;
use std::net::{IpAddr, Ipv4Addr, SocketAddr};

use tokio::net::TcpListener;

/// Port par défaut et dernier port de repli.
pub const DEFAULT_PORT: u16 = 47_800;
pub const LAST_FALLBACK_PORT: u16 = 47_810;

/// Adresse source acceptée : réseau privé, link-local ou boucle locale.
pub fn is_allowed_peer(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(v4) => v4.is_private() || v4.is_link_local() || v4.is_loopback(),
        IpAddr::V6(v6) => {
            v6.is_loopback()
                || v6
                    .to_ipv4_mapped()
                    .is_some_and(|v4| is_allowed_peer(IpAddr::V4(v4)))
        }
    }
}

/// Garde les IPv4 privées, sans doublon, 192.168.* d'abord puis 10.* puis 172.16-31.*.
pub fn sort_private(ips: Vec<Ipv4Addr>) -> Vec<Ipv4Addr> {
    fn rank(ip: &Ipv4Addr) -> u8 {
        match ip.octets() {
            [192, 168, ..] => 0,
            [10, ..] => 1,
            _ => 2,
        }
    }
    let mut out: Vec<Ipv4Addr> = Vec::new();
    for ip in ips.into_iter().filter(Ipv4Addr::is_private) {
        if !out.contains(&ip) {
            out.push(ip);
        }
    }
    out.sort_by_key(rank);
    out
}

/// IPv4 privées des interfaces de ce PC, la préférée d'abord.
pub fn private_ipv4s() -> Vec<Ipv4Addr> {
    let ips = local_ip_address::list_afinet_netifas()
        .map(|list| {
            list.into_iter()
                .filter_map(|(_, ip)| match ip {
                    IpAddr::V4(v4) => Some(v4),
                    IpAddr::V6(_) => None,
                })
                .collect()
        })
        .unwrap_or_default();
    sort_private(ips)
}

/// Écoute sur le premier port libre entre `start` et `end` inclus.
pub async fn bind_with_fallback(
    ip: IpAddr,
    start: u16,
    end: u16,
) -> io::Result<(TcpListener, u16)> {
    let mut last_err = io::Error::new(io::ErrorKind::AddrInUse, "aucun port libre");
    for port in start..=end {
        match TcpListener::bind(SocketAddr::new(ip, port)).await {
            Ok(listener) => {
                let bound = listener.local_addr()?.port();
                return Ok((listener, bound));
            }
            Err(e) => last_err = e,
        }
    }
    Err(last_err)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::net::{IpAddr, Ipv4Addr, Ipv6Addr};

    #[test]
    fn allowed_peers_are_lan_or_loopback() {
        assert!(is_allowed_peer(IpAddr::V4(Ipv4Addr::new(192, 168, 1, 5))));
        assert!(is_allowed_peer(IpAddr::V4(Ipv4Addr::new(10, 2, 3, 4))));
        assert!(is_allowed_peer(IpAddr::V4(Ipv4Addr::new(172, 31, 0, 1))));
        assert!(is_allowed_peer(IpAddr::V4(Ipv4Addr::new(169, 254, 7, 7))));
        assert!(is_allowed_peer(IpAddr::V4(Ipv4Addr::LOCALHOST)));
        assert!(is_allowed_peer(IpAddr::V6(Ipv6Addr::LOCALHOST)));
        assert!(is_allowed_peer("::ffff:192.168.1.9".parse().unwrap()));
    }

    #[test]
    fn public_peers_are_refused() {
        assert!(!is_allowed_peer(IpAddr::V4(Ipv4Addr::new(8, 8, 8, 8))));
        assert!(!is_allowed_peer(IpAddr::V4(Ipv4Addr::new(172, 32, 0, 1))));
        assert!(!is_allowed_peer("2001:db8::1".parse().unwrap()));
    }

    #[test]
    fn private_ips_sorted() {
        let ips = vec![
            Ipv4Addr::new(10, 0, 0, 5),
            Ipv4Addr::new(8, 8, 8, 8),
            Ipv4Addr::new(172, 20, 1, 1),
            Ipv4Addr::LOCALHOST,
            Ipv4Addr::new(192, 168, 1, 20),
            Ipv4Addr::new(169, 254, 3, 3),
            Ipv4Addr::new(192, 168, 1, 20),
        ];
        assert_eq!(
            sort_private(ips),
            vec![
                Ipv4Addr::new(192, 168, 1, 20),
                Ipv4Addr::new(10, 0, 0, 5),
                Ipv4Addr::new(172, 20, 1, 1),
            ]
        );
    }

    #[tokio::test]
    async fn bind_falls_back_to_next_port() {
        let ip = IpAddr::V4(Ipv4Addr::LOCALHOST);
        let (_first, p1) = bind_with_fallback(ip, 48_700, 48_710).await.unwrap();
        let (_second, p2) = bind_with_fallback(ip, p1, 48_710).await.unwrap();
        assert!(
            p2 > p1,
            "second bind must skip the occupied port {p1}, got {p2}"
        );
    }

    #[tokio::test]
    async fn bind_fails_when_range_exhausted() {
        let ip = IpAddr::V4(Ipv4Addr::LOCALHOST);
        let (_held, p) = bind_with_fallback(ip, 48_720, 48_730).await.unwrap();
        assert!(bind_with_fallback(ip, p, p).await.is_err());
    }
}
