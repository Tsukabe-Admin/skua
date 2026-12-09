import QtQuick
import Quickshell
import "../singletons"

// Skua's settings window: four tabs, switched by the chips at the top-left,
// and Skua's icon and name at the top-right.
//
//   Layout     the bar's pill layout — opened by the tools pill's gear, a
//              right-click on the launcher, or Mod+B
//   Look       bar look ("Pills" / "Frame") and Frame options —
//              opened by `qs ipc call settings look`
//   Wallpaper  the wallpaper picker and colour controls — opened by Mod+W or
//              the tools pill's wallpaper button
//   ASCII      the animated ASCII wallpaper and the bar's ASCII pill — opened
//              by right-clicking the pill or `qs ipc call settings ascii`
//
// Closed with Esc or the window's own close button. Only the visible tab is
// built, so the wallpaper grid does not decode thumbnails while you are looking
// at the layout.
FloatingWindow {
    id: win

    title: BarConfig.settingsTitle
    visible: true
    implicitWidth: 1120
    implicitHeight: 720
    minimumSize: Qt.size(860, 560)
    color: Theme.card

    // Closing through the compositor (Mod+Q, the close button) is not routed
    // through this side, so both paths have to switch the settings page off.
    onClosed: BarConfig.settingsOpen = false
    onVisibleChanged: {
        if (!win.visible)
            BarConfig.settingsOpen = false;
    }

    FocusScope {
        id: frame
        anchors.fill: parent
        focus: true

        Component.onCompleted: frame.forceActiveFocus()

        // A page that wants Esc for itself — the wallpaper search field with
        // text in it — accepts the key before it reaches here.
        Keys.onEscapePressed: BarConfig.settingsOpen = false

        // Skua's icon and its name, in the face of a product's name
        // (Theme.nameFamily). At 20 px its capitals are 14 px, half the icon;
        // they sit a pixel above the middle of their line, hence the offset.
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: tabs.verticalCenter
            spacing: 8

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                // Drawn at twice the size, so it stays sharp on a scaled screen.
                sourceSize: Qt.size(56, 56)
                source: Qt.resolvedUrl("../assets/logo/skua-icon.svg")
            }

            Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 1
                text: "Skua"
                color: Theme.t1
                font.family: Theme.nameFamily
                font.pixelSize: 20
            }
        }

        Row {
            id: tabs
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 24
            anchors.topMargin: 24
            spacing: 8

            Chip {
                text: "Layout"
                selected: BarConfig.settingsTab === "layout"
                onClicked: BarConfig.settingsTab = "layout"
            }

            Chip {
                text: "Look"
                selected: BarConfig.settingsTab === "look"
                onClicked: BarConfig.settingsTab = "look"
            }

            Chip {
                text: "Wallpaper"
                selected: BarConfig.settingsTab === "wallpaper"
                onClicked: BarConfig.settingsTab = "wallpaper"
            }

            Chip {
                text: "ASCII"
                selected: BarConfig.settingsTab === "ascii"
                onClicked: BarConfig.settingsTab = "ascii"
            }
        }

        Loader {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: tabs.bottom
            anchors.bottom: parent.bottom
            active: BarConfig.settingsTab === "layout"
            sourceComponent: Component {
                LayoutPage {}
            }
        }

        Loader {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: tabs.bottom
            anchors.bottom: parent.bottom
            active: BarConfig.settingsTab === "look"
            sourceComponent: Component {
                LookPage {}
            }
        }

        Loader {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: tabs.bottom
            anchors.bottom: parent.bottom
            active: BarConfig.settingsTab === "wallpaper"
            sourceComponent: Component {
                WallpaperPage {}
            }
        }

        Loader {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: tabs.bottom
            anchors.bottom: parent.bottom
            active: BarConfig.settingsTab === "ascii"
            sourceComponent: Component {
                AsciiPage {}
            }
        }
    }
}
