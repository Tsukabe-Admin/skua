pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "pairing.js" as Pairing

// Skua's Bluetooth pairing agent. A pairing can need a person: a PIN or a
// passkey to type, a number to compare with the one on the device, "may this
// device pair or connect?". BlueZ puts those questions to a pairing agent, and
// Quickshell has none, so the bar runs `skua-helper bluetooth` (tools/skua-helper;
// the lines it writes are described at the top of src/bluetooth.rs). It
// registers with BlueZ as the default agent and passes each question here as one
// line of JSON. BluetoothPrompt shows it, and the answer goes back the same way.
//
// Without skua-helper, only devices that pair without a code can be paired from
// the bar: BlueZ then has nobody to ask.
Singleton {
    id: root

    readonly property bool installed: helper.installed
    // The helper was built from older sources than this copy of the bar.
    readonly property bool outdated: helper.outdated
    // Registered with BlueZ: its questions come to the bar.
    property bool active: false
    // Every question BlueZ has put that is not answered yet, and every code
    // still to be typed on a device, oldest first (pairing.js):
    //   { id, kind, device, address, code, entered, uuid, screenName }
    // kind "pin" or "passkey": type an answer. "confirm", "authorize" or
    // "service": yes or no. "show-pin" or "show-passkey": type this code on the
    // device itself; nothing to answer, and no id. screenName is null until it
    // comes on screen.
    property var queue: []
    // The one on screen, or null: the oldest. One that comes later waits
    // behind it rather than replacing it: a question replaced would never be
    // answered, a code replaced would not come back, and the card would change
    // under a click meant for the one before.
    property var prompt: null

    // Every change to the queue goes through here. The card changes only when
    // the front entry does: a code behind it that is shown again must not
    // empty a PIN being typed on it.
    function setQueue(list) {
        let front = list.length > 0 ? list[0] : null;
        // One that waited comes up on the screen that has the focus now.
        if (front !== null && front.screenName === null) {
            front = Object.assign({}, front, { screenName: Popups.focusedScreenName() });
            list = [front].concat(list.slice(1));
        }
        root.queue = list;
        if (root.prompt !== front)
            root.prompt = front;
    }

    function deviceFor(p) {
        if (!p)
            return null;
        const list = Bluetooth.devices.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].dbusPath === p.device)
                return list[i];
        }
        return null;
    }

    function nameOf(p) {
        const device = root.deviceFor(p);
        return device ? BluetoothDevices.label(device) : (p ? p.address : "");
    }

    // Answers the question on screen: the PIN or passkey typed, or true for yes.
    function answer(value) {
        const p = root.prompt;
        if (!p || p.id === undefined)
            return;
        const reply = { id: p.id };
        if (p.kind === "pin")
            reply.pin = String(value);
        else if (p.kind === "passkey")
            reply.passkey = Number(value);
        else
            reply.accept = value === true;
        root.setQueue(root.queue.filter((q) => q !== p));
        helper.send(reply);
    }

    // Closes the prompt on screen without a yes. A question is refused (an
    // answer without a value), a code on screen is withdrawn, and a pairing the
    // card started ends too, so its row goes back to "Pair" rather than
    // "Couldn't pair". The next one waiting comes up.
    function dismiss() {
        const p = root.prompt;
        if (!p)
            return;
        root.setQueue(root.queue.filter((q) => q !== p));
        console.info("Bluetooth: the question (" + p.kind + ") for " + p.address + " was closed here");
        if (p.id !== undefined)
            helper.send({ id: p.id });
        const device = root.deviceFor(p);
        if (device)
            BluetoothDevices.cancelPair(device);
    }

    // What BlueZ asks goes to the log, by kind and device and never with the
    // code or the answer: when a pairing fails, the log is all there is to tell
    // whether a question ever arrived and who ended it.
    function handle(message) {
        if (message.event === "ready") {
            root.active = true;
            console.info("Bluetooth: registered with BlueZ as the pairing agent");
        } else if (message.event === "waiting") {
            root.active = false;
            root.setQueue([]);
            console.info("Bluetooth: BlueZ is not running; no pairing agent until it is");
        } else if (message.event === "request") {
            root.open(message, message.kind);
        } else if (message.event === "show") {
            root.open(message, "show-" + message.kind);
        } else if (message.event === "cancel") {
            // BlueZ withdraws the request it is waiting on, never a code, and
            // the helper says which by id; one older than 0.1.5 does not, and
            // every request goes (pairing.js). A list reaches here as a Qt
            // sequence (see HelperJob), so it is copied into an array.
            const ids = message.ids ? Array.from(message.ids) : null;
            const left = Pairing.withdrawn(root.queue, ids);
            for (const p of root.queue) {
                if (!left.includes(p))
                    console.info("Bluetooth: BlueZ withdrew its question (" + p.kind + ") for " + p.address);
            }
            root.setQueue(left);
        } else if (message.event === "error") {
            console.warn("skua-helper bluetooth:", message.message);
        }
    }

    // A new question or code waits behind the one on screen. A code shown
    // again (a key was typed on the device) takes the place of the old one.
    function open(message, kind) {
        const next = Pairing.added(root.queue, {
            id: message.id,
            kind: kind,
            device: String(message.device || ""),
            address: String(message.address || ""),
            code: String(message.code || ""),
            entered: typeof message.entered === "number" ? message.entered : -1,
            uuid: String(message.uuid || ""),
            screenName: null
        });
        if (next.length > root.queue.length)
            console.info("Bluetooth: BlueZ asks (" + kind + ") for " + String(message.address || "")
                + (root.queue.length > 0 ? ", behind the one on screen" : ""));
        root.setQueue(next);
    }

    // A code closes when its device has paired or the card's pairing has
    // failed, also when BlueZ does not say so, and one waiting behind the card
    // too, so it does not come up after it is of no use.
    Timer {
        interval: 500
        repeat: true
        running: root.queue.some((p) => Pairing.isCode(p))
        onTriggered: {
            const left = root.queue.filter((p) => {
                if (!Pairing.isCode(p))
                    return true;
                const device = root.deviceFor(p);
                return !(device && (device.paired || BluetoothDevices.stateOf(device) === "failed"));
            });
            if (left.length < root.queue.length)
                root.setQueue(left);
        }
    }

    HelperJob {
        id: helper
        name: "bluetooth"
        onReceived: (message) => root.handle(message)
        onStopped: {
            root.active = false;
            root.setQueue([]);
        }
    }
}
