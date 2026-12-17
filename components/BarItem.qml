import QtQuick
import "../singletons"

// Base interactive item inside a pill. Motion: the width glides when the
// label changes (network text, titles, counts), the item springs up on hover
// and dips while pressed, and highlight/colour changes fade instead of
// popping.
Item {
    id: root

    property string text: ""
    property color fg: Theme.t2
    property bool italic: false

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(int delta)
    // The most wheel steps one touchpad swipe may make (WheelArea); 0 for no
    // limit.
    property int stepsPerSwipe: 0
    // Whether Tab reaches the item while its pill is in the card of the pills
    // the bar has no room for (CardKeys). False for one a click does nothing
    // on.
    property bool reachable: true

    // The width animates, but the label's text changes instantly; the label is
    // therefore constrained to the item's *current* width and elides while the
    // capsule catches up, so a growing title never renders outside the pill.
    readonly property int sidePadding: 9
    // The width the text asks for, before any gliding, and the most the bar
    // has for the item when it is short of room (Pill.squeeze): the label is
    // cut with "…" at once, without gliding there over a neighbour.
    readonly property real naturalWidth: label.implicitWidth + 2 * root.sidePadding
    property real maxWidth: Infinity

    implicitWidth: root.naturalWidth
    implicitHeight: Theme.pillHeight - 2 * Theme.pillPadding
    width: Math.min(root.implicitWidth, root.maxWidth)

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Theme.motionBase
            easing.type: Easing.OutCubic
        }
    }

    scale: tapHandler.pressed ? 0.94 : (hoverHandler.hovered ? 1.05 : 1.0)

    Behavior on scale {
        SpringAnimation {
            spring: 4
            damping: 0.38
            epsilon: 0.001
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.itemRadius
        color: Theme.hover
        opacity: (hoverHandler.hovered || tapHandler.pressed) ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
            }
        }
    }

    Text {
        textFormat: Text.PlainText
        id: label
        anchors.centerIn: parent
        width: Math.max(0, root.width - 2 * root.sidePadding)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        maximumLineCount: 1
        text: root.text
        color: root.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true
        font.italic: root.italic

        Behavior on color {
            ColorAnimation { duration: Theme.motionFast }
        }
    }

    HoverHandler {
        id: hoverHandler
    }

    TapHandler {
        id: tapHandler
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onTapped: (eventPoint, button) => {
            if (button === Qt.RightButton)
                root.rightClicked();
            else if (button === Qt.MiddleButton)
                root.middleClicked();
            else
                root.clicked();
        }
    }

    // Wheel events: a MouseArea (WheelArea), not a WheelHandler. On a
    // layer-shell surface a WheelHandler never receives wheel events (verified
    // on Quickshell 0.3.2: WheelHandler is silent while HoverHandler and
    // MouseArea.onWheel both fire), so the volume pill's wheel used to do
    // nothing. WheelArea takes no buttons, which keeps presses going to the
    // TapHandler above.
    WheelArea {
        anchors.fill: parent
        stepsPerSwipe: root.stepsPerSwipe
        onStepped: (delta) => root.scrolled(delta)
    }

    CardKeys {
        reachable: root.reachable
        onActivated: root.clicked()
        onMenuAsked: root.rightClicked()
        onStepped: (delta) => root.scrolled(delta)
    }
}
