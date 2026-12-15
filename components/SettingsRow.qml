import QtQuick
import "../singletons"

// One pill in the settings page: a grip, the pill's name and an on/off switch.
// Clicking anywhere toggles the pill; dragging it moves it to another slot,
// which the page tracks (the row itself never moves while the drag is live).
// Tab reaches a row; Space or Enter toggles it.
//
// A pill that is switched on but not on the bar right now (no player, no
// battery, not set up) says why after its name: the switch alone would read as
// "this is on the bar".
Rectangle {
    id: root

    required property string pillId
    required property Item page
    // The last row of its group: in a raised style it has no hairline under it.
    property bool last: false

    // Read straight from BarConfig so the binding follows the array being
    // replaced, which is how every other part of the bar stays in sync.
    readonly property bool shown: !BarConfig.isHidden(root.pillId)
    readonly property string reason: root.shown ? (root.page.reasons[root.pillId] || "") : ""
    // In a raised style the rows of a group lie on one card (SettingsColumn)
    // with a hairline between them, instead of each being a capsule of its own.
    readonly property bool onCard: Theme.raised

    // The keyboard has reached this row: its group scrolls it into view.
    signal focused

    height: 32
    radius: root.onCard ? Theme.radiusControl : Theme.isFramed ? Theme.itemRadius : height / 2
    color: root.onCard ? "transparent" : Theme.popBg
    border.width: root.onCard ? 0 : 1
    border.color: Theme.rim
    // The row being dragged fades out and the ghost under the pointer stands in.
    opacity: root.page.dragId === root.pillId ? 0.35 : 1

    activeFocusOnTab: true
    Keys.onSpacePressed: (event) => root.keyPressed(event)
    Keys.onReturnPressed: (event) => root.keyPressed(event)
    Keys.onEnterPressed: (event) => root.keyPressed(event)
    onActiveFocusChanged: {
        if (root.activeFocus)
            root.focused();
    }

    // A held key repeats; one press is one toggle.
    function keyPressed(event) {
        if (!event.isAutoRepeat)
            BarConfig.setHidden(root.pillId, root.shown);
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motionFast
            easing.type: Easing.OutCubic
        }
    }

    // One step under the pointer, one more while held.
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: rowTap.pressed ? Theme.press : Theme.hover
        opacity: (rowHover.hovered || rowTap.pressed) ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        visible: root.onCard && !root.last
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        height: 1
        color: Theme.rim
    }

    Text {
        textFormat: Text.PlainText
        id: grip
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: "\u2261"
        color: Theme.textFaint
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    // The name comes first: it takes the room it needs, and the reason has
    // what is left (and goes when that is too little to say anything).
    Text {
        textFormat: Text.PlainText
        id: name
        anchors.left: grip.right
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, Math.max(0, toggle.x - 10 - x))
        text: BarConfig.pillNames[root.pillId] || root.pillId
        elide: Text.ElideRight
        color: root.shown ? Theme.t1 : Theme.textFaint
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true

        Behavior on color {
            ColorAnimation { duration: Theme.motionFast }
        }
    }

    Text {
        textFormat: Text.PlainText
        visible: root.reason !== "" && width >= 40
        anchors.left: name.right
        anchors.leftMargin: 10
        anchors.right: toggle.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: root.reason
        elide: Text.ElideRight
        color: Theme.textSoft
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    Toggle {
        id: toggle
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        on: root.shown
    }

    FocusRing {}

    HoverHandler {
        id: rowHover
    }

    // The whole row is the click target; a drag past the threshold cancels the
    // tap, so moving a pill never toggles it.
    TapHandler {
        id: rowTap
        onTapped: BarConfig.setHidden(root.pillId, root.shown)
    }

    DragHandler {
        target: null

        onActiveChanged: {
            if (active) {
                root.page.beginDrag(root.pillId);
                root.page.dragMove(centroid.scenePosition);
            } else {
                root.page.endDrag();
            }
        }

        onCentroidChanged: {
            if (active)
                root.page.dragMove(centroid.scenePosition);
        }
    }
}
