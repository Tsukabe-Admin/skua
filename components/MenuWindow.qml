import QtQuick
import Quickshell
import Quickshell.Wayland
import "../singletons"

// The window of a right-click menu: what makes it a surface and what the
// keyboard does in it, and nothing of what is in it. A menu is this with its
// card inside.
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
    // A menu that belongs to no bar (the floating pet's) starts at the screen's
    // own corner, and says which layer it is on.
    property bool screenCorner: false
    property int menuLayer: WlrLayer.Top

    // What Esc does. A menu with levels goes one level back instead.
    property var back: () => {
        win.visible = false;
    }

    // The room a card has, known before the compositor has given the surface a
    // size: from the surface's corner to the far corner of the screen.
    readonly property real spanWidth: (win.screenInfo ? win.screenInfo.width : 1000)
        - (win.screenCorner ? 0 : Theme.barMarginSide)
    readonly property real spanHeight: (win.screenInfo ? win.screenInfo.height : 1000)
        - (win.screenCorner ? 0 : Theme.barMarginTop)

    // ── Keys ─────────────────────────────────────────────────────────────
    // A menu says how many rows it has, which of them can be chosen and what
    // choosing one does. Up, Down, Home and End then move over the rows that
    // can be chosen (past the last comes the first), Enter and Space choose.
    // `opens` and `nested` are for a menu with levels: Right goes into a row
    // that opens one, Left goes back out. `lead` is how many rows come before
    // a level's own (its Back row): the arrows reach them, but a level opened
    // from the keyboard starts on the first row after them. `reveal` is for a
    // menu that scrolls.
    property int count: 0
    property int lead: 0
    property var selectable: (index) => true
    property var activate: (index) => {}
    property var opens: (index) => false
    property bool nested: false
    property var reveal: (index) => {}

    // The one lit row, or -1: where the keyboard is, or the pointer, whichever
    // moved last.
    property int selected: -1
    // A level opened from the keyboard starts on its first row, once it has rows.
    property bool pickFirst: false

    // A row calls this when the pointer comes onto it and when it leaves.
    function hover(index, inside) {
        if (inside) {
            win.pickFirst = false;
            win.selected = index;
        } else if (win.selected === index) {
            win.selected = -1;
        }
    }

    function move(index) {
        win.pickFirst = false;
        win.selected = index;
        if (index >= 0)
            win.reveal(index);
    }

    // The next row that can be chosen after `from`, going `by` (1 or -1) and
    // around the end; -1 when there is none.
    function step(from, by) {
        for (let n = 0, i = from; n < win.count; n++) {
            i = (i + by + win.count) % win.count;
            if (win.selectable(i))
                return i;
        }
        return -1;
    }

    function choose() {
        const index = win.selected;
        if (index < 0 || index >= win.count || !win.selectable(index))
            return;
        const opening = win.opens(index);
        win.activate(index);
        if (opening) {
            win.pickFirst = true;
            win.settle();
        }
    }

    function settle() {
        if (win.pickFirst && win.count > win.lead)
            win.move(win.step(win.lead - 1, 1));
    }

    onCountChanged: win.settle()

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
        top: (Theme.isFramed || win.screenCorner) ? 0 : Theme.barMarginTop
        left: (Theme.isFramed || win.screenCorner) ? 0 : Theme.barMarginSide
    }
    exclusionMode: ExclusionMode.Ignore
    // On the bar's layer a menu is above the bar because it is shown later.
    WlrLayershell.layer: win.menuLayer
    WlrLayershell.namespace: "skua-menu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: {
        // Each opening starts with no row lit.
        win.pickFirst = false;
        win.selected = -1;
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
        // One press, one step: a held key does not run through every level,
        // and does not choose twice.
        Keys.onEscapePressed: (event) => {
            if (!event.isAutoRepeat)
                win.back();
        }
        Keys.onPressed: (event) => {
            const held = event.isAutoRepeat;
            switch (event.key) {
            case Qt.Key_Down:
                win.move(win.step(win.selected, 1));
                break;
            case Qt.Key_Up:
                win.move(win.step(win.selected < 0 ? win.count : win.selected, -1));
                break;
            case Qt.Key_Home:
                win.move(win.step(-1, 1));
                break;
            case Qt.Key_End:
                win.move(win.step(win.count, -1));
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                if (!held)
                    win.choose();
                break;
            case Qt.Key_Right:
                if (!held && win.selected >= 0 && win.opens(win.selected))
                    win.choose();
                break;
            case Qt.Key_Left:
                if (!held && win.nested)
                    win.back();
                break;
            default:
                return;
            }
            event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: win.visible = false
            onWheel: win.visible = false
        }
    }
}
