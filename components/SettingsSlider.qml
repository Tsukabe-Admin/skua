import QtQuick
import "../singletons"

// A horizontal slider that only reports on release. While it is being dragged the
// caller reads shownValue for its label; the value itself changes only through
// committed(), so one drag is one run of a script rather than a dozen.
// Tab reaches it; Left and Right move it a step at a time, as a drag would, and
// it reports once, when the key is let go: a held key repeats some fifty times
// a second, and a report can start a script or write a file.
//
// In the Skua style the track is a thin line with a knob on it. In a raised
// style it is a well pressed into the surface, filled up to a knob that sits
// inside the fill.
Item {
    id: root

    property real from: 0
    property real to: 1
    property real stepSize: 0.25
    property real value: 0

    signal committed(real value)

    property bool dragging: false
    property real liveValue: root.value

    readonly property real shownValue: root.dragging ? root.liveValue : root.value
    readonly property real fraction: (root.to > root.from)
        ? Math.max(0, Math.min(1, (root.shownValue - root.from) / (root.to - root.from)))
        : 0
    readonly property bool inset: Theme.raised

    implicitHeight: 24
    height: implicitHeight
    width: parent ? parent.width : 0
    opacity: root.enabled ? 1 : 0.4

    // True from the first key step until the key is let go.
    property bool keying: false

    activeFocusOnTab: true
    Keys.onLeftPressed: root.nudge(-1)
    Keys.onRightPressed: root.nudge(1)
    Keys.onReleased: (event) => {
        if (!event.isAutoRepeat && (event.key === Qt.Key_Left || event.key === Qt.Key_Right))
            root.settle();
    }
    // The keyboard left while a key was down (Tab, the drawer closing): the
    // release goes elsewhere, so report now.
    onActiveFocusChanged: {
        if (!root.activeFocus)
            root.settle();
    }

    // One step by keyboard. A slider with no steps of its own moves a twentieth
    // of its range.
    function nudge(direction) {
        const span = root.to - root.from;
        if (span <= 0)
            return;
        const step = root.stepSize > 0 ? root.stepSize : span / 20;
        if (!root.keying) {
            root.liveValue = root.value;
            root.keying = true;
            root.dragging = true;
        }
        root.liveValue = Math.max(root.from, Math.min(root.to, root.liveValue + direction * step));
    }

    // The end of a run of key steps: one report, if the value moved.
    function settle() {
        if (!root.keying)
            return;
        root.keying = false;
        root.dragging = false;
        if (root.liveValue !== root.value)
            root.committed(root.liveValue);
    }

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: root.inset ? 16 : 4
        radius: height / 2
        color: root.inset ? Theme.well : Theme.l3
        border.width: root.inset ? 1 : 0
        border.color: Theme.rim
    }

    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        height: track.height
        radius: track.radius
        color: Theme.accent
        // In a well the fill is never narrower than its own round end.
        width: root.inset ? Math.max(track.height, root.fraction * track.width)
            : Math.max(0, root.fraction * track.width)
    }

    Rectangle {
        id: handle
        width: root.inset ? 12 : 14
        height: width
        radius: height / 2
        color: root.inset ? Theme.accentInk : Theme.t1
        anchors.verticalCenter: parent.verticalCenter
        // On a line: stays fully inside the track at both ends. In a well:
        // sits in the round end of the fill.
        x: root.inset
            ? Math.max(2, Math.min(parent.width - width - 2, root.fraction * parent.width - width - 2))
            : Math.max(0, Math.min(parent.width - width, root.fraction * parent.width - width / 2))
    }

    FocusRing {
        target: root
        anchors.fill: root.inset ? track : handle
        radius: root.inset ? track.radius : handle.radius
    }

    MouseArea {
        anchors.fill: parent

        onPressed: (mouse) => {
            // Seed from the stored value: liveValue stops following `value` the
            // first time it is assigned, so each drag re-seeds itself.
            root.keying = false;
            root.liveValue = root.value;
            root.dragging = true;
            apply(mouse.x);
        }

        onPositionChanged: (mouse) => {
            if (root.dragging)
                apply(mouse.x);
        }

        onReleased: {
            root.dragging = false;
            root.committed(root.liveValue);
        }

        // A Flickable around the slider can take the drag over, and a popup can
        // close under the pointer: then `released` never comes. Drop the
        // half-finished drag, so the knob goes back to the value that is set.
        onCanceled: root.dragging = false

        function apply(px) {
            const span = root.to - root.from;
            if (span <= 0 || root.width <= 0)
                return;
            const raw = root.from + Math.max(0, Math.min(1, px / root.width)) * span;
            const snapped = (root.stepSize > 0)
                ? root.from + Math.round((raw - root.from) / root.stepSize) * root.stepSize
                : raw;
            root.liveValue = Math.max(root.from, Math.min(root.to, snapped));
        }
    }
}
