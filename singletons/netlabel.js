.pragma library

// What the network pill shows (singletons/NetStatus.qml), from what
// skua-helper's network job reports (tools/skua-helper/src/network.rs):
// { online, iface, ip, wireless, ssid }. The same words and glyphs as
// scripts/network-status.sh, which the bar runs instead when the helper is
// not installed. `ipShown`: the address is shown (the mask file exists).
// Returns { text, cls }; `cls` is the script's "class".
function label(status, ipShown) {
    if (!status || !status.online || !status.iface)
        return { text: "\u{F092E}  Offline", cls: "disconnected" };
    var ip = status.ip ? String(status.ip) : "No IP";
    if (status.wireless) {
        var ssid = status.ssid ? String(status.ssid) : String(status.iface);
        return ipShown
            ? { text: "\u{F0928}  " + ssid + " (" + ip + ")", cls: "wifi" }
            : { text: "\u{F0928}  " + ssid, cls: "wifi privacy" };
    }
    return ipShown
        ? { text: "\u{F0200}  " + ip, cls: "ethernet" }
        : { text: "\u{F0200}  \u2022 \u2022 \u2022 \u2022 \u2022 \u2022", cls: "ethernet privacy" };
}
