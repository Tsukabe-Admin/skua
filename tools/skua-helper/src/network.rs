//! `skua-helper network`: what the bar's network pill shows, told the moment it
//! changes, with no program started to find out.
//!
//! The pill shows the interface of the default route, its address and, on
//! Wi-Fi, the network's name (SSID). The bar used to run
//! `scripts/network-status.sh` every 4 s for that: a shell, `ip` and `awk`
//! twice, `nmcli` on Wi-Fi, about a hundred programs a minute. This job listens
//! on the kernel's routing socket instead (netlink: one message whenever a link,
//! an address or a route changes), looks again a moment after such a message,
//! and writes a line only when what it found differs from the last one. It also
//! looks once a minute, for a Wi-Fi name that changes with nothing else.
//!
//! What it looks at is what the script looked at: the default route of the
//! main routing table (IPv4's, else IPv6's; one that only refuses traffic, as a
//! VPN's leak protection may add, is no way out), the interface's first IPv4
//! address, else its first global IPv6 one that is not being retired, and the
//! Wi-Fi name from the driver (what `iwgetid` reads), else from NetworkManager,
//! else the interface's own name.
//!
//! To the bar (stdout), after the hello line (protocol.rs):
//!
//! ```text
//! {"event":"status","online":true,"iface":"wlan0","ip":"192.168.1.5","wireless":true,"ssid":"Home"}
//! {"event":"status","online":false}
//! ```
//!
//! `"ip"` is `""` while the interface has no address; `"ssid"` is `""` on a
//! wired interface. The job takes no commands; it ends when stdin closes.
//! `skua-helper network --once` prints one status line (no hello) and exits.

use std::ffi::CStr;
use std::fs;
use std::io;
use std::net::{Ipv4Addr, Ipv6Addr};
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::path::Path;
use std::process::ExitCode;
use std::time::{Duration, Instant};

use serde_json::{json, Value};
use zbus::{OwnedObjectPath, OwnedVariant};

use crate::protocol::{self, emit};

/// How long after a change the job looks: a link that comes up sends its
/// link, address and route messages within a few milliseconds of each other.
const SETTLE: Duration = Duration::from_millis(200);

/// How often it looks with no change announced.
const RECHECK: Duration = Duration::from_secs(60);

// Route flags (linux/route.h), as /proc/net/route and ipv6_route print them.
const RTF_UP: u32 = 0x0001;
const RTF_REJECT: u32 = 0x0200;
// An IPv6 address being retired (linux/if_addr.h), as /proc/net/if_inet6 prints it.
const IFA_F_DEPRECATED: u32 = 0x20;

const NM: &str = "org.freedesktop.NetworkManager";

/// What the pill shows. No interface: offline.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Status {
    pub iface: String,
    pub ip: String,
    pub wireless: bool,
    pub ssid: String,
}

impl Status {
    pub fn to_json(&self) -> Value {
        if self.iface.is_empty() {
            json!({"event": "status", "online": false})
        } else {
            json!({
                "event": "status",
                "online": true,
                "iface": self.iface,
                "ip": self.ip,
                "wireless": self.wireless,
                "ssid": self.ssid,
            })
        }
    }
}

pub fn run() -> ExitCode {
    let mut nm = NetworkManager::default();
    if std::env::args().nth(2).as_deref() == Some("--once") {
        emit(look(Path::new("/"), &mut nm).to_json());
        return ExitCode::SUCCESS;
    }
    protocol::hello("network");
    let socket = match listen() {
        Ok(socket) => socket,
        Err(err) => {
            protocol::error(format!(
                "cannot listen to the kernel's network changes: {err}"
            ));
            return ExitCode::FAILURE;
        }
    };
    // The bar sends nothing; stdin closing is how it says it is done.
    std::thread::spawn(|| {
        protocol::read_commands(|command| {
            protocol::error(format!("unknown command: {}", protocol::shape(&command)));
        });
        std::process::exit(0);
    });

    let mut shown: Option<Status> = None;
    let mut due = Some(Instant::now());
    let mut next_check = Instant::now() + RECHECK;
    loop {
        let now = Instant::now();
        if due.is_some_and(|at| at <= now) || next_check <= now {
            let status = look(Path::new("/"), &mut nm);
            if shown.as_ref() != Some(&status) {
                emit(status.to_json());
                shown = Some(status);
            }
            due = None;
            next_check = now + RECHECK;
        }
        let wake = due.map_or(next_check, |at| at.min(next_check));
        let timeout = wake.saturating_duration_since(Instant::now());
        match wait(&socket, timeout) {
            // Looks once, SETTLE after the first message of a burst: a stream of
            // messages (containers starting) cannot put the look off for good.
            Ok(true) => {
                if due.is_none() {
                    due = Some(Instant::now() + SETTLE);
                }
            }
            Ok(false) => {}
            Err(err) => {
                protocol::error(format!("lost the kernel's network changes: {err}"));
                return ExitCode::FAILURE;
            }
        }
    }
}

