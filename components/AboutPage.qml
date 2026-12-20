pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../singletons"
import "../singletons/changelog.js" as Changelog

// The "About" tab: the version of Skua you have and what changed in each
// version, newest first, from CHANGELOG.md at the top of the repo
// (singletons/changelog.js reads it). The file is read each time the tab
// opens, so a `git pull` that changed only the changelog shows at once.
//
// Tab reaches the list; the arrow keys, Page Up/Down, Home and End scroll it.
Item {
    id: page

    anchors.fill: parent

    readonly property var versions: Changelog.parse(changelogFile.text())
    // Long lines are hard to read: the text stops at this width.
    readonly property int textWidth: Math.min(body.width, 760)

    FileView {
        id: changelogFile
        path: Quickshell.shellDir + "/CHANGELOG.md"
        blockLoading: true
        printErrors: false
    }

    Column {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 20
        spacing: 4

        Text {
            textFormat: Text.PlainText
            text: page.versions.length > 0 ? "Version " + page.versions[0].version : "Version unknown"
            color: Theme.t1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeHead
            font.bold: true
        }

        Text {
            textFormat: Text.PlainText
            text: page.versions.length > 0
                ? "What changed in each version, newest first. A version is named after the day it was made."
                : "CHANGELOG.md is missing next to shell.qml, or has no version in it."
            color: Theme.t2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            elide: Text.ElideRight
            width: parent.width
        }
    }

    Flickable {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 20
        anchors.bottomMargin: 20
        contentWidth: width
        contentHeight: list.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        activeFocusOnTab: true
        Keys.onPressed: (event) => {
            const step = Theme.fontSize * 3;
            if (event.key === Qt.Key_Down)
                body.scrollTo(body.contentY + step);
            else if (event.key === Qt.Key_Up)
                body.scrollTo(body.contentY - step);
            else if (event.key === Qt.Key_PageDown)
                body.scrollTo(body.contentY + body.height - step);
            else if (event.key === Qt.Key_PageUp)
                body.scrollTo(body.contentY - body.height + step);
            else if (event.key === Qt.Key_Home)
                body.scrollTo(0);
            else if (event.key === Qt.Key_End)
                body.scrollTo(body.contentHeight);
            else
                return;
            event.accepted = true;
        }

        function scrollTo(y) {
            body.contentY = Math.max(0, Math.min(y, body.contentHeight - body.height));
        }

        Column {
            id: list
            width: body.width
            spacing: 24

            Repeater {
                model: page.versions

                delegate: Column {
                    id: entry
                    required property var modelData
                    required property int index

                    width: page.textWidth
                    spacing: 8

                    Row {
                        spacing: 12

                        Text {
                            textFormat: Text.PlainText
                            text: entry.modelData.version
                            color: Theme.t1
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                        }

                        Text {
                            visible: entry.index === 0
                            textFormat: Text.PlainText
                            text: "the one you have"
                            color: Theme.accentText
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                        }
                    }

                    Text {
                        visible: entry.modelData.intro !== ""
                        width: entry.width
                        textFormat: Text.PlainText
                        text: entry.modelData.intro
                        wrapMode: Text.Wrap
                        lineHeight: 1.2
                        color: Theme.t2
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }

                    Repeater {
                        model: entry.modelData.changes

                        delegate: Item {
                            id: change
                            required property string modelData

                            width: entry.width
                            height: changeText.implicitHeight

                            Text {
                                textFormat: Text.PlainText
                                text: "•"
                                color: Theme.t3
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                            }

                            Text {
                                id: changeText
                                x: Theme.fontSize + 4
                                width: change.width - changeText.x
                                textFormat: Text.PlainText
                                text: change.modelData
                                wrapMode: Text.Wrap
                                lineHeight: 1.2
                                color: Theme.t1
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                            }
                        }
                    }
                }
            }
        }
    }

    // Where the keyboard is, around the list (outside the area that scrolls,
    // so it does not move with the text).
    FocusRing {
        anchors.fill: body
        anchors.margins: -6
        target: body
        radius: 8
    }
}
