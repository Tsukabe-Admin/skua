import QtQuick
import Quickshell
import Quickshell.Wayland
import "../singletons"

// The window of a right-click menu: what makes it a surface, and nothing of
// what is in it. A menu is this with its card inside.
//
// A layer surface of its own, as the card under a pill is, and not a popup of
// the bar: a popup of a layer surface gets no keys, so Esc went to the window
// underneath. (Qt's own menus and popup grab need an xdg_surface parent, which
// a layer-shell panel is not.) It starts at the top-left corner of the window
// the bar is in — the bar itself in the Pills look, the whole screen in the
// Frame look — so a card is placed with the coordinates its pill has there. It
// exists only while the menu is open and has the keyboard for exactly that
// long. Popups is told when it opens and closes: what closes a popup (a new
// window, a fullscreen one, another popup, the launcher, a change of look)
// closes the menu, or it would keep the keyboard from what came up.
//
// Everything outside the card closes the menu: any button, and the wheel. The
// card takes its own clicks, so only what misses it arrives here.
PanelWindow {
    id: win

    property var screenInfo: null

    // What Esc does. A menu with levels goes one level back instead.
    property var back: () => {
        win.visible = false;
    }

    // The room a card has, known before the compositor has given the surface a
    // size: from the bar's corner to the far corner of the screen.
    readonly property real spanWidth: (win.screenInfo ? win.screenInfo.width : 1000) - Theme.barMarginSide
    readonly property real spanHeight: (win.screenInfo ? win.screenInfo.height : 1000) - Theme.barMarginTop

    default property alias body: scope.data

    visible: false
    screen: win.screenInfo
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins {
        top: Theme.isFramed ? 0 : Theme.barMarginTop
        left: Theme.isFramed ? 0 : Theme.barMarginSide
    }
    exclusionMode: ExclusionMode.Ignore
    // The bar's layer, above the bar because it is shown later.
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "skua-menu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: {
        if (win.visible)
            Popups.menuShown(win);
        else
            Popups.menuHidden(win);
    }
    Component.onDestruction: Popups.menuHidden(win)

    FocusScope {
        id: scope
        anchors.fill: parent
        focus: true
        // One press, one step: a held key does not run through every level.
        Keys.onEscapePressed: (event) => {
            if (!event.isAutoRepeat)
                win.back();
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: win.visible = false
            onWheel: win.visible = false
        }
    }
}