/// A routing socket that hears every change of a link, an address or a route.
fn listen() -> io::Result<OwnedFd> {
    // SAFETY: plain socket calls; the descriptor is owned as soon as it exists.
    unsafe {
        let fd = libc::socket(
            libc::AF_NETLINK,
            libc::SOCK_RAW | libc::SOCK_CLOEXEC | libc::SOCK_NONBLOCK,
            libc::NETLINK_ROUTE,
        );
        if fd < 0 {
            return Err(io::Error::last_os_error());
        }
        let socket = OwnedFd::from_raw_fd(fd);
        let mut address: libc::sockaddr_nl = std::mem::zeroed();
        address.nl_family = libc::AF_NETLINK as libc::sa_family_t;
        address.nl_groups = (libc::RTMGRP_LINK
            | libc::RTMGRP_IPV4_IFADDR
            | libc::RTMGRP_IPV4_ROUTE
            | libc::RTMGRP_IPV6_IFADDR
            | libc::RTMGRP_IPV6_ROUTE) as u32;
        let size = std::mem::size_of::<libc::sockaddr_nl>() as libc::socklen_t;
        if libc::bind(
            socket.as_raw_fd(),
            (&address as *const libc::sockaddr_nl).cast(),
            size,
        ) < 0
        {
            return Err(io::Error::last_os_error());
        }
        Ok(socket)
    }
}

/// Waits up to `timeout` for the socket; true when something changed. What the
/// messages say is not read: every look reads everything again.
fn wait(socket: &OwnedFd, timeout: Duration) -> io::Result<bool> {
    let mut poll = libc::pollfd {
        fd: socket.as_raw_fd(),
        events: libc::POLLIN,
        revents: 0,
    };
    let ms = timeout.as_millis().min(i32::MAX as u128) as libc::c_int;
    // SAFETY: one pollfd that lives across the call.
    let ready = unsafe { libc::poll(&mut poll, 1, ms) };
    if ready < 0 {
        let err = io::Error::last_os_error();
        return if err.kind() == io::ErrorKind::Interrupted {
            Ok(false)
        } else {
            Err(err)
        };
    }
    if ready == 0 {
        return Ok(false);
    }
    let mut buffer = [0u8; 16384];
    loop {
        // SAFETY: reads into a buffer of the length given.
        let n = unsafe {
            libc::recv(
                socket.as_raw_fd(),
                buffer.as_mut_ptr().cast(),
                buffer.len(),
                0,
            )
        };
        if n > 0 {
            continue;
        }
        if n == 0 {
            return Ok(true);
        }
        let err = io::Error::last_os_error();
        return match err.raw_os_error() {
            Some(libc::EAGAIN) => Ok(true),
            Some(libc::EINTR) => continue,
            // The kernel dropped messages it had no room for: something changed.
            Some(libc::ENOBUFS) => Ok(true),
            _ => Err(err),
        };
    }
}

/// What the pill shows now, from the files under `root` ("/" but in tests).
fn look(root: &Path, nm: &mut NetworkManager) -> Status {
    let read = |path: &str| fs::read_to_string(root.join(path)).unwrap_or_default();
    let Some(iface) =
        default_v4(&read("proc/net/route")).or_else(|| default_v6(&read("proc/net/ipv6_route")))
    else {
        return Status::default();
    };
    let ip = ipv4_of(&iface)
        .map(|address| address.to_string())
        .or_else(|| {
            global_v6(&read("proc/net/if_inet6"), &iface).map(|address| address.to_string())
        })
        .unwrap_or_default();
    let wireless = root
        .join("sys/class/net")
        .join(&iface)
        .join("wireless")
        .exists();
    let ssid = if wireless {
        driver_ssid(&iface)
            .or_else(|| nm.ssid(&iface))
            .unwrap_or_else(|| iface.clone())
    } else {
        String::new()
    };
    Status {
        iface,
        ip,
        wireless,
        ssid,
    }
}

