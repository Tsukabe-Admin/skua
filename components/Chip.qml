import QtQuick
import "../singletons"

// A capsule button. Every setting on the wallpaper page is picked by selecting
// one of a row of these. Tab reaches it; Space or Enter presses it.
Rectangle {
    id: root

    property string text: ""
    property bool selected: false
    // Waiting for a second press to confirm something that cannot be undone:
    // drawn in the warning colour until it is pressed again or let go.
    property bool armed: false

    signal clicked

    implicitWidth: label.implicitWidth + 24
    implicitHeight: 30
    width: implicitWidth
    height: implicitHeight
    radius: Theme.raised ? Theme.radiusControl
        : Theme.isFramed ? Math.min(Math.round(height / 2), Theme.itemRadius) : height / 2
    color: root.selected ? Theme.plateOn : Theme.raised ? Theme.plate : Theme.popBg
    border.width: 1
    border.color: root.armed ? Theme.bad : (root.selected && !Theme.raised) ? Theme.accent : Theme.rim
    // A disabled chip still shows what is stored; it just cannot be changed.
    opacity: root.enabled ? 1 : 0.4
    scale: press.containsPress ? Theme.pressScale : 1

    activeFocusOnTab: true
    Keys.onSpacePressed: (event) => root.keyPressed(event)
    Keys.onReturnPressed: (event) => root.keyPressed(event)
    Keys.onEnterPressed: (event) => root.keyPressed(event)

    // A held key repeats; one press is one click. That also keeps a held Enter
    // from confirming an armed chip.
    function keyPressed(event) {
        if (!event.isAutoRepeat)
            root.clicked();
    }

    Behavior on color {
        ColorAnimation { duration: Theme.motionFast }
    }

    Behavior on border.color {
        ColorAnimation { duration: Theme.motionFast }
    }

    Behavior on scale {
        NumberAnimation {
            duration: 100
            easing.type: Easing.OutCubic
        }
    }

    Lift {}

    // One step under the pointer, one more while held.
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: press.containsPress ? Theme.press : Theme.hover
        opacity: ((chipHover.hovered || press.containsPress) && root.enabled) ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
            }
        }
    }

    TopLight {}

    Text {
        textFormat: Text.PlainText
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.armed ? Theme.bad : root.selected ? Theme.t1 : Theme.textSoft
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true

        Behavior on color {
            ColorAnimation { duration: Theme.motionFast }
        }
    }

    FocusRing {}

    HoverHandler {
        id: chipHover
    }

    // A disabled Item drops the events before the MouseArea sees them.
    MouseArea {
        id: press
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
