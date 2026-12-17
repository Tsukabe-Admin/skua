import QtQuick
import Quickshell.Services.SystemTray
import "../singletons"
import "../singletons/pillfit.js" as PillFit

// All the bar's pills and those of the plugins, their layout rows, and group
// islands for one screen.
// Owned inside ScreenBarShell so timers, sockets, and pill objects stay alive
// when hot-swapping between Pills and Frame hosts.
//
// Which pill sits in which of the three rows, and in what order, comes from
// BarConfig.layout; hidden pills stay alive in pillStore, and so do the ones
// that have nothing to show. The ones the bar has no room for (`fit`) are in
// overflowBox, which the card under their marker shows.
// Reparenting keeps the pill objects themselves, so their timers, sockets and
// scroll state survive a move — the rows hold no children of their own, but
// for the marker of the pills left out.
Item {
    id: content

    required property var screenInfo
    required property string screenName

    signal pokeMenuRequested(Item anchorItem)
    signal ternLaunchRequested(Item anchorItem)

    property Item calPreferredAnchor: null
    property Item quickPreferredAnchor: null

    width: parent ? parent.width : 0
    height: parent ? parent.height : Theme.barHeight

    // A crowded row turns into one island: see components/PillRow.qml and
    // components/GroupBackground.qml. The backgrounds come first so the pills
    // paint on top of them.
    GroupBackground { row: leftRow }
    GroupBackground { row: centerRow }
    GroupBackground { row: rightRow }

    PillRow {
        id: leftRow
        snap: content.fit.tight
        anchors.left: parent.left
        anchors.leftMargin: Theme.barPadding
        anchors.verticalCenter: parent.verticalCenter
    }

    PillRow {
        id: centerRow
        // Keep the centre group between the side groups. On a wide bar this is
        // exactly the centred position; on a narrow output — or when the tray
        // grows — it slides instead of drawing pills on top of the right group.
        // `fit` sees to it that the three groups have the room for that.
        snap: content.fit.tight
        readonly property real preferredX: (content.width - width) / 2
        readonly property real leftLimit: leftRow.x + leftRow.width + Theme.pillSpacing
        readonly property real rightLimit: rightRow.x - width - Theme.pillSpacing
        x: Math.max(leftLimit, Math.min(preferredX, rightLimit))
        anchors.verticalCenter: parent.verticalCenter
    }

    PillRow {
        id: rightRow
        snap: content.fit.tight
        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        anchors.verticalCenter: parent.verticalCenter

        // Stands in for the pills the bar has no room for (`fit`): it says how
        // many, and a click opens the card that holds them (the "overflow"
        // popup, views/OverflowView.qml). A right-click opens the Layout tab,
        // which names them and is where a pill is moved or switched off. Not a
        // pill of the layout: it is this group's own first child, never moved,
        // and applyLayout puts the layout's pills after it. The count is the
        // item's: inside a Pill, `content` is the Pill's own.
        Pill {
            id: morePill
            visible: moreItem.count > 0
            BarItem {
                id: moreItem
                readonly property int count: content.placedOut.length
                text: "+" + moreItem.count
                fg: Theme.t2
                onClicked: Popups.toggle("overflow", content.screenName)
                onRightClicked: content.openSettings("layout")
            }
        }
    }

    // Where every pill is declared, and where the hidden ones stay. Invisible,
    // so a pill parked here costs nothing on screen; assigning an Item's
    // `parent` appends it, which is what gives each row the layout's order.
    Item {
        id: pillStore
        visible: false

        Pill {
            id: launcherPill
            IconButton {
                text: "󰣇"
                fg: Theme.accent
                action: () => Launcher.toggleFrom(content.screenName, launcherPill, "all")
                rightAction: () => content.openSettings("layout")
            }
        }

        Pill {
            id: workspacesPill
            Workspaces {
                output: content.screenName
            }
        }

        Pill {
            id: titlePill
            present: titleItem.hasWindow
            squeezable: titleItem
            optional: true
            WindowTitle {
                id: titleItem
                output: content.screenName
            }
        }

        Pill {
            id: clockPill
            Clock {
                onClicked: {
                    content.calPreferredAnchor = clockPill;
                    Popups.toggle("calendar", content.screenName);
                }
            }
        }

        Pill {
            id: weatherPill
            present: Weather.available
            WeatherPill {
                id: weatherItem
                onClicked: {
                    content.calPreferredAnchor = weatherPill;
                    Popups.toggle("calendar", content.screenName);
                }
            }
        }

        Pill {
            id: mediaPill
            present: mediaItem.hasPlayer
            squeezable: mediaItem
            MprisPill {
                id: mediaItem
                onClicked: Popups.toggle("media", content.screenName)
            }
        }

        // PokeToken: companion sprite + usage/limit parts (hidden until the
        // engine has written a status.json, so a missing plugin costs no space).
        Pill {
            id: pokePill
            present: Poke.available
            PokePill {
                launch: () => {
                    Compositor.focusMonitor(content.screenName);
                    Poke.open("");
                }
                menuRequested: (item) => content.pokeMenuRequested(item)
            }
        }

        Pill {
            id: updatesPill
            present: Updates.available
            UpdatesPill {
                id: updatesItem
                onClicked: {
                    Compositor.focusMonitor(content.screenName);
                    Updates.runUpdate();
                }
            }
        }

        Pill {
            id: resourcesPill
            Resources {}
        }

        Pill {
            id: networkPill
            Network {}
        }

        // A little ambient ASCII animation; click for the next piece, right-click for its settings.
        Pill {
            id: asciiPill
            AsciiPill {}
        }

        Pill {
            id: volumePill
            Volume {}
        }

        Pill {
            id: micPill
            present: micItem.available
            Microphone {
                id: micItem
            }
        }

        Pill {
            id: keyboardPill
            present: keyboardItem.available
            KeyboardPill {
                id: keyboardItem
            }
        }

        Pill {
            id: batteryPill
            present: batteryItem.available
            Battery {
                id: batteryItem
                onClicked: {
                    content.quickPreferredAnchor = batteryPill;
                    Popups.toggle("quick", content.screenName);
                }
            }
        }

        Pill {
            id: trayPill
            present: SystemTray.items.values.length > 0
            Tray {
                screenInfo: content.screenInfo
            }
        }

        Pill {
            id: toolsPill
            IconButton {
                text: "󰸉"
                fg: Theme.t2
                action: () => content.openSettings("wallpaper")
            }
            // niri's own hotkey overlay; Hyprland has none.
            IconButton {
                visible: Compositor.isNiri
                text: "󰋖"
                fg: Theme.t3
                action: () => Compositor.showHotkeyOverlay()
            }
            IconButton {
                text: "\uf013"
                fg: Theme.t2
                action: () => content.openSettings("layout")
            }
        }

        Pill {
            id: systemPill
            IconButton {
                text: "\uf1de"
                fg: Theme.t2
                action: () => {
                    content.quickPreferredAnchor = systemPill;
                    Popups.toggle("quick", content.screenName);
                }
            }
            // Keep awake is on: shown so it cannot be forgotten; a click ends it.
            IconButton {
                visible: KeepAwake.on
                text: "󰅶"
                fg: Theme.warn
                action: () => KeepAwake.toggle()
            }
            Bell {
                screenName: content.screenName
            }
            IconButton {
                text: "⏻"
                fg: Theme.bad
                action: () => Launcher.toggleFrom(content.screenName, systemPill, "power")
            }
        }

        // Tern pill (shown only when the tern app is installed): right-click moves it to the next group (saved in bar.json).
        Pill {
            id: ternPill
            present: Tern.installed
            TernPill {
                launch: () => content.ternLaunchRequested(ternPill)
                cycleSide: () => BarConfig.cycleTernPillSide()
            }
        }

        // The marker's item (morePill) with two digits: the room `fit` keeps
        // for the marker, known before any pill is left out.
        BarItem {
            id: moreProbe
            text: "+88"
        }

        // The pills the bar has no room for (`fit`), in the layout's order and
        // wrapped into lines. The view of the card under the marker takes it
        // in for as long as that view exists (overflowHost), and shows it when
        // the card is open. The pills in it are the bar's own, and do there
        // what they do on the bar.
        //
        // Each pill's place is worked out from the widest it has been since
        // the card was opened or the pills here last changed, not from how
        // wide it is now. A readout that is a digit wider and narrower again
        // every few seconds would otherwise send the pills after it to the
        // next line and back, from under the pointer. Each opening starts
        // afresh, so that one long title does not keep its room for good.
        Item {
            id: outBox

            // Its pills take keys (Pill.inCard, CardKeys).
            readonly property bool holdsLeftOut: true
            // No wider than this: more pills wrap, and a long media title is
            // cut to it (onFitChanged).
            readonly property real cap: Math.max(120,
                Math.min(420, content.width - 4 * Theme.barPadding, content.overflowRoom))
            // The widest each pill here has been, in their order.
            property var widest: []
            // What the places follow from: how wide each pill is, and the room.
            readonly property string asks: {
                let all = String(outBox.cap);
                for (let i = 0; i < outBox.children.length; i++)
                    all += " " + Math.ceil(outBox.children[i].width);
                return all;
            }

            function place() {
                const gap = Theme.pillSpacing;
                let x = 0;
                let y = 0;
                let line = 0;
                let wide = 0;
                for (let i = 0; i < outBox.children.length; i++) {
                    const pill = outBox.children[i];
                    const room = Math.max(outBox.widest[i] || 0, Math.ceil(pill.width));
                    outBox.widest[i] = room;
                    if (x > 0 && x + room > outBox.cap) {
                        x = 0;
                        y += line + gap;
                        line = 0;
                    }
                    pill.x = x;
                    pill.y = y;
                    x += room + gap;
                    line = Math.max(line, pill.height);
                    wide = Math.max(wide, x - gap);
                }
                outBox.width = wide;
                outBox.height = y + line;
            }

            function placeAfresh() {
                outBox.widest = [];
                outBox.place();
            }

            onAsksChanged: outBox.place()
            onChildrenChanged: outBox.placeAfresh()
            onCapChanged: content.cut()
        }

        // One pill for each plugin (singletons/Plugins.qml), holding what the
        // plugin gives as its `pill`. A click opens the plugin's view, if it
        // has one, as a click on the media pill opens the player.
        Repeater {
            id: pluginPills

            // Inside a Pill the name `content` is the Pill's own (what it
            // holds), not this bar: the delegate reads the screen from here.
            readonly property string screenName: content.screenName

            model: Plugins.loaded
            onItemAdded: content.pluginPillChanges += 1
            onItemRemoved: content.pluginPillChanges += 1

            Pill {
                id: pluginPill

                required property var modelData
                readonly property string pluginId: pluginPill.modelData.pluginId

                present: pluginPill.modelData.available && pluginItem.item !== null

                Loader {
                    id: pluginItem
                    sourceComponent: pluginPill.modelData.pill
                }

                Connections {
                    target: pluginItem.item
                    ignoreUnknownSignals: true

                    function onClicked() {
                        if (pluginPill.modelData.view !== null)
                            Popups.toggle(pluginPill.pluginId, pluginPills.screenName);
                    }
                }
            }
        }
    }

    // What the pills ask for against the room the bar has (pillfit.js): which
    // are cut and which are left out, so that no group is drawn over another.
    // It is worked out from what the pills ask for, never from where they are
    // or whether they show, so the answer cannot change what it was made from.
    // A cut is made at once. A pill that is left out, or comes back, is moved
    // by applyLayout like one that is switched off, and so is one that gets or
    // loses what it shows: also at once, so that no frame shows groups that no
    // longer fit, but never between two pills the plugin Repeater is making
    // (see onPillsChanged).
    //
    // `fitBefore` holds the answer the bar had when it was last at rest, which
    // keeps a pill that went from coming back until there is room to spare
    // (pillfit.js, rule 4). At rest: `fit` has not been worked out again for a
    // quarter of a second. A width that glides has it worked out on every
    // frame, and those answers are not kept: what the bar settles on follows
    // from where it was at rest and where it is now, not from the frames in
    // between. The field is written and the object stays, so `fit` is not
    // worked out again for its own answer.
    readonly property var fitBefore: ({ answer: null })
    Timer {
        id: fitRest
        interval: 250
        onTriggered: content.fitBefore.answer = content.fit
    }
    readonly property var fit: PillFit.fit(content.fitRows(), {
        room: content.width - 2 * Theme.barPadding,
        gap: Theme.pillSpacing,
        spacing: Theme.pillSpacing,
        mergeAt: Theme.isFramed ? Infinity : Theme.pillMergeThreshold,
        mark: moreProbe.implicitWidth + 2 * Theme.pillPaddingSide,
        slack: 2 * Theme.fontSize
    }, content.fitBefore.answer)
    // Cuts each pill to what `fit` gives it: on the bar to its cap, in
    // overflowBox to the box's width.
    function cut() {
        for (const id in content.pills)
            content.pills[id].squeeze(content.fit.out.indexOf(id) !== -1 ? outBox.cap : content.fit.caps[id]);
    }
    onFitChanged: {
        fitRest.restart();
        content.cut();
        if (content.placement() === content.placed)
            return;
        for (let i = 0; i < pluginPills.count; i++) {
            if (!pluginPills.itemAt(i)) {
                Qt.callLater(content.applyLayout);
                return;
            }
        }
        content.applyLayout();
    }
    // What applyLayout last put on the three groups (`placement`), and the
    // pills it left out that the marker stands for.
    property string placed: ""
    property var placedOut: []
    // Whether their card is open on this bar's screen. It has nothing to hold
    // once every pill has room again, and cannot be opened then
    // (Popups.leftOut).
    readonly property bool overflowOpen: Popups.open === "overflow" && Popups.screenName === content.screenName
    onOverflowOpenChanged: {
        if (content.overflowOpen)
            outBox.placeAfresh();
    }
    onPlacedOutChanged: {
        Popups.reportLeftOut(content.screenName, content.placedOut.length);
        if (content.placedOut.length === 0 && content.overflowOpen)
            Popups.close();
    }

    // The pills the bar has no room for, as the card under the marker shows
    // them, and the item of that card's view they are in
    // (views/OverflowView.qml sets it); null while there is no such view.
    readonly property Item overflowBox: outBox
    property Item overflowHost: null
    onOverflowHostChanged: outBox.parent = content.overflowHost !== null ? content.overflowHost : pillStore
    // The room that view has for them: a card or a drawer can be narrower
    // than the bar is wide.
    property real overflowRoom: Infinity

    // Whether pill `id` belongs on the bar when there is no room for the pills
    // `off`: it is switched on and has something to show.
    function onBar(id, off) {
        const pill = content.pills[id];
        return !!pill && pill.present && !BarConfig.isHidden(id) && off.indexOf(id) === -1;
    }

    // Whether pill `id` belongs in overflowBox: it would be on the bar if the
    // bar had room for it (`out`, the pills `fit` leaves out).
    function inOverflow(id, out) {
        return out.indexOf(id) !== -1 && content.onBar(id, []);
    }

    // Whether `pill` is on one of the three groups now, or in overflowBox.
    function isPlaced(pill) {
        return !!pill && (pill.parent === leftRow || pill.parent === centerRow || pill.parent === rightRow
            || pill.parent === outBox);
    }

    // The first of `pills` that is; the last of them when none is.
    function firstPlaced(pills) {
        for (const pill of pills) {
            if (content.isPlaced(pill))
                return pill;
        }
        return pills[pills.length - 1];
    }

    // The pills that belong on the three groups now, and after them those
    // that belong in overflowBox, as one text to compare. A pill that gets
    // something to show while the bar has no room for it changes no group,
    // and still has to be moved and counted.
    function placement() {
        const out = content.fit.out;
        const off = content.fit.gone.concat(out);
        const lists = BarConfig.sides.map((side) => BarConfig.layout[side] || []);
        return lists.map((list) => list.filter((id) => content.onBar(id, off)).join(" ")).join("|")
            + "||" + lists.map((list) => list.filter((id) => content.inOverflow(id, out)).join(" ")).join("|");
    }

    // The pills of each group that have something to show, in the layout's
    // order, with the width each asks for and the least it can be cut to.
    function fitRows() {
        const rows = {};
        for (const side of BarConfig.sides) {
            rows[side] = [];
            const list = BarConfig.layout[side] || [];
            for (let i = 0; i < list.length; i++) {
                const pill = content.pills[list[i]];
                if (pill && pill.present && !BarConfig.isHidden(list[i]))
                    rows[side].push({ id: list[i], width: pill.wantedWidth, min: pill.leastWidth, optional: pill.optional });
            }
        }
        return rows;
    }

    // Goes up with every plugin pill the Repeater makes or removes, which is
    // what tells `pills` to look again (its `count` is the model's from the
    // start, before the pills exist).
    property int pluginPillChanges: 0

    readonly property var pills: {
        const all = Object.assign({}, content.builtinPills);
        content.pluginPillChanges;
        for (let i = 0; i < pluginPills.count; i++) {
            const pill = pluginPills.itemAt(i);
            if (pill)
                all[pill.pluginId] = pill;
        }
        return all;
    }
    // Once the Repeater is done, not after each pill: it stacks every new pill
    // behind the one before, which must still be beside it in pillStore then.
    onPillsChanged: Qt.callLater(content.applyLayout)

    readonly property var builtinPills: ({
        launcher: launcherPill, workspaces: workspacesPill, title: titlePill, clock: clockPill,
        weather: weatherPill, media: mediaPill, poke: pokePill, updates: updatesPill,
        resources: resourcesPill, network: networkPill, ascii: asciiPill, volume: volumePill, mic: micPill,
        keyboard: keyboardPill, battery: batteryPill, tray: trayPill, tools: toolsPill,
        system: systemPill, tern: ternPill
    })

    // The pill a popup opens under. When that pill is not on the bar because
    // the bar has no room for it, the popup opens under the marker, which is
    // where its pill was clicked (in the marker's card).
    function anchorForPopup(name) {
        if (name === "overflow")
            return morePill;
        const pill = content.pillForPopup(name);
        return pill && pill.parent === outBox ? morePill : pill;
    }

    function pillForPopup(name) {
        if (name === "calendar")
            return content.firstPlaced([content.calPreferredAnchor, clockPill, weatherPill]);
        if (name === "media")
            return mediaPill;
        if (name === "quick")
            return content.firstPlaced([content.quickPreferredAnchor, systemPill]);
        if (name === "notifications")
            return systemPill;
        // A plugin's view opens under the plugin's pill.
        if (Plugins.byId(name) !== null)
            return content.pills[name] || null;
        return null;
    }

    function rowFor(side) {
        return side === "left" ? leftRow : side === "center" ? centerRow : rightRow;
    }

    // Visible 0x0 staging item used during applyLayout() so shown pills are
    // pushed onto QtQuick's LIFO dirtyItemList in reverse index order before
    // being appended to their target Row in forward index order.
    Item {
        id: staging
        width: 0
        height: 0
    }

    // Place every pill from BarConfig.layout: on its row when it belongs on the
    // bar (onBar), in overflowBox when the bar has no room for it (inOverflow),
    // in pillStore otherwise. Detaching everything first
    // matters: setting an Item's parent to the one it already has does nothing
    // in Qt, so a pill that only changed slot inside its row would never move.
    // Staging shown pills in reverse order (n-1 .. 0) ensures QtQuick's LIFO
    // dirtyItemList pops them in forward order (0 .. n-1) during scene-graph
    // sync, so each sibling's predecessor QSGNode is already in the row's
    // container node when QSGNode::insertChildNodeAfter runs. The pills of
    // overflowBox are staged with them: its card may be on screen. A pill
    // that was on a lower line of overflowBox would stay that far down on a
    // group, which only sets where its pills are from left to right.
    function applyLayout() {
        const out = content.fit.out;
        const off = content.fit.gone.concat(out);
        for (const side of BarConfig.sides) {
            const list = BarConfig.layout[side] || [];
            for (let i = list.length - 1; i >= 0; i--) {
                const id = list[i];
                const pill = content.pills[id];
                if (!pill)
                    continue;
                pill.y = 0;
                pill.parent = content.onBar(id, off) || content.inOverflow(id, out) ? staging : pillStore;
            }
        }
        for (const id of BarConfig.pillIds) {
            const pill = content.pills[id];
            if (pill && pill.parent !== pillStore && pill.parent !== staging)
                pill.parent = pillStore;
        }
        for (const side of BarConfig.sides) {
            const row = content.rowFor(side);
            const list = BarConfig.layout[side] || [];
            for (let i = 0; i < list.length; i++) {
                const id = list[i];
                if (content.onBar(id, off))
                    content.pills[id].parent = row;
                else if (content.inOverflow(id, out))
                    content.pills[id].parent = outBox;
            }
        }
        content.placed = content.placement();
        content.placedOut = content.fit.out;
        BarConfig.setNoRoom(content.screenName, off);
    }

    // Open the settings page on the screen this bar is on (the compositor places
    // a new window on the focused output, and hovering the bar does not change
    // that), on `tab` — "layout" or "wallpaper".
    function openSettings(tab) {
        Compositor.focusMonitor(content.screenName);
        BarConfig.openSettings(tab);
    }

    Component.onCompleted: {
        applyLayout();
        Launcher.registerPill(content.screenName, launcherPill);
    }
    Component.onDestruction: {
        BarConfig.setNoRoom(content.screenName, []);
        Popups.reportLeftOut(content.screenName, 0);
    }

    Connections {
        target: BarConfig

        function onLayoutChanged() {
            content.applyLayout();
        }

        function onHiddenChanged() {
            content.applyLayout();
        }
    }
}
