// Preset themes and the bar's palette (singletons/themesync.js). Run with: node --test tests/
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

// themesync.js is a QML script library: a ".pragma library" line and plain
// functions, no exports. Drop that line and it is ordinary JavaScript.
const source = readFileSync(new URL("../singletons/themesync.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const lib = new Function(`${source}\nreturn { pickPreset, isUsablePreset, presetRoles, colorFile, paletteOf, secondaryOf, matugenImageArgs };`)();
const presets = JSON.parse(readFileSync(new URL("../themes/presets.json", import.meta.url), "utf8"));

const roles = (id) => lib.presetRoles(lib.pickPreset(presets, id));

// Values the python3 expansion this replaced wrote for the same themes.
test("mixed roles match the python expansion, ties rounding to even", () => {
    const mocha = roles("catppuccin-mocha");
    // 116.5 and 146.5 are ties: python's round() gives 116 and 146 (#74, #92);
    // Math.round would give #756293 and move the colour.
    assert.equal(mocha.inverse_primary, "#746292");
    assert.equal(mocha.surface_container_low, "#282839");
    assert.equal(mocha.error_container, "#5e3f53");
    assert.equal(mocha.on_error_container, "#e0b0ce");
    assert.equal(mocha.primary_container, "#52476a");
    assert.equal(mocha.on_tertiary_container, "#e1ccee");
    assert.equal(mocha.secondary_fixed, "#abc5f7");

    const nord = roles("nord");
    assert.equal(nord.inverse_primary, "#5b7a88");
    assert.equal(nord.surface_container_low, "#343b49");
    assert.equal(nord.on_tertiary_container, "#d0bed0");
});

test("every theme expands to all fifty roles matugen writes", () => {
    for (const p of presets) {
        assert.ok(lib.isUsablePreset(p), p.id);
        const r = lib.presetRoles(p);
        assert.equal(Object.keys(r).length, 50, p.id);
        for (const [role, colour] of Object.entries(r))
            assert.match(colour, /^#[0-9a-fA-F]{6}$/, `${p.id} ${role}`);
        assert.equal(r.shadow, "#000000");
    }
});

test("an unknown theme id paints the first theme instead of nothing", () => {
    assert.equal(lib.pickPreset(presets, "no-such-theme"), presets[0]);
    assert.equal(lib.pickPreset([], "nord"), null);
});

test("a theme list that is not a list, or has a hole in it, still picks a theme or none", () => {
    // A hand-edited presets.json that holds an object, or nothing.
    assert.equal(lib.pickPreset(null, "nord"), null);
    assert.equal(lib.pickPreset({ nord: presets[0] }, "nord"), null);
    assert.equal(lib.pickPreset("nord", "nord"), null);
    // A null entry is passed over, not read.
    assert.equal(lib.pickPreset([null, presets[1]], presets[1].id), presets[1]);
});

test("a theme with a missing or malformed colour is refused", () => {
    const broken = Object.assign({}, presets[0]);
    delete broken.tertiary;
    assert.equal(lib.isUsablePreset(broken), false);
    assert.equal(lib.isUsablePreset(Object.assign({}, presets[0], { fg: "#abc" })), false);
    assert.equal(lib.isUsablePreset(null), false);
});

test("the palette is the dark variant of eight roles", () => {
    const file = lib.colorFile(roles("catppuccin-mocha"));
    file.colors.on_surface = { dark: { color: "#123456" }, light: { color: "#ffffff" } };
    const p = lib.paletteOf(file);
    assert.deepEqual(Object.keys(p), ["card", "ink", "muted", "dim", "faint", "accent", "live", "bad"]);
    assert.equal(p.ink, "#123456");
    assert.equal(p.card, presets[0].lowest);
    assert.equal(p.accent, presets[0].primary);
});

test("a role the colour file lacks leaves that palette slot empty", () => {
    const p = lib.paletteOf({ colors: { primary: { dark: { color: "#abcdef" } } } });
    assert.equal(p.accent, "#abcdef");
    assert.equal(p.card, null);
});

test("anything that is not a colour file is refused", () => {
    assert.throws(() => lib.paletteOf(null));
    assert.throws(() => lib.paletteOf({ colours: {} }));
    assert.throws(() => lib.paletteOf({ colors: "#000000" }));
});

test("a negative contrast reaches matugen as a value, not a flag", () => {
    const args = lib.matugenImageArgs("/w/a b.png", "scheme-vibrant", -0.5);
    assert.ok(args.includes("--contrast=-0.5"));
    assert.equal(args[args.length - 1], "/w/a b.png");
});

// Each one is needed: without "-j hex" matugen prints no JSON and every
// recolour fails to read it; without "-t" the scheme picker does nothing.
test("matugen gets the scheme, the first source colour and JSON in hex", () => {
    assert.deepEqual(lib.matugenImageArgs("/w/a.png", "scheme-tonal-spot", 0),
        ["image", "-t", "scheme-tonal-spot", "--contrast=0", "--source-color-index", "0",
            "-j", "hex", "/w/a.png"]);
});

// tests/fixtures/matugen-4.2.0-colors.json is the "colors" part of what
// `matugen image <picture> -t scheme-tonal-spot --contrast=0
// --source-color-index 0 -j hex --dry-run` printed (matugen 4.2.0).
const matugen = JSON.parse(readFileSync(new URL("fixtures/matugen-4.2.0-colors.json", import.meta.url), "utf8"));

test("the palette comes out of matugen's real colour data", () => {
    assert.deepEqual(lib.paletteOf(matugen), {
        card: "#0c0e13", ink: "#e2e2e9", muted: "#c4c6d0", dim: "#8e9099",
        faint: "#44474e", accent: "#aac7ff", live: "#dcbce0", bad: "#ffb4ab"
    });
});

test("bar details only take secondary from the matching Material file", () => {
    const palette = lib.paletteOf(matugen);
    assert.equal(lib.secondaryOf(matugen, palette), matugen.colors.secondary.dark.color);
    assert.equal(lib.secondaryOf(null, palette), "");
    assert.equal(lib.secondaryOf(matugen, { ...palette, live: "#ff8000" }), "");
    const broken = structuredClone(matugen);
    broken.colors.secondary.dark.color = "invalid";
    assert.equal(lib.secondaryOf(broken, palette), "");
});

test("a theme writes exactly the roles matugen writes", () => {
    assert.deepEqual(Object.keys(roles("nord")).sort(), Object.keys(matugen.colors).sort());
});

// WCAG contrast ratio of two "#rrggbb" colours.
function contrast(a, b) {
    const lum = (hex) => {
        const [r, g, bl] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
            .map((v) => v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
        return 0.2126 * r + 0.7152 * g + 0.0722 * bl;
    };
    const [x, y] = [lum(a), lum(b)];
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}

// A text role mapped to the wrong colour (on_primary to primary, say) lands
// near 1:1. matugen's own pairs are above 5:1; the dimmest theme pair today is
// one-dark's on_surface_variant at 2.8:1.
test("every theme's text roles stand out from what they are drawn on", () => {
    for (const p of presets) {
        const r = lib.presetRoles(p);
        for (const role of Object.keys(r).filter((k) => k.startsWith("on_") && k.slice(3) in r))
            assert.ok(contrast(r[role], r[role.slice(3)]) >= 2.5, `${p.id} ${role}`);
    }
});

test("every theme's surfaces go from darkest to brightest", () => {
    const ladder = ["surface_container_lowest", "surface_container_low", "surface_container",
        "surface_container_high", "surface_container_highest"];
    for (const p of presets) {
        const r = lib.presetRoles(p);
        for (let i = 1; i < ladder.length; i++)
            assert.ok(contrast(r[ladder[i]], "#000000") >= contrast(r[ladder[i - 1]], "#000000"), `${p.id} ${ladder[i]}`);
        assert.ok(contrast(r.surface_bright, "#000000") > contrast(r.surface, "#000000"), `${p.id} surface_bright`);
    }
});
