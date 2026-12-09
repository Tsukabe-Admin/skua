// The keyboard pill's short layout names (singletons/keyboard.js). Run with: node --test tests/
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const source = readFileSync(new URL("../singletons/keyboard.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const { abbreviate } = new Function(`${source}\nreturn { abbreviate };`)();

test("English layouts are named by their country or variant", () => {
    assert.equal(abbreviate("English (US)"), "US");
    assert.equal(abbreviate("English (UK)"), "UK");
    assert.equal(abbreviate("English (UK, extended, Windows)"), "UK");
    assert.equal(abbreviate("English (Dvorak)"), "DV");
    assert.equal(abbreviate("English (Colemak)"), "CM");
    assert.equal(abbreviate("English"), "US");
});

test("another language on a US keyboard is named by its language", () => {
    assert.equal(abbreviate("German (US)"), "DE");
    assert.equal(abbreviate("French (US)"), "FR");
    assert.equal(abbreviate("Russian (US, phonetic)"), "RU");
    assert.notEqual(abbreviate("German (US)"), abbreviate("English (US)"));
});

test("a short variant code is not taken for the layout's name", () => {
    assert.equal(abbreviate("Russian (DOS)"), "RU");
    assert.equal(abbreviate("Hebrew (lyx)"), "IL");
    assert.equal(abbreviate("Italian (IBM 142)"), "IT");
    assert.equal(abbreviate("Czech (UCW, only accented letters)"), "CZ");
});

test("countries, keyboard variants and Latin American Spanish keep their names", () => {
    assert.equal(abbreviate("Portuguese (Brazil)"), "BR");
    assert.equal(abbreviate("French (Canada)"), "CA");
    assert.equal(abbreviate("German (Dvorak)"), "DV");
    assert.equal(abbreviate("Spanish (Latin American)"), "LA");
});

test("Latin script is not Latin American", () => {
    assert.notEqual(abbreviate("Serbian (Latin)"), "LA");
    assert.notEqual(abbreviate("Kazakh (Latin)"), "LA");
});

test("plain names and empty input", () => {
    assert.equal(abbreviate("German"), "DE");
    assert.equal(abbreviate("Japanese"), "JP");
    assert.equal(abbreviate(""), "");
    assert.equal(abbreviate(null), "");
});
