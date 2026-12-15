import QtQuick
import "../singletons"

// One row of the quick-settings card's lists (Wi-Fi networks, sound devices,
// Bluetooth devices): the name, a short status on the right, and, while the
// pointer is over the row or the keyboard is on it, an optional small button
// after it (Forget). Tab reaches a row; Space or Enter is a click on it, and
// Delete presses its button.
Item {
    id: row

    property string label: ""
    property color labelColor: Theme.t1
    property string status: ""
    property color statusColor: Theme.textSoft
    property string actionText: ""
    // The button stays up and turns red while it waits for a second click.
    property bool actionArmed: false
    readonly property bool hovered: rowHover.hovered

    signal tapped
    signal actionClicked

    width: parent ? parent.width : 0
    height: 32

    activeFocusOnTab: true
    Keys.onSpacePressed: (event) => row.keyPressed(event)
    Keys.onReturnPressed: (event) => row.keyPressed(event)
    Keys.onEnterPressed: (event) => row.keyPressed(event)
    // A held key repeats: without the check a held Delete would arm the button
    // and confirm it in one press.
    Keys.onDeletePressed: (event) => {
        if (!event.isAutoRepeat && row.actionText !== "")
            row.actionClicked();
    }

    function keyPressed(event) {
        if (!event.isAutoRepeat)
            row.tapped();
    }

    // One step under the pointer, one more while held.
    Rectangle {
        anchors.fill: parent
        radius: Theme.raised ? Theme.radiusControl : Theme.itemRadius
        color: rowTap.pressed ? Theme.press : rowHover.hovered ? Theme.hover : "transparent"

        FocusRing {
            target: row
        }
    }

    // Everything left of the button is one target, so a click on the button
    // never also counts as a click on the row.
    Item {
        anchors.left: parent.left
        anchors.right: action.visible ? action.left : parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.right: statusText.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            elide: Text.ElideRight
            maximumLineCount: 1
            color: row.labelColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        Text {
            textFormat: Text.PlainText
            id: statusText
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: row.status
            color: row.statusColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        TapHandler {
            id: rowTap
            onTapped: row.tapped()
        }
    }

    Rectangle {
        id: action
        visible: row.actionText !== "" && (rowHover.hovered || row.actionArmed || row.activeFocus)
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        width: actionLabel.implicitWidth + 16
        height: 24
        radius: Theme.raised ? Theme.radiusControl
            : Theme.isFramed ? Theme.itemRadius : height / 2
        color: actionPress.containsPress ? Theme.press : actionHover.hovered ? Theme.hover : "transparent"
        border.width: 1
        border.color: row.actionArmed ? Theme.bad : Theme.rim

        Text {
            textFormat: Text.PlainText
            id: actionLabel
            anchors.centerIn: parent
            text: row.actionText
            color: row.actionArmed ? Theme.bad : Theme.textSoft
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        HoverHandler {
            id: actionHover
        }

        MouseArea {
            id: actionPress
            anchors.fill: parent
            onClicked: row.actionClicked()
        }
    }

    HoverHandler {
        id: rowHover
    }
}
