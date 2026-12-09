// Lists that hold still under the pointer (singletons/listorder.js). Run with: node --test tests/
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const source = readFileSync(new URL("../singletons/listorder.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const { held, same } = new Function(`${source}\nreturn { held, same };`)();

const a = { name: "a" }, b = { name: "b" }, c = { name: "c" }, d = { name: "d" };

test("a re-sort keeps the shown order", () => {
    assert.deepEqual(held([a, b, c], [c, a, b]), [a, b, c]);
});

test("a new item joins at the end, not where the sort puts it", () => {
    assert.deepEqual(held([b, c], [a, b, c]), [b, c, a]);
    assert.deepEqual(held([b, c], [d, a, b, c]), [b, c, d, a]);
});

test("an item that left drops out", () => {
    assert.deepEqual(held([a, b, c], [c, a]), [a, c]);
});

test("nothing shown yet takes the live order", () => {
    assert.deepEqual(held([], [c, a, b]), [c, a, b]);
});

test("items are told apart by identity, not by contents", () => {
    const twin = { name: "a" };
    assert.deepEqual(held([a], [twin]), [twin]);
});

test("same compares items and order", () => {
    assert.equal(same([a, b], [a, b]), true);
    assert.equal(same([a, b], [b, a]), false);
    assert.equal(same([a], [a, b]), false);
    assert.equal(same([], []), true);
});
