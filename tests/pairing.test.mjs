// The Bluetooth pairing queue (singletons/pairing.js). Run with: node --test tests/
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const source = readFileSync(new URL("../singletons/pairing.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const { added, withdrawn } = new Function(`${source}\nreturn { added, withdrawn };`)();

const KEYBOARD = "/org/bluez/hci0/dev_AA_AA_AA_AA_AA_AA";
const HEADSET = "/org/bluez/hci0/dev_BB_BB_BB_BB_BB_BB";

const request = (id, kind, device) => ({ id, kind, device, code: "", entered: -1, screenName: null });
const code = (kind, device, digits, entered) => ({ id: undefined, kind, device, code: digits, entered, screenName: null });

test("a question that comes while a code is on screen waits behind it", () => {
    const shown = code("show-passkey", KEYBOARD, "123456", 0);
    const asked = request(7, "service", HEADSET);
    assert.deepEqual(added([shown], asked), [shown, asked]);
});

test("a code that comes while a question is on screen waits behind it", () => {
    const asked = request(7, "pin", HEADSET);
    const shown = code("show-pin", KEYBOARD, "0000", -1);
    assert.deepEqual(added([asked], shown), [asked, shown]);
});

test("a code shown again takes the old one's place and screen", () => {
    const first = Object.assign(code("show-passkey", KEYBOARD, "123456", 0), { screenName: "DP-1" });
    const asked = request(7, "service", HEADSET);
    const again = code("show-passkey", KEYBOARD, "123456", 3);
    const queue = added([first, asked], again);
    assert.equal(queue.length, 2);
    assert.equal(queue[0].entered, 3);
    assert.equal(queue[0].screenName, "DP-1");
    assert.equal(queue[1], asked);
    // The entry is a new object, so whatever shows it sees the change.
    assert.notEqual(queue[0], first);
});

test("a code for another device, or of another kind, is a new entry", () => {
    const shown = code("show-passkey", KEYBOARD, "123456", 0);
    assert.equal(added([shown], code("show-passkey", HEADSET, "654321", 0)).length, 2);
    assert.equal(added([shown], code("show-pin", KEYBOARD, "0000", -1)).length, 2);
});

test("a question never takes the place of another, even for the same device", () => {
    const first = request(7, "confirm", HEADSET);
    const second = request(8, "confirm", HEADSET);
    assert.deepEqual(added([first], second), [first, second]);
});

test("a withdrawn question leaves, and only that one", () => {
    const shown = code("show-passkey", KEYBOARD, "123456", 2);
    const first = request(7, "service", HEADSET);
    const second = request(8, "authorize", KEYBOARD);
    assert.deepEqual(withdrawn([shown, first, second], [7]), [shown, second]);
    assert.deepEqual(withdrawn([first, shown], [8]), [first, shown]);
    assert.deepEqual(withdrawn([shown, first], []), [shown, first]);
});

test("a withdrawal without ids (an older helper) takes every question and no code", () => {
    const shown = code("show-pin", KEYBOARD, "0000", -1);
    const first = request(7, "service", HEADSET);
    const second = request(8, "pin", KEYBOARD);
    assert.deepEqual(withdrawn([first, shown, second], null), [shown]);
});
