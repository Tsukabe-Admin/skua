import QtQuick
import Quickshell.Services.SystemTray
import "../singletons"

// StatusNotifier icons. Left click activates (for an item that is only a menu,
// it opens the menu), right click opens the item's DBusMenu in TrayMenu.qml (a
// menu drawn in QML — Qt platform menus cannot attach to layer-shell panels on
// Wayland).
Row {
    id: root
    spacing: 4
    height: Theme.pillHeight - 2 * Theme.pillPadding

    // The screen this tray's bar is on: where TrayMenu opens.
    property var screenInfo: null

    Repeater {
        id: trayRepeater
        model: SystemTray.items

        delegate: Item {
            id: delegate
            required property var modelData

            width: 20
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: Theme.itemRadius
                color: hover.hovered ? Theme.hover : "transparent"
            }

            Image {
                anchors.centerIn: parent
                source: delegate.modelData.icon
                sourceSize.width: 16
                sourceSize.height: 16
                fillMode: Image.PreserveAspectFit
            }

            // A click, or with `menu` a right-click. An item that is only a
            // menu has nothing to activate, so its menu is what the main click
            // is for.
            function use(menu) {
                const item = delegate.modelData;
                if (menu || item.onlyMenu) {
                    if (item.hasMenu)
                        rootMenu.openFor(item.menu, delegate);
                } else {
                    item.activate();
                }
            }

            HoverHandler {
                id: hover
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTapped: (eventPoint, button) => delegate.use(button === Qt.RightButton)
            }

            CardKeys {
                onActivated: delegate.use(false)
                onMenuAsked: delegate.use(true)
            }
        }
    }

    TrayMenu {
        id: rootMenu
        screenInfo: root.screenInfo
    }
}
