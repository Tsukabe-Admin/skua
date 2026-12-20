// The versions the About tab reads from CHANGELOG.md (singletons/changelog.js), and the file
// itself. Run with: node --test tests/
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "../singletons/changelog.js"), "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "");
const { parse } = new Function(src + "\nreturn { parse };")();

test("versions newest first, with their text and changes", () => {
    const text = [
        "# Changelog",
        "",
        "A note about the file, not shown.",
        "",
        "## 2026.12.21.1",
        "",
        "- Bar: one",
        "- Launcher: two, which goes on",
        "  over a second line",
        "",
        "## 2026.12.21",
        "",
        "Some text before the changes,",
        "on two lines.",
        "",
        "A second paragraph.",
        "",
        "- Wallpaper: three",
    ].join("\n");
    assert.deepEqual(parse(text), [
        { version: "2026.12.21.1", intro: "", changes: ["Bar: one", "Launcher: two, which goes on over a second line"] },
        { version: "2026.12.21", intro: "Some text before the changes, on two lines.\n\nA second paragraph.", changes: ["Wallpaper: three"] },
    ]);
});

test("the marks for bold and code are dropped: the tab shows plain text", () => {
    const [v] = parse("## 2026.01.02\n\nSee **About**.\n\n- Plugins from `~/.config/skua/plugins`\n");
    assert.equal(v.intro, "See About.");
    assert.deepEqual(v.changes, ["Plugins from ~/.config/skua/plugins"]);
});

test("another heading is not a version, and nothing under it is shown", () => {
    const text = "## Unreleased\n\n- not yet\n\n## 2026.01.02\n\n- shipped\n\n### Notes\n\n- not a change of 2026.01.02\n";
    assert.deepEqual(parse(text), [{ version: "2026.01.02", intro: "", changes: ["shipped"] }]);
});

test("Windows line ends, and a heading that only looks like a version", () => {
    assert.deepEqual(parse("## 2026.01.02\r\n\r\n- one\r\n"), [{ version: "2026.01.02", intro: "", changes: ["one"] }]);
    assert.deepEqual(parse("## 2026.1.2\n- one\n## v2026.01.02\n- two\n"), []);
});

test("no file, an empty one, or one with no version", () => {
    for (const text of [undefined, null, "", "# Changelog\n\nNothing yet.\n"])
        assert.deepEqual(parse(text), []);
});

// What the About tab shows on a fresh clone: the repo's own file.
test("CHANGELOG.md: real dates, newest first, each with something to say", () => {
    const versions = parse(readFileSync(join(here, "../CHANGELOG.md"), "utf8"));
    assert.ok(versions.length > 0);
    const key = (v) => v.split(".").map(Number);
    for (const { version, intro, changes } of versions) {
        const [y, m, d] = key(version);
        const day = new Date(Date.UTC(y, m - 1, d));
        assert.equal(day.getUTCMonth(), m - 1, `${version} is not a real day`);
        assert.equal(day.getUTCDate(), d, `${version} is not a real day`);
        assert.ok(intro !== "" || changes.length > 0, `${version} says nothing`);
    }
    for (let i = 1; i < versions.length; i++) {
        const [a, b] = [key(versions[i - 1].version), key(versions[i].version)];
        const order = a.map((n, j) => n - (b[j] ?? -1)).find((n) => n !== 0) ?? a.length - b.length;
        assert.ok(order > 0, `${versions[i - 1].version} should be newer than ${versions[i].version}`);
    }
});