/// The interface of the IPv4 default route (`/proc/net/route`): of those that
/// lead somewhere, the one with the lowest metric, the first of equals (the one
/// `ip route show default` lists first).
pub fn default_v4(table: &str) -> Option<String> {
    let mut best: Option<(u32, &str)> = None;
    for line in table.lines().skip(1) {
        let fields: Vec<&str> = line.split_whitespace().collect();
        let [iface, destination, _gateway, flags, _refs, _use, metric, mask, ..] = fields[..]
        else {
            continue;
        };
        let (Ok(flags), Ok(metric)) = (u32::from_str_radix(flags, 16), metric.parse::<u32>())
        else {
            continue;
        };
        if destination != "00000000"
            || mask != "00000000"
            || flags & RTF_UP == 0
            || flags & RTF_REJECT != 0
        {
            continue;
        }
        if best.is_none_or(|(lowest, _)| metric < lowest) {
            best = Some((metric, iface));
        }
    }
    best.map(|(_, iface)| iface.to_owned())
}

/// The interface of the IPv6 default route (`/proc/net/ipv6_route`), as
/// default_v4. A route that only refuses traffic (unreachable, prohibit,
/// blackhole) is listed on `lo` with the reject flag.
pub fn default_v6(table: &str) -> Option<String> {
    let mut best: Option<(u32, &str)> = None;
    for line in table.lines() {
        let fields: Vec<&str> = line.split_whitespace().collect();
        let [destination, length, _source, _source_length, _next_hop, metric, _refs, _use, flags, iface] =
            fields[..]
        else {
            continue;
        };
        let (Ok(flags), Ok(metric)) = (
            u32::from_str_radix(flags, 16),
            u32::from_str_radix(metric, 16),
        ) else {
            continue;
        };
        if length != "00"
            || destination.bytes().any(|b| b != b'0')
            || flags & RTF_UP == 0
            || flags & RTF_REJECT != 0
            || iface == "lo"
        {
            continue;
        }
        if best.is_none_or(|(lowest, _)| metric < lowest) {
            best = Some((metric, iface));
        }
    }
    best.map(|(_, iface)| iface.to_owned())
}

/// The first global IPv6 address of `iface` that is not being retired
/// (`/proc/net/if_inet6`: address, interface index, prefix length, scope,
/// flags, name; scope 0 is global).
pub fn global_v6(table: &str, iface: &str) -> Option<Ipv6Addr> {
    table.lines().find_map(|line| {
        let fields: Vec<&str> = line.split_whitespace().collect();
        let [address, _index, _length, scope, flags, name] = fields[..] else {
            return None;
        };
        let flags = u32::from_str_radix(flags, 16).ok()?;
        if name != iface || scope != "00" || flags & IFA_F_DEPRECATED != 0 || address.len() != 32 {
            return None;
        }
        u128::from_str_radix(address, 16).ok().map(Ipv6Addr::from)
    })
}

/// The first IPv4 address of `iface`: its primary one, as `ip -4 addr` lists
/// it first.
fn ipv4_of(iface: &str) -> Option<Ipv4Addr> {
    let mut head: *mut libc::ifaddrs = std::ptr::null_mut();
    // SAFETY: getifaddrs fills a list that freeifaddrs releases; each entry is
    // read only while the list exists, and a null address is skipped.
    unsafe {
        if libc::getifaddrs(&mut head) != 0 {
            return None;
        }
        let mut found = None;
        let mut entry = head;
        while !entry.is_null() {
            let item = &*entry;
            if !item.ifa_addr.is_null()
                && i32::from((*item.ifa_addr).sa_family) == libc::AF_INET
                && CStr::from_ptr(item.ifa_name).to_bytes() == iface.as_bytes()
            {
                let address = &*(item.ifa_addr as *const libc::sockaddr_in);
                found = Some(Ipv4Addr::from(u32::from_be(address.sin_addr.s_addr)));
                break;
            }
            entry = item.ifa_next;
        }
        libc::freeifaddrs(head);
        found
    }
}

