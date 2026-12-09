.pragma library

// The Bluetooth pairing questions and codes BluetoothAgent keeps, oldest first.
// The oldest is on screen; one that comes later waits behind it rather than
// replacing it.
//
// An entry is { id, kind, device, address, code, entered, uuid, screenName }.
// A request (kind "pin", "passkey", "confirm", "authorize" or "service") has an
// id and waits for an answer. A code to type on the device itself (kind
// "show-pin" or "show-passkey") has none: it stays until its device has paired,
// its pairing has failed, or it is closed.

function isCode(entry) {
    return entry.kind.indexOf("show-") === 0;
}

// The queue with `entry` at the end. A code shown again for its device (a key
// was typed on the device, or the pairing started over) takes the place of the
// one it replaces, and keeps the screen that one is on.
function added(queue, entry) {
    if (isCode(entry)) {
        const i = queue.findIndex((p) => p.kind === entry.kind && p.device === entry.device);
        if (i >= 0) {
            const out = queue.slice();
            out[i] = Object.assign({}, entry, { screenName: queue[i].screenName });
            return out;
        }
    }
    return queue.concat([entry]);
}

// The queue without the requests BlueZ withdrew: those whose id is in `ids`,
// or, when `ids` is null (a helper older than 0.1.5 does not say which), every
// request: BlueZ puts one question at a time, so that is the one. A code stays:
// the helper tells BlueZ at once that it is shown, so BlueZ has none to withdraw.
function withdrawn(queue, ids) {
    return queue.filter((p) => isCode(p) || (ids !== null && !ids.includes(p.id)));
}
