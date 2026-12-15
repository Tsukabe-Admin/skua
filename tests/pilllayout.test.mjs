import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "../singletons/pilllayout.js"), "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "");
const mod = new Function(src + "\nreturn { validId, insertAfter, park, withParked, hiddenWithParked, adopt };")();

const sides = ["left", "center", "right"];
const known = ["launcher", "clock", "weather", "network", "ascii", "tray"];
// What the bar works with once the ids it has no pill for are taken out.
const without = (layout, parked) => {
    const gone = parked.map((p) => p.id);
    const out = {};
    for (const side of sides)
        out[side] = (layout[side] || []).filter((id) => !gone.includes(id));
    return out;
};

test("a plugin's folder name: lower-case letters, digits and hyphens, a letter first, 32 at most", () => {
    for (const id of ["hello", "status", "my-plugin2", "a", "a".repeat(32)])
        assert.equal(mod.validId(id), true, id);
    for (const id of ["", "Hello", "2fast", "-x", "my_plugin", "a b", "../up", "a/b", ".git", "a".repeat(33), null, undefined, 7, {}])
        assert.equal(mod.validId(id), false, String(id));
});

test("a plugin's pill starts after the network pill, or at the end when that pill is not there", () => {
    assert.deepEqual(mod.insertAfter(["poke", "network", "ascii"], "network", ["status", "hello"]), ["poke", "network", "status", "hello", "ascii"]);
    assert.deepEqual(mod.insertAfter(["poke", "ascii"], "network", ["hello"]), ["poke", "ascii", "hello"]);
    const list = ["network"];
    mod.insertAfter(list, "network", ["hello"]);
    assert.deepEqual(list, ["network"], "the list it was given is left alone");
});

test("an unknown id written back to bar.json stands where it stood", () => {
    const stored = {
        left: ["launcher", "hello"],
        center: ["clock", "ghost", "weather"],
        right: ["network", "hello2", "status", "ascii", "tray"]
    };
    const parked = mod.park(stored, ["status", "lost"], known, sides);
    assert.deepEqual(parked.map((p) => p.id), ["hello", "ghost", "hello2", "status", "lost"]);
    assert.deepEqual(mod.withParked(without(stored, parked), parked, sides), stored);
    assert.deepEqual(mod.hiddenWithParked(["tray"], parked), ["tray", "status", "lost"]);
});

test("park leaves out what the bar knows, what is no id, and a second mention", () => {
    const parked = mod.park({ left: ["launcher", "Bad_Name", 5, "hello", "hello"], right: ["hello", null] }, ["clock", "../x"], known, sides);
    assert.deepEqual(parked, [{ id: "hello", side: "left", before: [], hidden: false }]);
    assert.deepEqual(mod.park(null, "nonsense", known, sides), []);
    assert.deepEqual(mod.park({ left: "launcher" }, null, known, sides), []);
});

test("a parked id follows the pill it stood in front of when the owner reorders the group", () => {
    const parked = mod.park({ right: ["network", "hello", "ascii", "tray"] }, [], known, sides);
    // ascii was dragged to the end: hello goes with it.
    assert.deepEqual(mod.withParked({ left: [], center: [], right: ["network", "tray", "ascii"] }, parked, sides).right,
        ["network", "tray", "hello", "ascii"]);
    // ascii was moved to another group: the next one that followed it is the anchor.
    assert.deepEqual(mod.withParked({ left: ["ascii"], center: [], right: ["network", "tray"] }, parked, sides).right,
        ["network", "hello", "tray"]);
    // Nothing that followed it is left in the group: the end.
    assert.deepEqual(mod.withParked({ left: ["ascii", "tray"], center: [], right: ["network"] }, parked, sides).right,
        ["network", "hello"]);
});

test("a plugin that arrives takes its place back, switched off if it was", () => {
    const stored = { left: ["launcher"], center: ["clock"], right: ["network", "hello", "status", "ascii"] };
    const parked = mod.park(stored, ["status", "ghost"], known, sides);
    const got = mod.adopt(without(stored, parked), ["clock"], parked, known.concat(["hello", "status"]), sides);
    assert.deepEqual(got.layout.right, ["network", "hello", "status", "ascii"]);
    assert.deepEqual(got.hidden, ["clock", "status"]);
    assert.deepEqual(got.parked.map((p) => p.id), ["ghost"], "what did not arrive stays parked");
});

test("one of two parked neighbours arrives: the other keeps its place for later", () => {
    const stored = { left: [], center: [], right: ["network", "hello", "status", "ascii"] };
    const parked = mod.park(stored, [], known, sides);
    const first = mod.adopt(without(stored, parked), [], parked, known.concat(["status"]), sides);
    assert.deepEqual(first.layout.right, ["network", "status", "ascii"]);
    assert.deepEqual(mod.withParked(first.layout, first.parked, sides).right, ["network", "hello", "status", "ascii"]);
    const second = mod.adopt(first.layout, first.hidden, first.parked, known.concat(["status", "hello"]), sides);
    assert.deepEqual(second.layout.right, ["network", "hello", "status", "ascii"]);
    assert.deepEqual(second.parked, []);
});

test("an id that was only in the hidden list comes back switched off, with no place yet", () => {
    const parked = mod.park({ right: ["network"] }, ["hello"], known, sides);
    const got = mod.adopt({ left: [], center: [], right: ["network"] }, [], parked, known.concat(["hello"]), sides);
    assert.deepEqual(got.layout, { left: [], center: [], right: ["network"] });
    assert.deepEqual(got.hidden, ["hello"]);
    assert.deepEqual(got.parked, []);
});

test("nothing is changed in place", () => {
    const layout = { left: ["launcher"], center: [], right: ["network", "ascii"] };
    const hidden = ["launcher"];
    const parked = [{ id: "hello", side: "right", before: ["ascii"], hidden: true }];
    const snapshot = JSON.stringify([layout, hidden, parked]);
    mod.withParked(layout, parked, sides);
    mod.hiddenWithParked(hidden, parked);
    mod.adopt(layout, hidden, parked, known.concat(["hello"]), sides);
    assert.equal(JSON.stringify([layout, hidden, parked]), snapshot);
});
