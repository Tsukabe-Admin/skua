import QtQuick
import Quickshell
import "../singletons"

// Tray menu rendered in QML from a DBusMenu handle.
//
// Why not QsMenuAnchor / SystemTrayItem.display()? Those render a Qt QMenu
// widget whose popup QtWayland can only attach to xdg_surface parents; a
// layer-shell panel (this bar) is not one, so the popup silently fails with
// "popup is not an xdg_popup". Rendering the menu ourselves works everywhere.
//
// The window, the click outside that closes it and the keys are MenuWindow's.
// Esc goes one level back in a submenu and closes the menu at the top, as the
// Back row does; Right goes into a submenu and Left back out of it. In a
// submenu the Back row is row 0 and the entries follow it, so Up from the
// first entry (or Home) reaches it and Enter there goes back.
//
// Placement: the card is drawn in window coordinates — under the clicked tray
// icon, with its top just below the bar (`Theme.barHeight`) — instead of being
// anchored at the icon's top-left, which used to cover the bar's right end.
//
// Submenus drill down in place, with a Back row. Every level keeps its own
// QsMenuOpener: Quickshell frees a menu, and every entry in it, as soon as
// its last opener lets go, so a single opener moved from a menu to one of its
// submenus freed that submenu's own entry on the way and showed it empty.
MenuWindow {
    id: menu

    // The openers, the tray item's menu first, then each submenu on the way down.
    property var levels: []
    readonly property var current: menu.levels.length > 0 ? menu.levels[menu.levels.length - 1] : null
    // The entries of the level that is shown, separators among them.
    readonly property var entries: menu.current ? menu.current.children.values : []
    // The clicked tray icon; the card is positioned relative to it.
    property Item anchorItem: null

    Component {
        id: openerComponent

        QsMenuOpener {}
    }

    // Read again at every opening, like the other popups: mapToItem() is a plain
    // call, so without `visible` in the binding the card would keep the place
    // the icon had the first time, however far the icon has moved since.
    readonly property point anchorPos: (menu.visible && menu.anchorItem)
        ? menu.anchorItem.mapToItem(null, 0, 0) : Qt.point(0, 0)

    function openFor(handle, item) {
        menu.closeLevels();
        menu.push(handle);
        menu.anchorItem = item;
        menu.visible = true;
    }

    function push(handle) {
        menu.levels = menu.levels.concat([openerComponent.createObject(menu, { menu: handle })]);
    }

    function pop() {
        if (menu.levels.length < 2) {
            menu.visible = false;
            return;
        }
        const left = menu.levels[menu.levels.length - 1];
        const from = left.menu;
        menu.levels = menu.levels.slice(0, -1);
        left.destroy();
        // Back on the row the level was opened from.
        for (let i = 0; i < menu.entries.length; i++) {
            if (menu.entries[i] === from)
                menu.move(i + menu.lead);
        }
    }

    // Rows are numbered with the Back row first where there is one: row
    // `lead` is the first entry.
    function entryAt(row) {
        return row < menu.lead ? null : menu.entries[row - menu.lead];
    }

    function usable(row) {
        const entry = menu.entryAt(row);
        return !!entry && !entry.isSeparator && entry.enabled;
    }

    lead: menu.nested ? 1 : 0
    count: menu.entries.length + menu.lead
    selectable: (row) => row < menu.lead || menu.usable(row)
    opens: (row) => menu.usable(row) && menu.entryAt(row).hasChildren
    nested: menu.levels.length > 1
    activate: (row) => {
        if (row < menu.lead) {
            menu.pop();
            return;
        }
        if (!menu.usable(row))
            return;
        const entry = menu.entryAt(row);
        if (entry.hasChildren) {
            menu.push(entry);
        } else {
            // Activate through QsMenuEntry's QML-visible `triggered` signal
            // (calling it emits it); DBusMenuItem's sendTriggered() is a
            // private C++ slot, invisible to QML, so guarding on it made every
            // entry click a silent no-op.
            entry.triggered();
            menu.visible = false;
        }
    }
    // Row heights: for the rows, and for scrolling one into view.
    readonly property int rowHeight: 30
    readonly property int separatorHeight: 9
    readonly property int backHeight: 28

    // Worked out from the entries and not from where the rows are: right after
    // a level change the rows exist but are not laid out yet, and the card
    // still has the height of the level it left.
    reveal: (row) => {
        const back = menu.lead * menu.backHeight;
        let top = back;
        let all = back;
        for (let i = 0; i < menu.entries.length; i++) {
            const h = menu.entries[i].isSeparator ? menu.separatorHeight : menu.rowHeight;
            if (i < row - menu.lead)
                top += h;
            all += h;
        }
        const view = Math.min(all, menu.spanHeight - card.restY - card.bottomPad - 16);
        let y = scroll.contentY;
        if (top <= back)
            y = 0;   // the Back row, or the first entry: the Back row above it shows too
        else if (top < y)
            y = top;
        else if (top + menu.rowHeight > y + view)
            y = top + menu.rowHeight - view;
        scroll.contentY = Math.max(0, Math.min(y, all - view));
    }

    // Deepest first: a submenu is let go before the menu that owns it.
    function closeLevels() {
        const old = menu.levels;
        menu.levels = [];
        for (let i = old.length - 1; i >= 0; i--)
            old[i].destroy();
    }

    back: () => menu.pop()

    // The icon's program has gone: its menu goes too.
    onAnchorItemChanged: {
        if (!menu.anchorItem)
            menu.visible = false;
    }

    readonly property int cardWidth: 280
    // As tall as its entries, but never past the bottom of the screen: a longer
    // menu (a clipboard manager's history, a crowded Wi-Fi list) scrolls inside
    // the card, so its last entries can still be reached.
    readonly property int cardHeight: Math.max(0, Math.min(content.implicitHeight + 16,
        menu.spanHeight - card.restY - card.bottomPad))

    // Each level (a submenu, Back to its parent) starts at its top, with no
    // row lit: a row number means nothing in another level.
    onCurrentChanged: {
        scroll.contentY = 0;
        menu.selected = -1;
    }

    onVisibleChanged: {
        if (!menu.visible)
            menu.closeLevels();
    }

    Rectangle {
        id: card

        property real slideOffset: 0
        property real revealOpacity: 1

        Connections {
            target: menu
            function onVisibleChanged() {
                if (menu.visible)
                    menuReveal.restart();
            }
        }

        ParallelAnimation {
            id: menuReveal
            NumberAnimation {
                target: card
                property: "revealOpacity"
                from: 0
                to: 1
                duration: Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
            NumberAnimation {
                target: card
                property: "slideOffset"
                from: -6
                to: 0
                duration: Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        readonly property int edgePad: Theme.isFramed ? (Theme.frameThickness + 6) : 0
        // Where the card rests (it slides in from 6 px above), and the gap it
        // keeps from the bottom of the screen: the frame there, else the bar's
        // own top margin.
        readonly property real restY: Theme.isFramed ? (Theme.barHeight + 6) : (Theme.barHeight + 4)
        readonly property int bottomPad: Theme.isFramed ? card.edgePad : Theme.barMarginTop
        x: Math.max(edgePad, Math.min(menu.anchorPos.x, menu.spanWidth - width - edgePad))
        y: card.restY + card.slideOffset
        width: menu.cardWidth
        height: menu.cardHeight
        opacity: card.revealOpacity
        color: Theme.popBg
        radius: Theme.isFramed ? Theme.radiusCard : Theme.itemRadius
        border.width: 1
        border.color: Theme.rim

        // Presses on the card's own padding (the 8px top margin, the gaps
        // between rows), a right or middle click on a row, and the wheel over a
        // menu that does not scroll must not count as "outside": this no-op
        // area grabs them before they reach MenuWindow's. Row TapHandlers sit
        // above it.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            clip: true
            interactive: scroll.contentHeight > scroll.height
            contentWidth: scroll.width
            contentHeight: content.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: content
                width: scroll.width

                Item {
                    id: backRow
                    visible: menu.levels.length > 1
                    width: parent.width
                    height: visible ? menu.backHeight : 0

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: Theme.isFramed ? Math.max(4, Theme.itemRadius - 4) : 6
                        color: (menu.lead > 0 && menu.selected === 0) ? Theme.hover : "transparent"
                    }

                    Text {
                        textFormat: Text.PlainText
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: "‹  Back"
                        color: Theme.t3
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                    }

                    // Not once the row is gone: at the top level row 0 is
                    // an entry, and this row hiding must not put its light out.
                    HoverHandler {
                        onHoveredChanged: {
                            if (menu.lead > 0)
                                menu.hover(0, hovered);
                        }
                    }

                    TapHandler {
                        onTapped: menu.pop()
                    }
                }

                Repeater {
                    model: menu.current ? menu.current.children : null

                    delegate: Item {
                        id: entryRow
                        required property var modelData
                        required property int index
                        // Its number among the rows: after the Back row, where there is one.
                        readonly property int row: entryRow.index + menu.lead

                        width: content.width
                        height: entryRow.modelData.isSeparator ? menu.separatorHeight : menu.rowHeight

                        Rectangle {
                            visible: !entryRow.modelData.isSeparator
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: Theme.isFramed ? Math.max(4, Theme.itemRadius - 4) : 6
                            color: (menu.selected === entryRow.row && entryRow.modelData.enabled) ? Theme.hover : "transparent"
                        }

                        Rectangle {
                            visible: entryRow.modelData.isSeparator
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            height: 1
                            color: Theme.l3
                        }

                        Text {
                            textFormat: Text.PlainText
                            visible: !entryRow.modelData.isSeparator
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            text: entryRow.modelData.checkState !== Qt.Unchecked ? "✔" : ""
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                        }

                        Text {
                            textFormat: Text.PlainText
                            visible: !entryRow.modelData.isSeparator
                            anchors.left: parent.left
                            anchors.leftMargin: 36
                            anchors.right: arrowText.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: entryRow.modelData.text
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            color: entryRow.modelData.enabled ? Theme.t1 : Theme.t4
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                        }

                        Text {
                            textFormat: Text.PlainText
                            id: arrowText
                            visible: !entryRow.modelData.isSeparator
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: entryRow.modelData.hasChildren ? "❯" : ""
                            color: Theme.t3
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (!hovered || menu.usable(entryRow.row))
                                    menu.hover(entryRow.row, hovered);
                            }
                        }

                        TapHandler {
                            onTapped: menu.activate(entryRow.row)
                        }
                    }
                }
            }
        }
    }
}
