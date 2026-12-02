use std::net::{IpAddr, SocketAddr};

#[cfg(all(feature = "flutter", not(any(target_os = "android", target_os = "ios"))))]
pub(super) const FPS: i32 = 120;

pub(super) fn is_local_address(target: &str) -> bool {
    let address = target
        .parse::<IpAddr>()
        .or_else(|_| target.parse::<SocketAddr>().map(|socket| socket.ip()));
    match address {
        Ok(IpAddr::V4(ip)) => ip.is_private() || ip.is_link_local(),
        Ok(IpAddr::V6(ip)) => {
            if let Some(ip) = ip.to_ipv4_mapped() {
                return ip.is_private() || ip.is_link_local();
            }
            let prefix = ip.segments()[0];
            prefix & 0xfe00 == 0xfc00 || prefix & 0xffc0 == 0xfe80
        }
        Err(_) => false,
    }
}

#[cfg(test)]
mod tests {
    use super::is_local_address;

    #[test]
    fn local_ip_with_or_without_direct_access_port_uses_lan_profile() {
        for target in [
            "192.168.0.107",
            "192.168.0.107:21119",
            "10.0.0.2",
            "169.254.13.10",
            "fd00::2",
            "[fe80::2%4]:21118",
            "::ffff:192.168.0.107",
        ] {
            assert!(is_local_address(target), "{target}");
        }
    }

    #[test]
    fn rendezvous_ids_public_addresses_and_loopback_keep_existing_defaults() {
        for target in [
            "271918644",
            "271918644@broker.example",
            "203.0.113.2:21118",
            "[2001:db8::2]:21118",
            "127.0.0.1",
            "desktop.example:21118",
        ] {
            assert!(!is_local_address(target), "{target}");
        }
    }
}
