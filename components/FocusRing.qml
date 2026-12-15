import QtQuick
import "../singletons"

// Where the keyboard is: a hairline of the accent just outside a control and a
// soft band of it beyond. Put it inside the control; it shows while `target`
// (the control it is in, unless told otherwise) holds the keyboard focus.
// Controls take the focus from Tab, not from a click, so the ring appears with
// the first key and never under the pointer.
Item {
    id: ring

    property Item target: parent
    property real radius: (parent && parent.radius !== undefined) ? parent.radius : 0

    anchors.fill: parent
    visible: ring.target !== null && ring.target.activeFocus

    // The focus may arrive under the fold of an area that scrolls (a drawer
    // taller than the screen, the lower half of a settings page): bring the
    // control into view, as a click could never land on it there. Every area
    // around it that scrolls moves, the innermost first (a list in a drawer).
    onVisibleChanged: {
        if (ring.visible)
            ring.reveal();
    }

    function reveal() {
        const item = ring.target;
        for (let p = item.parent; p; p = p.parent) {
            if (p.contentY === undefined || p.contentHeight === undefined || !p.interactive)
                continue;
            const top = item.mapToItem(p.contentItem, 0, 0).y;
            const first = p.originY || 0;
            const last = first + Math.max(0, p.contentHeight - p.height);
            if (top - 8 < p.contentY)
                p.contentY = Math.max(first, top - 8);
            else if (top + item.height + 8 > p.contentY + p.height)
                p.contentY = Math.min(last, top + item.height + 8 - p.height);
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -4
        radius: ring.radius + 4
        color: "transparent"
        border.width: 3
        border.color: Qt.alpha(Theme.accent, 0.2)
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: ring.radius + 1
        color: "transparent"
        border.width: 1
        border.color: Theme.accent
    }
}
