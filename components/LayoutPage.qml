import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import "../singletons"

// The bar's layout editor, as the "Layout" tab: one column per group, with every
// pill as a row you can drag between them or switch off. Each change reaches the
// bar at once and is written to bar.json.
//
// The tab's own keyboard handling (Esc, initial focus) lives in SettingsWindow;
// this item only fills whatever space the window gives it.
Item {
    id: page

    anchors.fill: parent

    // Drag state. Positions are in window coordinates; the layout only
    // changes on release, so the delegate survives the whole drag.
    property string dragId: ""
    property point dragPos

    readonly property var columns: [leftCol, centerCol, rightCol]

    // Why a pill that is switched on is not on the bar right now, by pill id;
    // no entry while it is there. A row shows it after the pill's name, because
    // the switch alone would read as "this is on the bar". These are the
    // conditions BarContent.qml, Microphone.qml, KeyboardPill.qml and
    // Battery.qml hide the pills by; the window title comes and goes with the
    // focused window and needs no word.
    readonly property bool hasBattery: String(Quickshell.env("SKUA_BATTERY_MOCK") || "") !== ""
        || (UPower.displayDevice !== null && UPower.displayDevice.ready && UPower.displayDevice.isPresent
            && (UPower.displayDevice.isLaptopBattery || UPower.displayDevice.powerSupply))
    readonly property var reasons: {
        const why = {};
        if (!Weather.available)
            why.weather = "No data yet";
        if (Popups.pickPlayer(Mpris.players.values || []) === null)
            why.media = "No player";
        if (!Poke.available)
            why.poke = Tern.installed ? "Not running" : "Needs Tern";
        if (!Updates.available)
            why.updates = Updates.supported ? "Up to date" : "Needs pacman";
        if (!(Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio))
            why.mic = "No microphone";
        if (!(Compositor.keyboardLayouts.length > 0 && Compositor.shortKeyboardLayout !== ""))
            why.keyboard = "No layouts";
        if (!page.hasBattery)
            why.battery = "No battery";
        if (SystemTray.items.values.length === 0)
            why.tray = "Empty";
        if (!Tern.installed)
            why.tern = "Not installed";
        for (let i = 0; i < Plugins.loaded.length; i++) {
            const plugin = Plugins.loaded[i];
            if (!plugin.available)
                why[plugin.pluginId] = plugin.reason || "Not available";
        }
        // A pill that a bar leaves out for want of room (BarContent.fit): on
        // every screen, or on the ones named.
        const crowded = {};
        for (const screen in BarConfig.noRoom) {
            for (const id of BarConfig.noRoom[screen])
                (crowded[id] = crowded[id] || []).push(screen);
        }
        for (const id in crowded)
            why[id] = crowded[id].length >= Quickshell.screens.length ? "No room" : "No room on " + crowded[id].join(", ");
        return why;
    }

    function beginDrag(id) {
        page.dragId = id;
    }

    function dragMove(scenePos) {
        page.dragPos = scenePos;
        const t = page.dropTarget(scenePos);
        for (const col of page.columns)
            col.dropIndex = (t && t.side === col.side) ? t.index : -1;
    }

    function endDrag() {
        const t = page.dropTarget(page.dragPos);
        if (t && page.dragId !== "")
            BarConfig.movePill(page.dragId, t.side, t.index);
        page.dragId = "";
        for (const col of page.columns)
            col.dropIndex = -1;
    }

    // Which group the pointer is over, and the slot inside it the pill would
    // land in. A point outside every column — the gaps, the margins, outside
    // the window — cancels the drop.
    function dropTarget(scenePos) {
        for (const col of page.columns) {
            const p = col.mapFromItem(null, scenePos.x, scenePos.y);
            if (p.x >= 0 && p.x <= col.width && p.y >= 0 && p.y <= col.dropBottom)
                return { side: col.side, index: col.indexAt(scenePos) };
        }
        return null;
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
            text: "Bar layout"
            color: Theme.t1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeHead
            font.bold: true
        }

        Text {
            textFormat: Text.PlainText
            text: "Drag a pill to move it. Click it to show or hide it."
            color: Theme.t2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }
    }

    // Reset also switches every hidden pill back on, and nothing undoes it: it
    // asks for a second press within three seconds, as Forget does in the
    // quick settings.
    Chip {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 24
        anchors.topMargin: 20
        text: resetArm.running ? "Reset and show all?" : "Reset layout"
        armed: resetArm.running
        onClicked: {
            if (resetArm.running) {
                resetArm.stop();
                BarConfig.resetLayout();
            } else {
                resetArm.restart();
            }
        }
    }

    Timer {
        id: resetArm
        interval: 3000
    }

    Row {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 16
        anchors.bottomMargin: 20
        spacing: 16

        SettingsColumn {
            id: leftCol
            side: "left"
            title: "Left"
            page: page
            width: (body.width - 32) / 3
            height: body.height
        }

        SettingsColumn {
            id: centerCol
            side: "center"
            title: "Middle"
            page: page
            width: (body.width - 32) / 3
            height: body.height
        }

        SettingsColumn {
            id: rightCol
            side: "right"
            title: "Right"
            page: page
            width: (body.width - 32) / 3
            height: body.height
        }
    }

    // Rides under the pointer during a drag, styled like a row so it reads
    // as the pill itself being carried.
    Rectangle {
        id: ghost
        visible: page.dragId !== ""
        width: leftCol.width
        height: leftCol.rowHeight
        radius: Theme.raised ? Theme.radiusControl : Theme.isFramed ? Theme.itemRadius : Theme.pillRadius
        color: Theme.popBg
        border.width: 1
        border.color: Theme.accent
        z: 10

        readonly property point at: page.mapFromItem(null, page.dragPos.x, page.dragPos.y)

        x: at.x - width / 2
        y: at.y - height / 2

        Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: BarConfig.pillNames[page.dragId] || ""
            color: Theme.t1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.bold: true
        }
    }
}