/// The Wi-Fi name as the driver gives it (wireless extensions'
/// SIOCGIWESSID, what `iwgetid -r` asks); None where the kernel or the driver
/// has no such answer, or the interface is not connected.
fn driver_ssid(iface: &str) -> Option<String> {
    const SIOCGIWESSID: libc::c_ulong = 0x8B1B;
    const ESSID_MAX: usize = 32;

    #[repr(C)]
    struct Point {
        pointer: *mut libc::c_void,
        length: u16,
        flags: u16,
    }

    // struct iwreq: the interface's name, then a union whose largest member is
    // a struct iw_point.
    #[repr(C)]
    struct Request {
        name: [libc::c_char; libc::IFNAMSIZ],
        essid: Point,
    }

    if iface.len() >= libc::IFNAMSIZ {
        return None;
    }
    let mut name = [0 as libc::c_char; libc::IFNAMSIZ];
    for (to, from) in name.iter_mut().zip(iface.bytes()) {
        *to = from as libc::c_char;
    }
    let mut buffer = [0u8; ESSID_MAX + 1];
    let mut request = Request {
        name,
        essid: Point {
            pointer: buffer.as_mut_ptr().cast(),
            length: ESSID_MAX as u16,
            flags: 0,
        },
    };
    // SAFETY: an ordinary socket for the request, owned at once; the request
    // points at a buffer that outlives the call and says how long it is.
    let length = unsafe {
        let fd = libc::socket(libc::AF_INET, libc::SOCK_DGRAM | libc::SOCK_CLOEXEC, 0);
        if fd < 0 {
            return None;
        }
        let socket = OwnedFd::from_raw_fd(fd);
        if libc::ioctl(socket.as_raw_fd(), SIOCGIWESSID as _, &mut request) < 0 {
            return None;
        }
        usize::from(request.essid.length).min(ESSID_MAX)
    };
    let name = String::from_utf8_lossy(&buffer[..length])
        .trim_end_matches('\0')
        .to_owned();
    (!name.is_empty()).then_some(name)
}

/// NetworkManager on the system bus, for the Wi-Fi name the driver does not
/// give. The connection is made the first time it is needed and kept.
#[derive(Default)]
struct NetworkManager {
    bus: Option<zbus::Connection>,
}

impl NetworkManager {
    /// The name of the network `iface` is connected to (its device's active
    /// access point), or None.
    fn ssid(&mut self, iface: &str) -> Option<String> {
        zbus::block_on(async {
            if self.bus.is_none() {
                self.bus = zbus::Connection::system().await.ok();
            }
            let bus = self.bus.as_ref()?;
            let reply = bus
                .call_method(
                    Some(NM),
                    "/org/freedesktop/NetworkManager",
                    Some(NM),
                    "GetDeviceByIpIface",
                    &(iface,),
                )
                .await
                .ok()?;
            let device: OwnedObjectPath = reply.body().deserialize().ok()?;
            let point: OwnedObjectPath = property(
                bus,
                &device,
                "org.freedesktop.NetworkManager.Device.Wireless",
                "ActiveAccessPoint",
            )
            .await?;
            if point.as_str() == "/" {
                return None;
            }
            let ssid: Vec<u8> = property(
                bus,
                &point,
                "org.freedesktop.NetworkManager.AccessPoint",
                "Ssid",
            )
            .await?;
            let name = String::from_utf8_lossy(&ssid).into_owned();
            (!name.is_empty()).then_some(name)
        })
    }
}

