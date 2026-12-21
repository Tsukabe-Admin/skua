pragma ComponentBehavior: Bound
import QtQuick
import "../singletons"
import "../singletons/looks.js" as Style

// Use the current look's opacity, but compute each panel's colours from
// its own palette, including the workspace and secondary label contrast.
Rectangle {
    id: preview
    required property string title
    required property var colours
    required property string apps
    required property string path
    required property int backdrop
    readonly property var p: colours || Theme.palette
    readonly property color card: p.card || Theme.card
    readonly property color ink: p.ink || Theme.t1
    readonly property color accent: p.accent || Theme.accent
    readonly property color live: p.live || Theme.live
    readonly property color glyph: Style.contrastInk(accent, card, "#f5f7fa")
    readonly property color fill: Qt.alpha(card, Looks.activeSpec.frameAlpha)
    readonly property color detail: apps
        ? Style.barDetailInk(apps, card, ink, accent, Looks.activeSpec.frameAlpha) : ink
    height: 122
    radius: Theme.radiusCard
    color: card
    border.color: Theme.rim
    Text {
        anchors.left: parent.left; anchors.leftMargin: 12; y: 7
        textFormat: Text.PlainText
        text: preview.title; color: preview.ink
        font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.bold: true
    }
    Rectangle {
        id: bar
        anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
        y: 31; height: 44; color: preview.backdrop === 1 ? "white" : "black"
        Image {
            anchors.fill: parent
            source: preview.backdrop === 0 ? Wallpaper.fileUrl(preview.path) : ""
            autoTransform: true; asynchronous: true; sourceSize.width: 480
            fillMode: Image.PreserveAspectCrop
        }
        Rectangle {
            anchors.fill: parent; color: preview.fill
            Rectangle {
                id: spaces
                anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                height: 30; width: Math.min(128, bar.width * 0.52); radius: Theme.itemRadius
                color: Qt.alpha(preview.ink, 0.055)
                Row {
                    anchors.centerIn: parent; spacing: 12
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: index === 1 ? 34 : 16; height: 24; radius: Theme.itemRadius
                            color: index === 1 ? preview.accent : "transparent"
                            Text {
                                anchors.centerIn: parent; color: parent.index === 1 ? preview.glyph : preview.ink
                                textFormat: Text.PlainText
                                text: parent.index === 1 ? "2" : "·"; font.family: Theme.fontFamily; font.bold: true
                            }
                        }
                    }
                }
            }
            Text {
                anchors.left: spaces.right; anchors.right: terminal.left
                anchors.verticalCenter: parent.verticalCenter
                visible: width >= implicitWidth + 12
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: "12:34"; color: preview.detail
                font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.bold: true
            }
            Rectangle {
                id: terminal
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                height: 30; width: Math.min(110, bar.width * 0.40); radius: Theme.itemRadius
                color: Qt.alpha(preview.accent, 0.14)
                border.color: preview.accent
                Row {
                    anchors.centerIn: parent; spacing: 7
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: preview.live }
                    Text {
                        textFormat: Text.PlainText
                        text: bar.width < 230 ? "Tern" : "Tern 1"; color: preview.detail
                        font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize
                    }
                }
            }
        }
    }
    Row {
        anchors.left: bar.left; anchors.right: bar.right; y: 84; spacing: 6
        Repeater {
            model: [preview.accent, preview.live, preview.apps || preview.card]
            delegate: Rectangle {
                id: swatch
                required property int index
                required property color modelData
                width: (bar.width - 12) / 3; height: 28; radius: Theme.radiusControl
                color: modelData
                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent; text: ["Main", "Live", preview.apps ? "Apps" : "—"][swatch.index]
                    color: Style.contrastInk(swatch.color, preview.card, "#ffffff")
                    font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.bold: true
                }
            }
        }
    }
}
