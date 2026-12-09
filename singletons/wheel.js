.pragma library

// Whole steps from wheel and touchpad scrolling, for WheelArea.qml.
//
// Qt gives angleDelta in eighths of a degree: one mouse notch is 120. A
// high-resolution wheel sends that notch in parts (8 events of 15, say), and a
// touchpad sends 12 per pixel the fingers move, inside a swipe that Qt opens
// with a ScrollBegin event of 0 and closes with a ScrollEnd event of 0. So:
// one step per 120 units in the direction they add up to; an event of 0 (the
// start or end of a swipe, or a purely sideways one) is never a step; what is
// left over is dropped when the direction turns, when a swipe begins or ends,
// and after a pause.

const UNITS = 120;
const PAUSE_MS = 400;

// Qt.ScrollPhase.
const NO_PHASE = 0;
const BEGIN = 1;
const END = 3;

function fresh() {
    return { rest: 0, at: 0, spent: 0 };
}

// state: what the last call returned in `state` (fresh() before the first).
// dy: angleDelta.y, phase: the event's Qt.ScrollPhase, now: Date.now().
// limit: the most steps one swipe may make, 0 for no limit. A mouse wheel has
// no swipes: each of its events may step again.
// Returns { steps, state }: steps > 0 is up (away from the user).
function take(state, dy, phase, now, limit) {
    let rest = state.rest;
    let spent = state.spent;
    if (phase === BEGIN || phase === END || now - state.at > PAUSE_MS) {
        rest = 0;
        spent = 0;
    } else if (phase === NO_PHASE) {
        spent = 0;
    }
    if (dy !== 0 && rest !== 0 && (rest > 0) !== (dy > 0))
        rest = 0;
    const total = rest + dy;
    let steps = Math.trunc(total / UNITS);
    rest = total - steps * UNITS;
    if (limit > 0) {
        const room = Math.max(0, limit - spent);
        if (Math.abs(steps) > room)
            steps = Math.sign(steps) * room;
        spent += Math.abs(steps);
        if (spent >= limit)
            rest = 0;
    }
    return { steps: steps, state: { rest: rest, at: now, spent: spent } };
}
