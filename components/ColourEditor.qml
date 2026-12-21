pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../singletons"
import "../singletons/themesync.js" as Sync
import "../singletons/colourfit.js" as Fit
import "../singletons/looks.js" as Style

FocusScope {
    id: editor
    signal closed

    // Snapshot the All screens choice, never follow a rotation with an old draft.
    property string path: ""
    property string hash: ""
    property var ranked: []
    property string mode: "auto"
    property string scheme: ""
    property real contrast: 0
    property var pins: [null, null, null]
    property int slot: 0
    property bool swapping: false
    property var draft: null
    property string problem: ""
    property int backdrop: 0
    property bool retired: false
    Connections {
        target: Wallpaper
        function onSettingsChanged() {
            if (editor.path && (editor.path !== Wallpaper.current("*") || Wallpaper.settings.colorSource !== "wallpaper")) {
                editor.retired = true;
                editor.draft = null;
            }
        }
    }
    readonly property bool mono: scheme === "scheme-monochrome"
    readonly property var diagnostics: draft ? Fit.diagnose(draft) : null
    readonly property bool hasPins: pins.some(Boolean)
    readonly property bool ready: hash !== "" && !retired && !identify.running
    readonly property string status: retired ? "Wallpaper changed. Reopen Edit colours." : problem
        || (identify.running ? "Checking image…" : !draft ? "Generating preview…" : "")

    component Label: Text {
        textFormat: Text.PlainText
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: Theme.textSoft
        verticalAlignment: Text.AlignVCenter
    }

    function recipe() {
        const active = mode === "one" ? [pins[0], null, null] : mode === "mix" ? pins : [null, null, null];
        return { mode: active.some(Boolean) ? mode : "auto", pins: active, scheme, contrast };
    }

    function refresh() {
        problem = "";
        draft = null;
        generator.generate(path, scheme, contrast, recipe());
    }

    function setMode(next) {
        swapping = false;
        slot = 0;
        if (next === "auto")
            pins = [null, null, null];
        mode = next;
        refresh();
    }

    function select(index) {
        const regenerate = swapping || (index > 0 && mode !== "mix");
        if (swapping) {
            const next = pins.slice();
            next[index] = pins[slot];
            next[slot] = pins[index];
            pins = next;
            swapping = false;
            mode = "mix";
        } else if (index > 0) {
            mode = "mix";
        }
        slot = index;
        if (regenerate)
            refresh();
    }

    function assign(pin) {
        if (!ready || swapping)
            return;
        const next = pins.slice();
        next[slot] = pin;
        pins = next;
        if (mode === "auto")
            mode = "one";
        hexField.clear();
        refresh();
    }

    Component.onCompleted: {
        path = Wallpaper.current("*");
        identify.command = Sync.identify(path);
        identify.running = true;
        forceActiveFocus();
    }
    Keys.onEscapePressed: editor.closed()

    Process {
        id: sources
        stdout: StdioCollector { id: list }
        onExited: (code, status) => {
            editor.ranked = code === 0 ? list.text.trim().toLowerCase().split(/\s+/).filter(c => /^#[0-9a-f]{6}$/.test(c)) : [];
        }
    }

    Process {
        id: identify
        property bool applying: false
        stdout: StdioCollector { id: digest }
        onExited: (code, status) => {
            const id = code === 0 ? Sync.fingerprint(digest.text) : "";
            if (!id || (editor.hash && editor.hash !== id)) {
                editor.problem = !id ? "Cannot read this image. Check the file and sha256sum." : "Image replaced. Reopen Edit colours.";
                editor.hash = "";
                editor.draft = null;
                return;
            }
            if (applying) {
                if (Wallpaper.applyColours(editor.path, id, editor.recipe(), editor.draft))
                    editor.closed();
                else
                    editor.problem = "Theme changed during Apply. Try again.";
                return;
            }
            editor.hash = id;
            sources.command = Sync.dryRun(Quickshell.shellDir, ["image", "--show-source-colors", editor.path]);
            sources.running = true;
            const saved = Wallpaper.settings.recipes[id];
            editor.mode = saved ? saved.mode : "auto";
            editor.pins = saved ? saved.pins : [null, null, null];
            editor.scheme = saved ? saved.scheme : Wallpaper.settings.scheme;
            editor.contrast = saved ? saved.contrast : Wallpaper.settings.contrast;
            editor.refresh();
        }
    }
    ColourJob {
        id: generator
        onReady: document => { if (!editor.retired) editor.draft = document; }
        onFailed: message => editor.problem = message
    }

    Item {
        id: canvas
        anchors.left: parent.left; anchors.leftMargin: 24
        anchors.top: parent.top; anchors.topMargin: 16
        anchors.bottom: parent.bottom; anchors.bottomMargin: 20
        anchors.right: divider.left; anchors.rightMargin: 22
        Row {
            id: title
            spacing: 12
            Chip { id: back; text: "‹ Wallpapers"; onClicked: editor.closed() }
            Label {
                font.bold: true; color: Theme.t1; height: 30
                text: editor.path.slice(editor.path.lastIndexOf("/") + 1)
                elide: Text.ElideMiddle; width: Math.min(implicitWidth, canvas.width - back.width - imageInfo.width - 24)
            }
            Label {
                id: imageInfo
                height: 30; color: Theme.textFaint
                text: "All screens" + (picker.available && canvas.width > 560 ? "  ·  " + picker.pixelWidth + " × " + picker.pixelHeight : "")
            }
        }
        ColourPicker {
            id: picker
            anchors.top: title.bottom; anchors.topMargin: 10
            anchors.bottom: trays.top; anchors.bottomMargin: 12
            width: parent.width
            path: editor.path; hash: editor.hash; pins: editor.recipe().pins
            enabled: editor.ready && !editor.swapping
            onPicked: pin => editor.assign(pin)
        }
        Column {
            id: trays
            width: parent.width; spacing: 6
            anchors.bottom: compare.top; anchors.bottomMargin: 10
            enabled: editor.ready && !editor.swapping && !picker.pending
            Rectangle { width: parent.width; height: 1; color: Theme.rim }
            ColourTray {
                width: parent.width; title: "Matugen"; colours: editor.ranked
                emptyText: sources.running ? "Finding colours…" : "No ranked swatches"
                selected: editor.pins[editor.slot]?.hex || (editor.mode === "auto" ? editor.ranked[0] || "" : "")
                onPicked: hex => editor.assign({ hex })
            }
            ColourTray {
                width: parent.width; title: canvas.width < 650 ? "More" : "More colours"; colours: picker.suggestions
                emptyText: picker.available ? "No opaque pixels" : "From skua-helper"
                selected: editor.pins[editor.slot]?.hex || ""
                onPicked: hex => editor.assign({ hex })
            }
            Rectangle { width: parent.width; height: 1; color: Theme.rim }
        }
        Item {
            id: compare
            width: parent.width; height: 160; anchors.bottom: parent.bottom
            Label {
                height: 30; font.bold: true; color: Theme.t1
                text: canvas.width < 550 ? "Preview" : "Preview  ·  Only this panel changes"
            }
            Chip {
                anchors.right: parent.right
                text: "Behind: " + ["Image", "Light", "Dark"][editor.backdrop]
                onClicked: editor.backdrop = (editor.backdrop + 1) % 3
            }
            ColourPreview {
                anchors.left: parent.left; anchors.bottom: parent.bottom
                width: (parent.width - 12) / 2; title: "Current"; colours: Theme.palette; path: editor.path
                apps: Theme.secondary; backdrop: editor.backdrop
            }
            ColourPreview {
                anchors.right: parent.right; anchors.bottom: parent.bottom
                width: (parent.width - 12) / 2; title: "Draft"; visible: !!editor.draft
                colours: editor.draft ? Sync.paletteOf(editor.draft) : null; path: editor.path
                apps: editor.draft ? editor.draft.colors.secondary.dark.color : ""; backdrop: editor.backdrop
            }
            Label {
                anchors.right: parent.right; anchors.bottom: parent.bottom; height: 122
                width: (parent.width - 12) / 2; horizontalAlignment: Text.AlignHCenter
                text: editor.status; wrapMode: Text.WordWrap; visible: !editor.draft
            }
        }
    }
    Rectangle {
        id: divider
        anchors.right: rail.left; anchors.rightMargin: 20
        anchors.top: rail.top; anchors.bottom: actions.bottom
        width: 1; color: Theme.rim
    }
    Flickable {
        id: rail
        anchors.right: parent.right; anchors.rightMargin: 24
        anchors.top: parent.top; anchors.topMargin: 12
        anchors.bottom: actions.top; anchors.bottomMargin: 8
        width: 310; contentWidth: width; contentHeight: controls.height + 10
        clip: true; boundsBehavior: Flickable.StopAtBounds
        enabled: editor.ready && !picker.pending
        // A Column's height settles after the click handler, sometimes over
        // two frames as the injected label samples acquire their height.
        onContentHeightChanged: {
            if (appDetails.visible && contentHeight > height)
                contentY = contentHeight - height;
            else if (schemes.visible)
                contentY = Math.max(0, schemes.y + schemes.height + 12 - height);
            else
                returnToBounds();
        }
        Column {
            id: controls
            width: rail.width - 10; x: 5; y: 5; spacing: rail.height < 510 ? 6 : 10
            Row {
                spacing: 6
                Repeater {
                    model: ["Auto", "One", "Mix"]
                    delegate: Chip {
                        required property string modelData
                        text: modelData; width: 96; selected: editor.mode === modelData.toLowerCase()
                        onClicked: editor.setMode(modelData.toLowerCase())
                    }
                }
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap
                text: editor.swapping ? "Choose the other slot to swap."
                    : editor.mono && editor.hasPins ? "Monochrome suspends your pins."
                    : editor.mode === "auto" ? "Rank 0 · Pick a colour to override."
                    : editor.mode === "one" ? "Main seeds all three colours."
                    : "Pinned hues override the scheme."
            }
            Item {
                width: parent.width; height: 18
                Label { text: "Picked"; color: Theme.textFaint }
                Label { text: "Displayed"; anchors.right: parent.right; color: Theme.textFaint }
            }
            Repeater {
                model: Fit.roles
                delegate: Rectangle {
                    id: role
                    required property string modelData
                    required property int index
                    readonly property var pin: editor.recipe().pins[index]
                    readonly property string from: pin ? pin.hex : index === 0 ? editor.ranked[0] || "Auto" : "Scheme"
                    readonly property string shown: editor.draft ? editor.draft.colors[modelData].dark.color : ""
                    width: controls.width; height: rail.height < 510 ? 48 : 54; radius: Theme.radiusControl
                    color: editor.slot === index ? Theme.plateOn : Theme.plate
                    border.color: editor.slot === index ? Theme.accent : Theme.rim
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: Fit.labels[index] + ", " + from + " to " + shown
                    Accessible.onPressAction: editor.select(index)
                    Keys.onReturnPressed: editor.select(index)
                    Keys.onEnterPressed: editor.select(index)
                    Keys.onSpacePressed: editor.select(index)
                    FocusRing {}
                    Rectangle {
                        x: 11; anchors.verticalCenter: parent.verticalCenter
                        width: 29; height: 29; radius: 15
                        color: role.from[0] === "#" ? role.from : Theme.card; border.color: Theme.textSoft
                        Label {
                            anchors.centerIn: parent; text: role.index + 1; font.bold: true
                            color: Style.contrastInk(parent.color, "#000000", "#ffffff")
                        }
                    }
                    Label { x: 52; y: 7; color: Theme.t1; font.bold: true; text: Fit.labels[role.index] }
                    Label { x: 52; y: 28; text: role.from }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 100; height: 34; radius: Theme.radiusControl; color: role.shown || Theme.card
                        Label {
                            anchors.centerIn: parent; color: Style.contrastInk(parent.color, "#000000", "#ffffff")
                            text: role.shown || "…"; font.bold: true
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editor.select(role.index) }
                }
            }
            Row {
                spacing: 6
                Rectangle {
                    width: 100; height: 30; radius: Theme.radiusControl; color: Theme.well
                    border.color: hexField.activeFocus ? Theme.accent : Theme.rim
                    Label { anchors.centerIn: parent; text: "#rrggbb"; visible: !hexField.text && !hexField.activeFocus; color: Theme.textFaint }
                    TextInput {
                        id: hexField
                        anchors.fill: parent; anchors.margins: 4; activeFocusOnTab: true
                        horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter
                        color: Theme.t1; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize
                        maximumLength: 7; selectByMouse: true
                        readonly property bool valid: /^#?[\da-f]{6}$/i.test(text)
                        onAccepted: if (add.enabled) add.clicked()
                    }
                }
                Chip {
                    id: add
                    text: "Set"; enabled: hexField.valid && !editor.swapping
                    onClicked: editor.assign({ hex:"#" + hexField.text.toLowerCase().slice(-6) })
                }
                Chip {
                    text: "Unpin"; enabled: !!editor.pins[editor.slot] && !editor.swapping
                    onClicked: editor.assign(null)
                }
                Chip {
                    text: "Swap"; width: 60; selected: editor.swapping
                    enabled: editor.hasPins
                    onClicked: editor.swapping = !editor.swapping
                }
            }
            Row {
                spacing: 6
                Label { width: 80; text: "Scheme"; height: 30; color: Theme.t1 }
                Chip {
                    width: controls.width - 86
                    text: (Wallpaper.schemeNames[Wallpaper.schemes.indexOf(editor.scheme)] || "Scheme") + (schemes.visible ? "  ▴" : "  ▾")
                    onClicked: { appDetails.visible = false; schemes.visible = !schemes.visible; }
                }
            }
            Flow {
                id: schemes
                visible: false; width: controls.width; spacing: 6
                Repeater {
                    model: Wallpaper.schemes
                    delegate: Chip {
                        required property string modelData
                        required property int index
                        selected: editor.scheme === modelData; text: Wallpaper.schemeNames[index]
                        onClicked: { editor.scheme = modelData; schemes.visible = false; editor.refresh(); }
                    }
                }
            }
            Item {
                width: controls.width; height: 44
                Label { text: "Contrast"; color: Theme.t1 }
                Label {
                    anchors.right: parent.right
                    text: slider.shownValue === 0 ? "Standard" : (slider.shownValue > 0 ? "+" : "") + slider.shownValue.toFixed(2)
                }
                SettingsSlider {
                    id: slider
                    anchors.bottom: parent.bottom; width: parent.width; from: -1; to: 1; stepSize: 0.25
                    value: editor.contrast; onCommitted: v => { editor.contrast = v; editor.refresh(); }
                }
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap
                readonly property var limit: editor.diagnostics?.limits[editor.slot]
                text: limit ? Fit.labels[editor.slot] + " · lowest: " + limit.name + " " + limit.ratio.toFixed(2) + ":1" : ""
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; visible: !!text
                color: Theme.warn
                text: editor.diagnostics ? editor.diagnostics.warnings.join(" ") : ""
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; color: Theme.textFaint
                text: hexField.text ? (hexField.valid ? "Set assigns the hex to " + Fit.labels[editor.slot] + "." : "Enter six hex digits, or clear the field.")
                    : editor.slot === 2 ? "Apps colours the clock, Tern label and secondary accents in apps."
                    : editor.mode === "auto" || !editor.hasPins ? "Auto clears pins on Apply. Its scheme and contrast are shared."
                    : "Saved for this image on Apply."
            }
            Chip {
                text: appDetails.visible ? "Hide app colours" : "Review app colours"
                enabled: !!editor.draft
                onClicked: appDetails.visible = !appDetails.visible
            }
            Column {
                id: appDetails
                width: controls.width; spacing: 5; visible: false
                Repeater {
                    model: editor.draft && appDetails.visible ? Fit.roles : []
                    delegate: Rectangle {
                        required property string modelData
                        width: controls.width; height: 30; radius: Theme.radiusControl
                        color: editor.draft?.colors[modelData].dark.color || Theme.card
                        Label {
                            anchors.centerIn: parent
                            color: editor.draft?.colors["on_" + parent.modelData].dark.color || Theme.t1
                            text: parent.modelData + "  " + (editor.draft ? editor.draft.colors["on_" + parent.modelData].dark.color
                                + "  " + editor.diagnostics.ratios[Fit.roles.indexOf(parent.modelData)].toFixed(2) + ":1" : "")
                        }
                    }
                }
                Label {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Dark roles and their label colours. Apps decide which pairs to use."
                }
            }
        }
    }
    Row {
        id: actions
        anchors.horizontalCenter: rail.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 20
        spacing: 8
        Chip { text: "Cancel"; width: 104; onClicked: editor.closed() }
        Chip {
            width: 188; selected: true
            text: editor.retired ? "Wallpaper changed" : Wallpaper.themeBusy ? "Applying…" : identify.running ? "Checking…" : "Apply colours"
            enabled: editor.ready && !!editor.draft && !Wallpaper.themeBusy && !editor.swapping && !hexField.text && !slider.dragging && !picker.pending
            onClicked: { identify.applying = true; identify.running = true; }
        }
    }
}
