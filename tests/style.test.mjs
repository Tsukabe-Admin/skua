import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const load = (file, names) => new Function(
    readFileSync(join(here, "..", file), "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "")
    + "\nreturn { " + names + " };"
)();
const looks = load("singletons/looks.js",
    "LOOKS, normalizeLook, nextLook, normalizeLookOptions, STYLES, DEFAULT_STYLE, STYLE_META, normalizeStyle, nextStyle, overColor, readableOn, barDetailInk, styleTokens, contrastRatio");
const sync = load("singletons/themesync.js", "presetRoles, colorFile, paletteOf");
const presets = JSON.parse(readFileSync(join(here, "../themes/presets.json"), "utf8"));

// Skua's own colours with no palette file (Theme.qml's fallbacks), then every preset.
const palettes = [{ name: "Skua default", card: "#050F16", ink: "#EDEDED", muted: "#B0BEC5", dim: "#546E7A", accent: "#2979FF" }]
    .concat(presets.map((p) => Object.assign({ name: p.name }, sync.paletteOf(sync.colorFile(sync.presetRoles(p))))));

test("normalizeStyle defaults anything unknown to skua and accepts tiira", () => {
    assert.equal(looks.DEFAULT_STYLE, "skua");
    assert.deepEqual(looks.STYLES, ["skua", "tiira"]);
    for (const bad of [undefined, null, "", 42, {}, "frame", "pills", "tiira os"])
        assert.equal(looks.normalizeStyle(bad), "skua");
    assert.equal(looks.normalizeStyle("tiira"), "tiira");
    assert.equal(looks.normalizeStyle(" TIIRA "), "tiira");
    for (const id of looks.STYLES)
        assert.equal(looks.STYLE_META[id].id, id);
});

test("the style is its own choice: it cycles by itself and is not a look", () => {
    assert.equal(looks.nextStyle("skua"), "tiira");
    assert.equal(looks.nextStyle("tiira"), "skua");
    assert.equal(looks.nextStyle("bogus"), "tiira");
    assert.deepEqual(looks.LOOKS, ["pills", "frame"]);
    assert.equal(looks.nextLook("frame"), "pills");
    assert.equal(looks.normalizeLook("tiira"), "pills");
});

test("a bar.json written before styles existed keeps its look and options and gets skua", () => {
    const saved = {
        look: "frame",
        lookOptions: { frameThickness: 8, innerRounding: 16, surfaceFinish: "solid", motionProfile: "expressive", frameDepth: "medium" }
    };
    assert.equal(looks.normalizeLook(saved.look), "frame");
    assert.deepEqual(looks.normalizeLookOptions(saved.lookOptions), saved.lookOptions);
    assert.equal(looks.normalizeStyle(saved.style), "skua");
    // A style is not a Frame option: the options keep their five keys.
    assert.deepEqual(Object.keys(looks.normalizeLookOptions(Object.assign({ style: "tiira" }, saved.lookOptions))).sort(),
        ["frameDepth", "frameThickness", "innerRounding", "motionProfile", "surfaceFinish"]);
});

test("overColor mixes two colours and readableOn only changes a colour that does not read", () => {
    assert.equal(looks.overColor("#000000", "#ffffff", 0), "#000000");
    assert.equal(looks.overColor("#000000", "#ffffff", 1), "#ffffff");
    assert.equal(looks.overColor("#000000", "#ffffff", 0.5), "#808080");
    assert.equal(looks.overColor({ r: 1, g: 0, b: 0 }, "#0000ff", 0), "#ff0000");
    // Reads already: left as it is.
    assert.equal(looks.readableOn("#c0c0c0", ["#101010"], "#ffffff", 4.5), "#c0c0c0");
    // Does not: mixed toward the ink until it does, on every ground given.
    const lifted = looks.readableOn("#505050", ["#101010", "#202020"], "#ffffff", 4.5);
    assert.notEqual(lifted, "#505050");
    assert.ok(looks.contrastRatio(lifted, "#101010") >= 4.5);
    assert.ok(looks.contrastRatio(lifted, "#202020") >= 4.5);
});

test("clock and Tern preserve a readable secondary and lift a dark one over a bright backdrop", () => {
    const { card, ink, accent } = palettes[0];
    for (const alpha of [1, 0.92]) {
        assert.equal(looks.barDetailInk("#faabb0", card, ink, accent, alpha), "#faabb0");
        const lifted = looks.barDetailInk("#583a44", card, ink, accent, alpha);
        const white = looks.overColor("#ffffff", card, alpha);
        const hover = looks.overColor(looks.overColor(white, ink, 0.06), ink, 0.06);
        assert.ok(looks.contrastRatio(lifted, hover) >= 4.5);
    }
});

test("the skua style keeps its tint on Skua's own colours and only lifts the faint text", () => {
    const base = palettes[0];
    const t = looks.styleTokens("skua", base);
    assert.equal(t.onAlpha, 0.18);
    assert.equal(t.sheet, base.card.toLowerCase());
    assert.equal(t.textSoft, base.muted.toLowerCase());
    assert.ok(looks.contrastRatio(base.dim, base.card) < 4.5);
    assert.ok(looks.contrastRatio(t.textFaint, base.card) >= 4.5);
});

test("every style reads on every colour set: Skua's own colours and all presets", () => {
    assert.ok(palettes.length >= 11);
    for (const style of looks.STYLES) {
        for (const p of palettes) {
            const t = looks.styleTokens(style, p);
            const where = style + " on " + p.name + ": ";
            const reads = (fg, bg, min, what) => assert.ok(looks.contrastRatio(fg, bg) >= min,
                where + what + " is " + looks.contrastRatio(fg, bg).toFixed(2) + " : 1");
            for (const [name, ground] of [["sheet", t.sheet], ["plate", t.plate], ["plateOn", t.plateOn]]) {
                reads(p.ink, ground, 4.5, "ink on " + name);
                reads(t.textSoft, ground, 4.5, "textSoft on " + name);
            }
            for (const [name, ground] of [["card", p.card], ["sheet", t.sheet], ["plate", t.plate]]) {
                reads(t.textFaint, ground, 4.5, "textFaint on " + name);
                reads(t.accentText, ground, 4.5, "accentText on " + name);
            }
            // A tile's glyph in the accent is a graphic, not words.
            reads(p.accent, t.plateOn, 3, "accent glyph on plateOn");
            assert.ok(t.onAlpha > 0.05 && t.onAlpha <= 0.2, where + "onAlpha " + t.onAlpha);
        }
    }
});

test("a style works its colours out from the palette and adds none of its own", () => {
    const a = looks.styleTokens("tiira", palettes[1]);
    const b = looks.styleTokens("tiira", palettes[2]);
    assert.notEqual(a.plate, b.plate);
    assert.notEqual(a.plateOn, b.plateOn);
    // The same palette gives the same colours, and an unknown style is skua.
    assert.deepEqual(looks.styleTokens("tiira", palettes[1]), a);
    assert.deepEqual(looks.styleTokens("nope", palettes[1]), looks.styleTokens("skua", palettes[1]));
});
