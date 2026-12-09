import QtQuick
import "../singletons"

// Focused window title for one output, truncated the way waybar did
// (max-length 40). Hidden when the output has no focused window.
BarItem {
    id: root

    property string output: ""

    readonly property var win: Compositor.focusedWindowOn(root.output)
    readonly property string rawTitle: root.win ? (root.win.title || "") : ""
    readonly property bool hasWindow: root.win !== null

    visible: root.hasWindow
    // Counted in characters, as waybar did, not in UTF-16 units: a cut by
    // units could split an emoji in half and show a broken glyph before "…".
    // A title of 40 units or fewer has 40 characters or fewer. The spread, not
    // Array.from: in Qt's JavaScript (6.12) Array.from splits a string into
    // UTF-16 units too.
    text: {
        if (root.rawTitle.length <= 40)
            return root.rawTitle;
        const chars = [...root.rawTitle];
        return chars.length > 40 ? chars.slice(0, 39).join("") + "…" : root.rawTitle;
    }
    fg: Theme.t2
}