/// One property of one of NetworkManager's objects.
async fn property<T: TryFrom<OwnedVariant>>(
    bus: &zbus::Connection,
    path: &OwnedObjectPath,
    interface: &str,
    name: &str,
) -> Option<T> {
    let reply = bus
        .call_method(
            Some(NM),
            path.as_str(),
            Some("org.freedesktop.DBus.Properties"),
            "Get",
            &(interface, name),
        )
        .await
        .ok()?;
    let value: OwnedVariant = reply.body().deserialize().ok()?;
    T::try_from(value).ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    const ROUTE: &str =
        "Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT
wlan0\t00000000\t0100A8C0\t0003\t0\t0\t600\t00000000\t0\t0\t0
enp11s0\t00000000\t0100A8C0\t0003\t0\t0\t100\t00000000\t0\t0\t0
enp11s0\t0000A8C0\t00000000\t0001\t0\t0\t100\t00FFFFFF\t0\t0\t0
";

    #[test]
    fn the_ipv4_default_route_with_the_lowest_metric_wins() {
        assert_eq!(default_v4(ROUTE).as_deref(), Some("enp11s0"));
    }

    #[test]
    fn a_route_that_only_refuses_or_is_down_is_no_way_out() {
        let table =
            "Iface\tDestination\tGateway\tFlags\tRefCnt\tUse\tMetric\tMask\tMTU\tWindow\tIRTT
lo\t00000000\t00000000\t0201\t0\t0\t0\t00000000\t0\t0\t0
eth0\t00000000\t0100A8C0\t0002\t0\t0\t100\t00000000\t0\t0\t0
eth0\t0000A8C0\t00000000\t0001\t0\t0\t100\t00FFFFFF\t0\t0\t0
";
        assert_eq!(default_v4(table), None);
        assert_eq!(default_v4(""), None);
    }

    #[test]
    fn of_two_equal_metrics_the_first_listed_wins() {
        let table = "header
tun0\t00000000\t00000000\t0001\t0\t0\t50\t00000000\t0\t0\t0
eth0\t00000000\t0100A8C0\t0003\t0\t0\t50\t00000000\t0\t0\t0
";
        assert_eq!(default_v4(table).as_deref(), Some("tun0"));
    }

    const V6: &str = "00000000000000000000000000000000 00 00000000000000000000000000000000 00 00000000000000000000000000000000 ffffffff 00000001 00000000 00200200       lo
20010db8000000000000000000000000 40 00000000000000000000000000000000 00 00000000000000000000000000000000 00000100 00000001 00000000 00000001  enp11s0
00000000000000000000000000000000 00 00000000000000000000000000000000 00 fe800000000000001236aafffe6f37e7 00000064 00000011 00000000 00000003  enp11s0
";

    #[test]
    fn the_ipv6_default_route_skips_the_refusing_one_on_lo() {
        assert_eq!(default_v6(V6).as_deref(), Some("enp11s0"));
        assert_eq!(default_v6(V6.lines().next().unwrap()), None);
    }

    const INET6: &str = "00000000000000000000000000000001 01 80 10 80       lo
fe8000000000000012004641a15de6bb 02 40 20 80  enp11s0
20010db8000000000000000000000001 02 40 00 a0  enp11s0
20010db8000000000000000000000002 02 40 00 00  enp11s0
";

    #[test]
    fn a_global_ipv6_address_that_is_not_being_retired() {
        assert_eq!(
            global_v6(INET6, "enp11s0"),
            Some("2001:db8::2".parse().unwrap())
        );
        assert_eq!(global_v6(INET6, "wlan0"), None);
    }

    #[test]
    fn the_line_for_the_bar_says_offline_or_what_it_found() {
        assert_eq!(
            Status::default().to_json(),
            json!({"event": "status", "online": false})
        );
        let wifi = Status {
            iface: "wlan0".into(),
            ip: "".into(),
            wireless: true,
            ssid: "Café: Guest".into(),
        };
        assert_eq!(
            wifi.to_json(),
            json!({"event": "status", "online": true, "iface": "wlan0", "ip": "", "wireless": true, "ssid": "Café: Guest"})
        );
    }

    #[test]
    fn a_look_reads_the_route_the_address_and_whether_it_is_wireless() {
        let root = tempfile::tempdir().unwrap();
        let put = |path: &str, text: &str| {
            let file = root.path().join(path);
            fs::create_dir_all(file.parent().unwrap()).unwrap();
            fs::write(file, text).unwrap();
        };
        // An interface no machine has, so the IPv4 address (asked of the
        // kernel) is none, and the IPv6 one comes from the file.
        put(
            "proc/net/route",
            "header\nskuatest0\t00000000\t0100A8C0\t0003\t0\t0\t100\t00000000\t0\t0\t0\n",
        );
        put(
            "proc/net/if_inet6",
            "20010db8000000000000000000000007 09 40 00 00 skuatest0\n",
        );
        let mut nm = NetworkManager::default();
        let wired = look(root.path(), &mut nm);
        assert_eq!(
            wired,
            Status {
                iface: "skuatest0".into(),
                ip: "2001:db8::7".into(),
                wireless: false,
                ssid: "".into()
            }
        );

        fs::create_dir_all(root.path().join("sys/class/net/skuatest0/wireless")).unwrap();
        let wireless = look(root.path(), &mut nm);
        // No driver and no NetworkManager device by that name: the name of
        // the interface, as the script showed.
        assert_eq!(
            wireless,
            Status {
                iface: "skuatest0".into(),
                ip: "2001:db8::7".into(),
                wireless: true,
                ssid: "skuatest0".into()
            }
        );

        put("proc/net/route", "header\n");
        assert_eq!(look(root.path(), &mut nm), Status::default());
    }
}
