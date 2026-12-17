pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Which of the bar's popups is open — "calendar", "quick" (quick settings),
// "media", "notifications" (the notification centre), "overflow" (the pills
// the bar has no room for), a plugin's id (its view, singletons/Plugins.qml)
// or "" — and on which screen. One at a time: opening one closes the others
// and the launcher. Each bar shows a popup only when `screenName` is its own
// screen.
Singleton {
    id: root

    property string open: ""
    property string screenName: ""
    // The names `open` takes for the bar's own popups. A plugin's view is open
    // under the plugin's id, so no plugin can have one of these as its id.
    readonly property var ownNames: ["calendar", "quick", "media", "notifications", "overflow"]
    // Selected MPRIS player's dbusName when multiple players are active.
    property string preferredPlayer: ""
    // Active bottom-docked OSD spans by key ("volume" / "brightness" / "notice") -> { screenName, spanWidth }.
    property var osdDocks: ({})
    // Where each screen's open Frame drawer rests, by screen name:
    // { left, right, bottom } in that screen's pixels. The toasts keep clear
    // of it. Its resting place, not its shape while it moves.
    property var drawers: ({})

    function reportDrawer(screenName, rect) {
        if (!screenName)
            return;
        const old = root.drawers[screenName];
        if (!rect && !old)
            return;
        if (rect && old && old.left === rect.left && old.right === rect.right && old.bottom === rect.bottom)
            return;
        const next = Object.assign({}, root.drawers);
        if (rect)
            next[screenName] = rect;
        else
            delete next[screenName];
        root.drawers = next;
    }

    function drawerOn(screenName) {
        return root.drawers[screenName] || null;
    }

    function reportOsdDock(key, screenName, active, spanWidth) {
        const prev = root.osdDocks || {};
        const next = Object.assign({}, prev);
        if (active && screenName !== "" && spanWidth > 0) {
            const existing = prev[key];
            if (existing && existing.screenName === screenName && existing.spanWidth === spanWidth)
                return;
            next[key] = { screenName: screenName, spanWidth: spanWidth };
        } else {
            if (!(key in prev))
                return;
            delete next[key];
        }
        root.osdDocks = next;
    }

    function osdDockSpan(screenName) {
        if (!screenName)
            return 0;
        let maxSpan = 0;
        const docks = root.osdDocks || {};
        const keys = Object.keys(docks);
        for (let i = 0; i < keys.length; i++) {
            const d = docks[keys[i]];
            if (d && d.screenName === screenName && d.spanWidth > maxSpan)
                maxSpan = d.spanWidth;
        }
        return maxSpan;
    }

    function pickPlayer(players) {
        if (!players || players.length === 0)
            return null;
        if (root.preferredPlayer !== "") {
            for (let i = 0; i < players.length; i++) {
                if (players[i] && players[i].dbusName === root.preferredPlayer)
                    return players[i];
            }
        }
        let first = null;
        for (let i = 0; i < players.length; i++) {
            const p = players[i];
            if (!first)
                first = p;
            if (p && p.isPlaying)
                return p;
        }
        return first;
    }

    // How many pills each screen's bar has no room for (the N of its "+N"
    // pill), by screen name; a screen with none is not listed. The card under
    // that pill holds them, and has nothing to show where there are none.
    property var leftOut: ({})
    function reportLeftOut(screenName, count) {
        if (!screenName || (root.leftOut[screenName] || 0) === count)
            return;
        const next = Object.assign({}, root.leftOut);
        if (count > 0)
            next[screenName] = count;
        else
            delete next[screenName];
        root.leftOut = next;
    }

    // Opens `name` on `screenName`, or closes it when it is open there already.
    // Returns "" when it did so, else why it did nothing (an IPC call reports
    // that).
    function toggle(name, screenName) {
        if (root.open === name && root.screenName === screenName) {
            root.open = "";
            return "";
        }
        // A click can only ask for the card while its "+N" pill is there; a
        // keybind can ask at any time.
        if (name === "overflow" && !root.leftOut[screenName])
            return "the bar on " + screenName + " has room for every pill";
        // The media card only shows while there is a player. Asked for without
        // one (over IPC; the pill is hidden then), "media" would be open with
        // nothing to see, and the card would appear by itself whenever a player
        // started.
        if (name === "media" && root.pickPlayer(Mpris.players.values || []) === null)
            return "no media player is running";
        // The same under a fullscreen window (a keybind still works there):
        // the bar and its popups are hidden beneath it, so the popup would be
        // open unseen and show up when the window left fullscreen. Not in
        // niri's overview, which shows the bar over that window.
        if (Compositor.isOutputCovered(screenName))
            return "a fullscreen window covers " + screenName;
        if (Launcher.open)
            Launcher.close();
        if (root.menu)
            root.menu.visible = false;
        root.screenName = screenName;
        root.open = name;
        return "";
    }

    function close() {
        root.open = "";
        if (root.menu)
            root.menu.visible = false;
    }

    // The right-click menu that is open (a MenuWindow), or null. A menu has
    // the keyboard and the whole screen's clicks, as a popup has: whatever
    // closes a popup closes it, and the two are never open together.
    property var menu: null
    readonly property string menuScreenName: (root.menu && root.menu.screenInfo) ? root.menu.screenInfo.name : ""
    // The screen of whichever is open, or "".
    readonly property string busyScreenName: root.open !== "" ? root.screenName : root.menuScreenName

    function menuShown(menu) {
        root.open = "";
        if (Launcher.open)
            Launcher.close();
        if (root.menu && root.menu !== menu)
            root.menu.visible = false;
        root.menu = menu;
    }

    function menuHidden(menu) {
        if (root.menu === menu)
            root.menu = null;
    }

    Connections {
        target: BarConfig
        function onLookChanged() {
            root.close();
        }
    }

    // The windows the compositor last listed, by id.
    property var windowIds: ({})

    Connections {
        target: Compositor
        // The signal's own value, not Compositor.isOutputCovered(): that reads
        // fullscreenOutputs, which may not have caught up yet here.
        function onFullscreenChanged(output, isFullscreen) {
            if (isFullscreen && !Compositor.overviewOpen && root.busyScreenName !== "" && root.busyScreenName === output)
                root.close();
        }
        // A popup opened in niri's overview over a fullscreen window would be
        // hidden beneath it once the overview closes.
        function onOverviewOpenChanged() {
            if (root.busyScreenName !== "" && Compositor.isOutputCovered(root.busyScreenName))
                root.close();
        }
        // A window that opens under an open popup would get no keys: a Frame
        // drawer, a Pills card or a menu keeps the keyboard (Exclusive) and
        // the whole screen's input, so even the first click on the window
        // would only close it.
        // So a new window closes the popup, whatever opened it: a pill, a
        // keybind, a tray icon or another program.
        function onWindowsChanged() {
            const ids = {};
            let appeared = false;
            for (const w of Compositor.windows) {
                ids[w.id] = true;
                if (!(w.id in root.windowIds))
                    appeared = true;
            }
            root.windowIds = ids;
            if (appeared)
                root.close();
        }
    }

    // A screen object by output name; the first screen if there is no such name.
    function screenNamed(name) {
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i].name === name)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    // The output the compositor has focused, else the first screen's name.
    function focusedScreenName() {
        const name = Compositor.focusedOutput();
        if (name !== "")
            return name;
        const list = Quickshell.screens;
        return list.length > 0 ? list[0].name : "";
    }
}
