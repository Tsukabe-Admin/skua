import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import "../../singletons"
import ".."

// Quick settings body (tiles, sliders, audio devices, power profile, Wi-Fi,
// Bluetooth, links), shared between classic popup and Frame morphing drawer.
// Quick settings: Wi-Fi, Bluetooth, Do Not Disturb, night light, keep awake and
// microphone tiles, screen brightness, sound volume and microphone input
// volume sliders, the sound output and input devices (when there is more than
// one to choose from), the power profile, Wi-Fi networks (connect, with a
// password when one is needed; forget; see WifiNetworks), Bluetooth devices
// (find new ones, pair, connect/disconnect, forget; see BluetoothDevices) and
// links to the full settings apps.
// A tile or slider whose hardware/service is missing is hidden; night light
// without skua-helper says what it needs, and the volume says so when there is
// nothing to play through.
// Everything that is read is Theme.fontSize; the heading is Theme.fontSizeHead.
// Tab moves through the tiles, sliders, rows and buttons (in the Frame look,
// whose drawer holds the keyboard); Space or Enter presses, Left and Right
// move a slider.
Item {
    id: view

    property var screenInfo: null
    property bool active: false

    // ── The keyboard in the device lists ─────────────────────────────────
    // A list here makes all its rows anew when a device joins or leaves it (and
    // when "Show N more" opens it), and the row that held the keyboard goes
    // with the rest. Each row says what it stands for in `rowKey`; the view
    // keeps the key of the focused row, and a new row with that key takes the
    // keyboard back (reclaim). While the key is a list's, that list's rows also
    // keep their places, as they do under the pointer (HeldList).
    property string keyRow: ""
    readonly property Item focusItem: view.Window.activeFocusItem

    onFocusItemChanged: {
        const f = view.focusItem;
        if (f && f.rowKey !== undefined)
            view.keyRow = f.rowKey;
        else if (f && f.activeFocusOnTab)
            view.keyRow = "";
        // Else the focus fell back to the drawer because a row was remade: the
        // key stays, for the new row.
    }

    onActiveChanged: {
        if (!view.active)
            view.keyRow = "";
    }

    function reclaim(row) {
        if (view.keyRow !== "" && row.rowKey === view.keyRow)
            row.forceActiveFocus(Qt.TabFocusReason);
    }

    readonly property var mic: Pipewire.defaultAudioSource
    readonly property bool hasMic: view.mic !== null && view.mic.audio !== null
    readonly property real micVol: view.hasMic ? view.mic.audio.volume : 0
    readonly property bool micMuted: view.hasMic ? view.mic.audio.muted : false

    // Where sound goes now: what the volume slider sets.
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasSink: view.sink !== null && view.sink.audio !== null
    readonly property real sinkVol: view.hasSink ? view.sink.audio.volume : 0
    readonly property bool sinkMuted: view.hasSink ? view.sink.audio.muted : false

    PwObjectTracker {
        objects: [view.sink, view.mic].filter((node) => node !== null && node !== undefined)
    }

    // Sound devices (not the apps' streams): where sound goes, and where it
    // comes from.
    readonly property var sinks: Pipewire.nodes.values.filter((n) =>
        (n.type & PwNodeType.AudioSink) === PwNodeType.AudioSink && !(n.type & PwNodeType.Stream))
    readonly property var sources: Pipewire.nodes.values.filter((n) =>
        (n.type & PwNodeType.AudioSource) === PwNodeType.AudioSource && !(n.type & PwNodeType.Stream))

    function nodeLabel(n) {
        return n.description || n.nickname || n.name;
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property string wifiName: {
        const list = WifiNetworks.list;
        return (list.length > 0 && list[0].connected) ? list[0].name : "";
    }

    // A network's row label: its signal (with a lock when it needs a key), then its name.
    function wifiLabel(n) {
        const level = Math.min(3, Math.floor(n.signalStrength * 4));
        const glyphs = WifiNetworks.secured(n)
            ? ["󰤠", "󰤣", "󰤦", "󰤩"]
            : ["󰤟", "󰤢", "󰤥", "󰤨"];
        return glyphs[Math.max(0, level)] + "  " + n.name;
    }

    implicitWidth: 408
    implicitHeight: col.implicitHeight + 32
    width: view.implicitWidth
    height: view.implicitHeight

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: col
        x: 16
        y: 16
        width: view.implicitWidth - 32
        spacing: 12

        Text {
            textFormat: Text.PlainText
            text: "Quick settings"
            color: Theme.t1
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeHead
            font.bold: true
        }

        Grid {
            columns: 2
            spacing: 8

            QsTile {
                visible: WifiNetworks.device !== null
                enabled: Networking.wifiHardwareEnabled
                glyph: "\uf1eb"
                title: "Wi-Fi"
                subtitle: !Networking.wifiEnabled ? "Off" : (view.wifiName || "Not connected")
                on: Networking.wifiEnabled
                onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            }

            QsTile {
                visible: view.adapter !== null
                glyph: "\uf294"
                title: "Bluetooth"
                subtitle: !(view.adapter && view.adapter.enabled) ? "Off"
                    : BluetoothDevices.connectedCount > 0 ? BluetoothDevices.connectedCount + " connected" : "On"
                on: !!(view.adapter && view.adapter.enabled)
                onClicked: view.adapter.enabled = !view.adapter.enabled
            }

            QsTile {
                glyph: "\uf1f6"
                title: "Do not disturb"
                subtitle: Notifications.dnd ? "On" : "Off"
                on: Notifications.dnd
                onClicked: Notifications.toggleDnd()
            }

            // Lit from the setting, not from the screens being warm yet: while
            // the helper starts, or a screen is still waiting, the tile says so
            // instead of reading "Off", where a second click would turn the
            // setting off again.
            QsTile {
                enabled: NightLight.available
                glyph: "\uf186"
                title: "Night light"
                subtitle: !NightLight.available ? "Needs skua-helper"
                    : NightLight.active ? NightLight.temperature + " K"
                    : NightLight.problem !== "" ? NightLight.problem
                    : NightLight.on ? "Starting…" : "Off"
                on: NightLight.available && NightLight.on
                onClicked: NightLight.toggle()
            }

            QsTile {
                glyph: "󰅶"
                title: "Keep awake"
                subtitle: KeepAwake.on ? "Screen stays on" : "Off"
                on: KeepAwake.on
                onClicked: KeepAwake.toggle()
            }

            QsTile {
                visible: view.hasMic
                glyph: view.micMuted ? "󰍭" : "󰍬"
                title: "Microphone"
                subtitle: view.micMuted ? "Muted" : Math.round(view.micVol * 100) + "%"
                on: !view.micMuted
                onClicked: {
                    if (view.hasMic)
                        view.mic.audio.muted = !view.mic.audio.muted;
                }
            }
        }

        // The levels. A slider stops at 100%, unless the level is already
        // above it (set in pavucontrol): then it reaches that far, so a click
        // on it never cuts a boosted level back by itself.
        Column {
            width: parent.width
            spacing: 8

            SectionLabel {
                text: Brightness.available ? "Display and sound" : "Sound"
            }

            LevelRow {
                id: brightness
                visible: Brightness.available
                name: "Brightness"
                from: 0.01
                to: 1.0
                value: Brightness.value
                valueText: Math.round(brightness.shown * 100) + "%"
                onCommitted: (val) => Brightness.set(val)
            }

            LevelRow {
                id: volume
                name: "Volume"
                missing: view.hasSink ? "" : "No output device"
                quiet: view.sinkMuted
                to: Math.max(1.0, view.sinkVol)
                value: view.sinkVol
                valueText: view.sinkMuted ? "Muted" : Math.round(volume.shown * 100) + "%"
                onCommitted: (val) => {
                    if (view.hasSink)
                        view.sink.audio.volume = val;
                }
                onNameTapped: {
                    if (view.hasSink)
                        view.sink.audio.muted = !view.sink.audio.muted;
                }
            }

            LevelRow {
                id: microphone
                visible: view.hasMic
                name: "Microphone"
                quiet: view.micMuted
                to: Math.max(1.0, view.micVol)
                value: view.micVol
                valueText: view.micMuted ? "Muted" : Math.round(microphone.shown * 100) + "%"
                onCommitted: (val) => {
                    if (view.hasMic)
                        view.mic.audio.volume = val;
                }
                onNameTapped: {
                    if (view.hasMic)
                        view.mic.audio.muted = !view.mic.audio.muted;
                }
            }
        }

        // A click makes the device the one in use: Pipewire moves the
        // sound there, and the volume pill and sliders follow it.
        GroupCard {
            visible: view.sinks.length > 1 || view.sources.length > 1

            SectionLabel {
                visible: view.sinks.length > 1
                bottomPadding: 4
                text: "Output"
            }

            Repeater {
                model: view.sinks.length > 1 ? view.sinks : []

                DeviceRow {
                    id: sinkRow
                    required property var modelData
                    readonly property string rowKey: "out " + view.nodeLabel(sinkRow.modelData)

                    Component.onCompleted: view.reclaim(sinkRow)
                    label: view.nodeLabel(sinkRow.modelData)
                    status: sinkRow.modelData === Pipewire.defaultAudioSink ? "In use" : ""
                    statusColor: Theme.accentText
                    onTapped: Pipewire.preferredDefaultAudioSink = sinkRow.modelData
                }
            }

            SectionLabel {
                visible: view.sources.length > 1
                topPadding: view.sinks.length > 1 ? 8 : 0
                bottomPadding: 4
                text: "Input"
            }

            Repeater {
                model: view.sources.length > 1 ? view.sources : []

                DeviceRow {
                    id: sourceRow
                    required property var modelData
                    readonly property string rowKey: "in " + view.nodeLabel(sourceRow.modelData)

                    Component.onCompleted: view.reclaim(sourceRow)
                    label: view.nodeLabel(sourceRow.modelData)
                    status: sourceRow.modelData === Pipewire.defaultAudioSource ? "In use" : ""
                    statusColor: Theme.accentText
                    onTapped: Pipewire.preferredDefaultAudioSource = sourceRow.modelData
                }
            }
        }

        Column {
            visible: Programs.has("power-profiles")
            width: parent.width
            spacing: 8

            SectionLabel {
                text: "Power profile"
            }

            Row {
                spacing: 8

                Chip {
                    text: "Saver"
                    selected: PowerProfiles.profile === PowerProfile.PowerSaver
                    onClicked: PowerProfiles.profile = PowerProfile.PowerSaver
                }

                Chip {
                    text: "Balanced"
                    selected: PowerProfiles.profile === PowerProfile.Balanced
                    onClicked: PowerProfiles.profile = PowerProfile.Balanced
                }

                Chip {
                    visible: PowerProfiles.hasPerformanceProfile
                    text: "Performance"
                    selected: PowerProfiles.profile === PowerProfile.Performance
                    onClicked: PowerProfiles.profile = PowerProfile.Performance
                }
            }
        }

        // A click connects (asking for the password when one is needed),
        // or disconnects the connected network. Forget, on a known network,
        // asks for a second click within three seconds.
        GroupCard {
            visible: WifiNetworks.enabled

            // The list re-sorts as signal strengths change: under the pointer,
            // and while the keyboard is on one of its rows, the rows keep
            // their places (HeldList).
            HoverHandler {
                id: wifiHover
            }

            HeldList {
                id: wifiShown
                source: WifiNetworks.list
                hold: wifiHover.hovered || view.keyRow.startsWith("wifi ")
            }

            SectionLabel {
                bottomPadding: 4
                text: "Wi-Fi networks"
            }

            Text {
                textFormat: Text.PlainText
                visible: WifiNetworks.list.length === 0
                width: parent.width
                height: 32
                leftPadding: 8
                verticalAlignment: Text.AlignVCenter
                text: "Looking for networks…"
                color: Theme.textFaint
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            Repeater {
                model: WifiNetworks.expanded ? wifiShown.items : wifiShown.items.slice(0, 6)

                DeviceRow {
                    id: wifiRow
                    required property var modelData
                    readonly property string rowKey: "wifi " + wifiRow.modelData.name
                    property bool confirming: false

                    Component.onCompleted: view.reclaim(wifiRow)
                    readonly property string failure: WifiNetworks.failures[wifiRow.modelData.name] || ""

                    label: view.wifiLabel(wifiRow.modelData)
                    status: wifiRow.modelData.connected ? "Connected"
                        : wifiRow.modelData.stateChanging ? "Connecting…"
                        : wifiRow.failure !== "" ? wifiRow.failure
                        : !WifiNetworks.supported(wifiRow.modelData)
                            ? (Programs.has("nm-connection-editor") ? "Needs settings" : "Needs nm-connection-editor")
                        : ""
                    statusColor: wifiRow.modelData.connected ? Theme.accentText
                        : (wifiRow.failure !== "" && !wifiRow.modelData.stateChanging) ? Theme.bad : Theme.textSoft
                    actionText: !wifiRow.modelData.known ? "" : wifiRow.confirming ? "Forget?" : "Forget"
                    actionArmed: wifiRow.confirming
                    onTapped: WifiNetworks.activate(wifiRow.modelData, view.screenInfo ? view.screenInfo.name : "")
                    onActionClicked: {
                        if (wifiRow.confirming) {
                            wifiRow.confirming = false;
                            WifiNetworks.forget(wifiRow.modelData);
                        } else {
                            wifiRow.confirming = true;
                            wifiConfirmTimer.restart();
                        }
                    }

                    Timer {
                        id: wifiConfirmTimer
                        interval: 3000
                        onTriggered: wifiRow.confirming = false
                    }
                }
            }

            // Pressed by key, the keyboard goes on to the first row it reveals.
            DeviceRow {
                id: wifiMore
                visible: !WifiNetworks.expanded && WifiNetworks.list.length > 6
                label: "Show " + (WifiNetworks.list.length - 6) + " more"
                labelColor: Theme.textSoft
                onTapped: {
                    if (wifiMore.activeFocus && wifiShown.items.length > 6)
                        view.keyRow = "wifi " + wifiShown.items[6].name;
                    WifiNetworks.expanded = true;
                }
            }
        }

        GroupCard {
            visible: BluetoothDevices.enabled

            // Nearby devices re-sort as they are found and named, and a paired
            // one moves to the top when it connects: under the pointer, and
            // while the keyboard is on one of the rows, the rows keep their
            // places, so a click or a key acts on the device it was aimed at
            // (HeldList).
            HoverHandler {
                id: bluetoothHover
            }

            HeldList {
                id: nearbyShown
                source: BluetoothDevices.nearby
                hold: bluetoothHover.hovered || view.keyRow.startsWith("bt ")
            }

            HeldList {
                id: pairedShown
                source: BluetoothDevices.paired
                hold: bluetoothHover.hovered || view.keyRow.startsWith("bt ")
            }

            Item {
                width: parent.width
                height: findChip.height

                SectionLabel {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bluetooth devices"
                }

                Chip {
                    id: findChip
                    anchors.right: parent.right
                    text: BluetoothDevices.searching ? "Stop" : "Find devices"
                    selected: BluetoothDevices.searching
                    onClicked: BluetoothDevices.search(!BluetoothDevices.searching)
                }
            }

            Text {
                textFormat: Text.PlainText
                visible: BluetoothDevices.paired.length === 0
                width: parent.width
                height: 32
                leftPadding: 8
                verticalAlignment: Text.AlignVCenter
                text: "No devices paired yet"
                color: Theme.textFaint
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            // Paired: a click connects or disconnects; Forget asks for a
            // second click within three seconds. Six are shown until "Show N
            // more" is clicked.
            Repeater {
                model: BluetoothDevices.pairedExpanded ? pairedShown.items : pairedShown.items.slice(0, 6)

                DeviceRow {
                    id: pairedRow
                    required property var modelData
                    readonly property string rowKey: "bt " + pairedRow.modelData.address
                    property bool confirming: false

                    Component.onCompleted: view.reclaim(pairedRow)

                    label: BluetoothDevices.label(pairedRow.modelData)
                    status: (pairedRow.modelData.batteryAvailable
                            ? Math.round(pairedRow.modelData.battery * 100) + "%  " : "")
                        + (pairedRow.modelData.connected ? "Connected"
                            : pairedRow.modelData.state === BluetoothDeviceState.Connecting ? "Connecting…" : "")
                    statusColor: pairedRow.modelData.connected ? Theme.accentText : Theme.textSoft
                    actionText: pairedRow.confirming ? "Forget?" : "Forget"
                    actionArmed: pairedRow.confirming
                    onTapped: BluetoothDevices.toggleConnection(pairedRow.modelData)
                    onActionClicked: {
                        if (pairedRow.confirming) {
                            pairedRow.confirming = false;
                            BluetoothDevices.forget(pairedRow.modelData);
                        } else {
                            pairedRow.confirming = true;
                            confirmTimer.restart();
                        }
                    }

                    Timer {
                        id: confirmTimer
                        interval: 3000
                        onTriggered: pairedRow.confirming = false
                    }
                }
            }

            DeviceRow {
                id: pairedMore
                visible: !BluetoothDevices.pairedExpanded && BluetoothDevices.paired.length > 6
                label: "Show " + (BluetoothDevices.paired.length - 6) + " more"
                labelColor: Theme.textSoft
                onTapped: {
                    if (pairedMore.activeFocus && pairedShown.items.length > 6)
                        view.keyRow = "bt " + pairedShown.items[6].address;
                    BluetoothDevices.pairedExpanded = true;
                }
            }

            Item {
                visible: BluetoothDevices.showNearby
                width: parent.width
                height: 28

                SectionLabel {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    text: "Nearby"
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    visible: BluetoothDevices.searching
                    text: "Searching…"
                    color: Theme.textFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }

            Text {
                textFormat: Text.PlainText
                visible: BluetoothDevices.showNearby && BluetoothDevices.nearby.length === 0
                width: parent.width
                leftPadding: 8
                rightPadding: 8
                wrapMode: Text.WordWrap
                text: "Put the device in pairing mode and it will show up here."
                color: Theme.textFaint
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            // Not paired yet: a click pairs, then the device is trusted and
            // connected and moves up to the paired list. A click while it
            // pairs cancels.
            Repeater {
                model: BluetoothDevices.nearbyExpanded ? nearbyShown.items : nearbyShown.items.slice(0, 6)

                DeviceRow {
                    id: nearbyRow
                    required property var modelData
                    readonly property string rowKey: "bt " + nearbyRow.modelData.address

                    Component.onCompleted: view.reclaim(nearbyRow)
                    readonly property string attempt: BluetoothDevices.stateOf(nearbyRow.modelData)

                    label: BluetoothDevices.label(nearbyRow.modelData)
                    status: nearbyRow.attempt === "pairing" ? (nearbyRow.hovered ? "Cancel" : "Pairing…")
                        : nearbyRow.attempt === "failed" ? "Couldn't pair" : "Pair"
                    statusColor: nearbyRow.attempt === "failed" ? Theme.bad
                        : nearbyRow.attempt === "pairing" ? Theme.textSoft : Theme.accentText
                    onTapped: BluetoothDevices.tapped(nearbyRow.modelData)
                }
            }

            DeviceRow {
                id: nearbyMore
                visible: !BluetoothDevices.nearbyExpanded && BluetoothDevices.nearby.length > 6
                label: "Show " + (BluetoothDevices.nearby.length - 6) + " more"
                labelColor: Theme.textSoft
                onTapped: {
                    if (nearbyMore.activeFocus && nearbyShown.items.length > 6)
                        view.keyRow = "bt " + nearbyShown.items[6].address;
                    BluetoothDevices.nearbyExpanded = true;
                }
            }

            Text {
                textFormat: Text.PlainText
                visible: BluetoothDevices.showNearby && BluetoothDevices.anyFailed
                width: parent.width
                topPadding: 4
                leftPadding: 8
                rightPadding: 8
                wrapMode: Text.WordWrap
                text: "Check that the device is still in pairing mode, then click it again."
                    + (!BluetoothAgent.active
                        ? " A device that asks for a PIN code needs skua-helper, Skua's helper program; the README says how to install it."
                        : BluetoothAgent.outdated
                        ? " skua-helper is older than this copy of Skua: install it again (the README says how)."
                        : "")
                color: Theme.textFaint
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }
        }

        Row {
            spacing: 8

            Chip {
                visible: Programs.has("nm-connection-editor")
                text: "Network settings"
                onClicked: {
                    Popups.close();
                    Quickshell.execDetached(["nm-connection-editor"]);
                }
            }

            Chip {
                visible: Programs.has("blueman-manager")
                text: "Bluetooth settings"
                onClicked: {
                    Popups.close();
                    Quickshell.execDetached(["blueman-manager"]);
                }
            }
        }
    }
}
