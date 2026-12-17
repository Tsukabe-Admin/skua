// What the network pill shows from skua-helper's network job (singletons/netlabel.js): the same as
// scripts/network-status.sh printed. Run with: node --test tests/
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "../singletons/netlabel.js"), "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "");
const { label } = new Function(src + "\nreturn { label };")();

// The script's own words, glyphs and classes, taken from it so that the two cannot drift apart.
const script = readFileSync(join(here, "../scripts/network-status.sh"), "utf8");

test("offline, or a job that has said nothing yet", () => {
    for (const status of [null, { online: false }, { online: true, iface: "" }])
        assert.deepEqual(label(status, true), { text: "\u{F092E}  Offline", cls: "disconnected" });
    assert.ok(script.includes('"text": "\u{F092E}  Offline"') && script.includes('"class": "disconnected"'));
});

test("wired: the address only when it is shown", () => {
    const wired = { online: true, iface: "enp11s0", ip: "192.168.0.139", wireless: false, ssid: "" };
    assert.deepEqual(label(wired, true), { text: "\u{F0200}  192.168.0.139", cls: "ethernet" });
    assert.deepEqual(label(wired, false), { text: "\u{F0200}  • • • • • •", cls: "ethernet privacy" });
    assert.ok(script.includes('TEXT="\u{F0200}  ${IP}"') && script.includes('TEXT="\u{F0200}  • • • • • •"'));
});

test("Wi-Fi: the network's name, with the address when it is shown", () => {
    const wifi = { online: true, iface: "wlan0", ip: "10.0.0.5", wireless: true, ssid: "Café: Guest" };
    assert.deepEqual(label(wifi, true), { text: "\u{F0928}  Café: Guest (10.0.0.5)", cls: "wifi" });
    assert.deepEqual(label(wifi, false), { text: "\u{F0928}  Café: Guest", cls: "wifi privacy" });
    assert.ok(script.includes('TEXT="\u{F0928}  ${SSID} (${IP})"') && script.includes('TEXT="\u{F0928}  ${SSID}"'));
    assert.ok(script.includes('CLASS="wifi privacy"') && script.includes('CLASS="ethernet privacy"'));
});

test("no address yet, and no name for the network", () => {
    assert.deepEqual(label({ online: true, iface: "eth0", ip: "", wireless: false }, true), { text: "\u{F0200}  No IP", cls: "ethernet" });
    assert.deepEqual(label({ online: true, iface: "wlan0", ip: "", wireless: true, ssid: "" }, true),
        { text: "\u{F0928}  wlan0 (No IP)", cls: "wifi" });
    assert.ok(script.includes('IP="No IP"') && script.includes('SSID="$IFACE"'));
});
