.pragma library

// The versions in CHANGELOG.md, for the settings window's About tab
// (components/AboutPage.qml). A version starts at a line "## 2026.12.20" (a
// second version on one day: "## 2026.12.20.1"). Under it, a line starting
// with "- " is a change, and an indented line after it carries that change on;
// any other line is text shown before the changes. What comes before the first
// version (the file's title and its note) and under any other heading is left
// out. The tab shows plain text, so the marks for bold and code are dropped.
// Returns [{ version, intro, changes: [string] }] in the file's order: newest
// first.
var versionLine = /^## +(\d{4}\.\d{2}\.\d{2}(?:\.\d+)?)\s*$/;

function plain(s) {
    return s.replace(/\*\*|`/g, "");
}

function parse(text) {
    var versions = [];
    var current = null;
    var paragraphs = [];
    var inChange = false;
    var inParagraph = false;

    function finish() {
        if (current)
            current.intro = paragraphs.join("\n\n");
        current = null;
        paragraphs = [];
        inChange = false;
        inParagraph = false;
    }

    var lines = String(text || "").split(/\r?\n/);
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        var heading = versionLine.exec(line);
        if (heading) {
            finish();
            current = { version: heading[1], intro: "", changes: [] };
            versions.push(current);
            continue;
        }
        if (/^#/.test(line)) {
            finish();
            continue;
        }
        if (!current)
            continue;
        var words = plain(line.trim());
        if (/^- /.test(line)) {
            current.changes.push(plain(line.slice(2).trim()));
            inChange = true;
            inParagraph = false;
        } else if (words === "") {
            inChange = false;
            inParagraph = false;
        } else if (inChange && /^\s/.test(line)) {
            current.changes[current.changes.length - 1] += " " + words;
        } else if (inParagraph) {
            paragraphs[paragraphs.length - 1] += " " + words;
        } else {
            paragraphs.push(words);
            inParagraph = true;
            inChange = false;
        }
    }
    finish();
    return versions;
}
