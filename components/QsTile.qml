import QtQuick
import "../singletons"

// One quick settings toggle: glyph, title, one-line state. Tinted with the
// accent while on. A tile that cannot be used (`enabled: false`) lies flat,
// takes no click and no focus, and keeps its state line readable: that line
// says why. Tab reaches a tile; Space or Enter presses it.
Rectangle {
    id: tile

    property string glyph: ""
    property string title: ""
    property string subtitle: ""
    property bool on: false

    signal clicked

    width: 184
    height: 60
    // Never rounder than the drawer or card it lies in.
    radius: Theme.raised ? Theme.radiusControl : Theme.radiusCard
    color: !tile.enabled ? "transparent" : tile.on ? Theme.plateOn : Theme.plate
    border.width: 1
    border.color: (tile.on && tile.enabled && !Theme.raised) ? Theme.accent : Theme.rim
    scale: press.containsPress ? Theme.pressScale : 1

    activeFocusOnTab: true
    Keys.onSpacePressed: (event) => tile.keyPressed(event)
    Keys.onReturnPressed: (event) => tile.keyPressed(event)
    Keys.onEnterPressed: (event) => tile.keyPressed(event)

    // A held key repeats; one press is one click.
    function keyPressed(event) {
        if (!event.isAutoRepeat)
            tile.clicked();
    }

    Behavior on color {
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
        radius: tile.radius
        color: press.containsPress ? Theme.press : Theme.hover
        opacity: ((hover.hovered || press.containsPress) && tile.enabled) ? 1 : 0
    }

    TopLight {}

    // Every glyph sits in the same box, so the titles share one left edge.
    Text {
        textFormat: Text.PlainText
        id: glyphText
        x: 12
        width: 20
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
        text: tile.glyph
        color: !tile.enabled ? Theme.textFaint : tile.on ? Theme.accent : Theme.textSoft
        font.family: Theme.fontFamily
        font.pixelSize: 16
    }

    Column {
        anchors.left: glyphText.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: tile.title
            elide: Text.ElideRight
            maximumLineCount: 1
            color: tile.enabled ? Theme.t1 : Theme.textSoft
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: tile.subtitle
            elide: Text.ElideRight
            maximumLineCount: 1
            color: (tile.on && tile.enabled) ? Theme.t1 : Theme.textSoft
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }
    }

    FocusRing {}

    HoverHandler {
        id: hover
    }

    // A disabled Item drops the events before the MouseArea sees them.
    MouseArea {
        id: press
        anchors.fill: parent
        onClicked: tile.clicked()
    }
}
