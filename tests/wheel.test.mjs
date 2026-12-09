// Wheel and touchpad steps (singletons/wheel.js). Run with: node --test tests/
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const source = readFileSync(new URL("../singletons/wheel.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const { fresh, take } = new Function(`${source}\nreturn { fresh, take };`)();

// Qt.ScrollPhase.
const NONE = 0, BEGIN = 1, UPDATE = 2, END = 3;

// Feeds [dy, phase] events 10 ms apart; returns every step made, in order.
function steps(events, limit = 0, start = 1000) {
    let state = fresh();
    const out = [];
    events.forEach(([dy, phase], i) => {
        const taken = take(state, dy, phase, start + 10 * i, limit);
        state = taken.state;
        for (let s = 0; s < Math.abs(taken.steps); s++)
            out.push(Math.sign(taken.steps));
    });
    return out;
}

// A touchpad swipe as Qt Wayland sends it: an empty ScrollBegin, the updates,
// an empty ScrollEnd.
function swipe(dy, count) {
    return [[0, BEGIN], ...Array(count).fill([dy, UPDATE]), [0, END]];
}

test("a mouse notch is one step each way", () => {
    assert.deepEqual(steps([[120, NONE]]), [1]);
    assert.deepEqual(steps([[-120, NONE]]), [-1]);
    assert.deepEqual(steps([[120, NONE], [120, NONE], [-120, NONE]]), [1, 1, -1]);
});

test("empty and sideways events are never a step", () => {
    assert.deepEqual(steps([[0, BEGIN], [0, END]]), []);
    assert.deepEqual(steps([[0, NONE], [0, NONE]]), []);
});

test("a high-resolution notch sent in parts is one step", () => {
    assert.deepEqual(steps(Array(8).fill([15, NONE])), [1]);
    assert.deepEqual(steps(Array(8).fill([-15, NONE])), [-1]);
});

test("a swipe up steps up, without a step down from its empty first event", () => {
    assert.deepEqual(steps(swipe(24, 5)), [1]);
    assert.deepEqual(steps(swipe(-24, 5)), [-1]);
});

test("a swipe that stops short of 120 units makes no step", () => {
    assert.deepEqual(steps(swipe(24, 4)), []);
});

test("without a limit a long swipe steps once per 120 units", () => {
    assert.deepEqual(steps(swipe(24, 25)), [1, 1, 1, 1, 1]);
});

test("with a limit of one a long swipe steps once, and the next swipe again", () => {
    assert.deepEqual(steps(swipe(24, 25), 1), [1]);
    assert.deepEqual(steps([...swipe(24, 25), ...swipe(-24, 25)], 1), [1, -1]);
});

test("a limit does not hold back a mouse wheel", () => {
    assert.deepEqual(steps([[120, NONE], [120, NONE], [120, NONE]], 1), [1, 1, 1]);
});

test("units left over are dropped when the direction turns", () => {
    // 100 up then 30 down: neither adds up to a notch on its own.
    assert.deepEqual(steps([[100, NONE], [-30, NONE]]), []);
    assert.deepEqual(steps([[100, NONE], [-120, NONE]]), [-1]);
});

test("units left over are dropped after a pause", () => {
    let state = fresh();
    state = take(state, 100, NONE, 1000, 0).state;
    assert.equal(take(state, 30, NONE, 1100, 0).steps, 1);
    assert.equal(take(state, 30, NONE, 2000, 0).steps, 0);
});
