pragma ComponentBehavior: Bound
import QtQuick
import "../singletons"

Item {
    id: tray
    required property string title
    required property var colours
    required property string selected
    required property string emptyText
    signal picked(string hex)
    height: 49
    readonly property bool narrow: width < 650
    Text {
        id: label
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: tray.title; color: Theme.t1; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.bold: true
    }
    Row {
        id: strip
        x: tray.narrow ? 85 : 115
        spacing: 7
        Repeater {
            model: tray.colours
            delegate: Item {
                id: cell
                required property int index
                required property string modelData
                width: Math.min(84, Math.floor((tray.width - strip.x + strip.spacing) / 8) - strip.spacing)
                height: tray.height
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: tray.title + " " + index + ": " + modelData
                Accessible.onPressAction: tray.picked(modelData)
                Keys.onSpacePressed: tray.picked(modelData)
                Keys.onReturnPressed: tray.picked(modelData)
                Keys.onEnterPressed: tray.picked(modelData)
                Rectangle {
                    id: colour
                    width: parent.width; height: cell.width < 54 ? 40 : 28
                    radius: Theme.radiusControl
                    color: cell.modelData
                    border.width: cell.modelData === tray.selected || pointer.containsMouse ? 2 : 1
                    border.color: border.width === 2 ? Theme.t1 : Qt.alpha(Theme.t1, 0.28)
                    FocusRing { target: cell }
                }
                Text {
                    textFormat: Text.PlainText
                    visible: cell.width >= 54 || pointer.containsMouse || cell.activeFocus
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: colour.bottom; anchors.topMargin: cell.width < 54 ? -7 : 3
                    text: cell.modelData; color: Theme.textSoft; font.family: Theme.fontFamily; font.pixelSize: 12
                    Rectangle { anchors.fill: parent; color: Theme.card; z: -1; visible: cell.width < 54 }
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: tray.picked(cell.modelData)
                }
            }
        }
    }
    Text {
        anchors.left: strip.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: tray.colours.length ? "Ranked 0–" + (tray.colours.length - 1) : tray.emptyText
        visible: tray.colours.length === 0 || (tray.colours.length < 6 && tray.title === "Matugen")
        color: Theme.textFaint; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize
    }
}
