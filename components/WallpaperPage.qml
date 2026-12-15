import QtQuick
import "../singletons"

// The wallpaper picker, as the settings window's "Wallpaper" tab: a thumbnail
// grid on the left for choosing an image, and the controls on the right for how
// it is drawn, what colours the desktop takes from it, and whether it rotates.
//
// Every change goes through the Wallpaper singleton, which writes
// ~/.config/skua/wallpaper.json, runs scripts/wallpaper.sh and does the recolouring.
Item {
    id: page

    anchors.fill: parent

    // Which screen the grid is picking for: "*" for All screens, else an output
    // name. A screen with no image of its own follows "*".
    property string target: "*"
    property string query: ""
    property bool favoritesOnly: false

    readonly property string prettyFolder: {
        const home = Wallpaper.home;
        const folder = Wallpaper.settings.folder;
        return (home !== "" && folder.indexOf(home) === 0) ? "~" + folder.slice(home.length) : folder;
    }

    // Theme.card as "#rrggbb", for the edge-colour swatch.
    readonly property string cardHex: {
        const c = Theme.card;
        // Not `byte`: Qt 6.8's QML parser keeps it as a reserved word, and
        // the whole bar then fails to load.
        const toByte = (v) => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
        return "#" + toByte(c.r) + toByte(c.g) + toByte(c.b);
    }

    // The grid's contents: filtered by the search box and the favourites chip,
    // then favourites first and each group in the chosen order.
    readonly property var shown: {
        const needle = page.query.trim().toLowerCase();
        let list = Wallpaper.files;

        if (needle !== "")
            list = list.filter((f) => f.name.toLowerCase().indexOf(needle) !== -1);
        if (page.favoritesOnly)
            list = list.filter((f) => Wallpaper.isFavorite(f.path));

        const order = (Wallpaper.settings.sort === "newest")
            ? (a, b) => b.mtime - a.mtime
            : (a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase());

        return list.filter((f) => Wallpaper.isFavorite(f.path)).sort(order)
            .concat(list.filter((f) => !Wallpaper.isFavorite(f.path)).sort(order));
    }

    // The grid's rows, kept in step with `shown` by moving, inserting and
    // removing rows. Handed a new array instead, the GridView rebuilds every
    // tile and jumps back to the top, so starring an image (which moves it into
    // the favourites group) lost your place in a long folder.
    ListModel {
        id: gridModel
    }

    // The paths in gridModel, in its order, so a sync never reads it row by row.
    property var gridPaths: []

    // More rows out of place than this is a new order (another sort) rather
    // than a change to this one: building the rows afresh is far quicker than
    // moving thousands one by one, and a new order starts at the top anyway.
    readonly property int maxMoves: 100

    // The longest part of `seq` (distinct numbers) that already rises from left
    // to right, by patience sorting: flags indexed by value.
    function risingRun(seq) {
        const tails = [];
        const before = [];
        for (let i = 0; i < seq.length; i++) {
            let lo = 0;
            let hi = tails.length;
            while (lo < hi) {
                const mid = (lo + hi) >> 1;
                if (seq[tails[mid]] < seq[i])
                    lo = mid + 1;
                else
                    hi = mid;
            }
            before[i] = lo > 0 ? tails[lo - 1] : -1;
            tails[lo] = i;
        }
        const flags = [];
        for (let i = tails.length > 0 ? tails[tails.length - 1] : -1; i !== -1; i = before[i])
            flags[seq[i]] = true;
        return flags;
    }

    function syncGrid() {
        const next = page.shown;
        // Where each path goes. A plain object, not a Set or Map: QML's look a
        // key up by going through every key, which made a folder of thousands
        // of images slow (measured on Qt 6.12).
        const place = Object.create(null);
        for (let i = 0; i < next.length; i++)
            place[next[i].path] = i;
        let paths = page.gridPaths.slice();

        // What left, a run of neighbours at a time, from the end so the
        // indexes ahead stay right.
        for (let end = paths.length; end > 0;) {
            if (paths[end - 1] in place) {
                end--;
                continue;
            }
            let start = end - 1;
            while (start > 0 && !(paths[start - 1] in place))
                start--;
            gridModel.remove(start, end - start);
            paths.splice(start, end - start);
            end = start;
        }

        // The rows already in the right order among themselves stay; only the
        // others move (one, for a star).
        let steady = page.risingRun(paths.map((path) => place[path]));
        if (paths.length - steady.filter((flag) => flag).length > page.maxMoves) {
            gridModel.clear();
            paths = [];
            steady = [];
        }
        const present = Object.create(null);
        for (const path of paths)
            present[path] = true;

        // Front to back, each row that moves or is new goes right after the one
        // before it, so every row before `at` is in its final order.
        let at = -1;
        for (let i = 0; i < next.length;) {
            const path = next[i].path;
            if (steady[i]) {
                at = paths.indexOf(path, at + 1);
                i++;
            } else if (present[path]) {
                const from = paths.indexOf(path);
                const to = from < at ? at : at + 1;
                if (from !== to)
                    gridModel.move(from, to, 1);
                paths.splice(from, 1);
                paths.splice(to, 0, path);
                at = to;
                i++;
            } else {
                const rows = [];
                for (let j = i; j < next.length && !present[next[j].path]; j++)
                    rows.push({ path: next[j].path, name: next[j].name });
                gridModel.insert(at + 1, rows);
                paths = paths.slice(0, at + 1).concat(rows.map((row) => row.path), paths.slice(at + 1));
                at += rows.length;
                i += rows.length;
            }
        }
        page.gridPaths = paths;
    }

    onShownChanged: page.syncGrid()

    Component.onCompleted: {
        page.syncGrid();
        Wallpaper.rescan();
        // Later than the window's own focus grab, which would otherwise win.
        Qt.callLater(() => searchField.forceActiveFocus());
    }

    // A screen that is unplugged loses its chip, and the grid must not go on
    // picking for a screen that is not there.
    Connections {
        target: Wallpaper

        function onScreensChanged() {
            if (page.target !== "*" && Wallpaper.screens.indexOf(page.target) === -1)
                page.target = "*";
        }
    }

    component SectionTitle: Text {
        textFormat: Text.PlainText
        color: Theme.textFaint
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true
    }

    // ── Left: the grid and what narrows it ─────────────────────────────────
    Item {
        id: main
        anchors.left: parent.left
        anchors.right: sidebar.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 16
        anchors.bottomMargin: 24

        Row {
            id: screenRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 8

            Chip {
                text: "All screens"
                selected: page.target === "*"
                onClicked: page.target = "*"
            }

            Repeater {
                model: Wallpaper.screens

                delegate: Chip {
                    required property string modelData
                    text: modelData
                    selected: page.target === modelData
                    onClicked: page.target = modelData
                }
            }

            Chip {
                visible: page.target !== "*" && Wallpaper.hasOwn(page.target)
                text: "Follow All screens"
                onClicked: Wallpaper.followAll(page.target)
            }
        }

        Text {
            textFormat: Text.PlainText
            id: screenHint
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: screenRow.bottom
            anchors.topMargin: 8
            text: (page.target === "*")
                ? "Picking for All screens replaces every screen's own wallpaper and sets the colours."
                : "Only " + page.target + " changes; colours stay with All screens."
            // Said in full: in a narrow window it takes a second line.
            wrapMode: Text.WordWrap
            color: Theme.textFaint
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        // A Flow: in a narrow window the last chips go to a second line instead
        // of running over the options beside the grid.
        Flow {
            id: searchRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: screenHint.bottom
            anchors.topMargin: 14
            spacing: 8

            Rectangle {
                id: searchBox
                width: 240
                height: 32
                radius: Theme.isFramed ? Theme.itemRadius : height / 2
                color: Theme.popBg
                border.width: 1
                border.color: Theme.rim

                Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: searchField.text === ""
                    text: "Search wallpapers"
                    color: Theme.textFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                TextInput {
                    id: searchField
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true
                    selectByMouse: true
                    color: Theme.t1
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize

                    onTextChanged: page.query = text

                    // Esc clears a search first; with the field already empty it
                    // is left for the window, which closes on it.
                    Keys.onEscapePressed: (event) => {
                        if (text !== "") {
                            text = "";
                            event.accepted = true;
                        } else {
                            event.accepted = false;
                        }
                    }
                }
            }

            Chip {
                text: "Name"
                selected: Wallpaper.settings.sort === "name"
                onClicked: Wallpaper.setSort("name")
            }

            Chip {
                text: "Newest"
                selected: Wallpaper.settings.sort === "newest"
                onClicked: Wallpaper.setSort("newest")
            }

            Chip {
                text: "★ Favourites"
                selected: page.favoritesOnly
                onClicked: page.favoritesOnly = !page.favoritesOnly
            }

            Chip {
                text: "Shuffle"
                onClicked: Wallpaper.shuffle(page.target, page.shown.map((f) => f.path))
            }
        }

        Text {
            textFormat: Text.PlainText
            id: folderText
            anchors.left: parent.left
            anchors.right: changeFolder.left
            anchors.rightMargin: 12
            anchors.top: searchRow.bottom
            anchors.topMargin: 18
            text: page.prettyFolder + " · " + Wallpaper.files.length + " images"
            elide: Text.ElideMiddle
            color: Theme.t2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        Chip {
            id: changeFolder
            anchors.right: parent.right
            anchors.verticalCenter: folderText.verticalCenter
            text: "Change folder…"
            onClicked: folderPicker.open(Wallpaper.settings.folder)
        }

        GridView {
            id: grid
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: folderText.bottom
            anchors.bottom: errorLine.top
            anchors.topMargin: 14
            anchors.bottomMargin: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: gridModel

            readonly property int columns: Math.max(1, Math.floor(width / 220))
            cellWidth: Math.floor(width / columns)
            cellHeight: Math.round(cellWidth * 0.625)

            // `path` and `name` are the rows' own.
            delegate: WallpaperTile {
                target: page.target
                width: grid.cellWidth
                height: grid.cellHeight
            }
        }

        Text {
            textFormat: Text.PlainText
            anchors.centerIn: grid
            visible: grid.count === 0
            text: (Wallpaper.files.length === 0)
                ? "No images in " + page.prettyFolder
                : "Nothing matches"
            color: Theme.t2
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        Text {
            textFormat: Text.PlainText
            id: errorLine
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: text !== "" ? implicitHeight : 0
            text: Wallpaper.lastError
            elide: Text.ElideRight
            color: Theme.bad
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }
    }

    // ── Right: everything about how it is drawn and coloured ───────────────
    Flickable {
        id: sidebar
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.rightMargin: 24
        anchors.topMargin: 16
        anchors.bottomMargin: 24
        width: 300
        clip: true
        contentHeight: side.height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

        Column {
            id: side
            width: sidebar.width
            spacing: 18

            // Fill ─────────────────────────────────────────────────────────────
            Column {
                width: side.width
                spacing: 8

                SectionTitle { text: "Fill" }

                Flow {
                    width: side.width
                    spacing: 6

                    Repeater {
                        model: Wallpaper.fills

                        delegate: Chip {
                            required property string modelData
                            required property int index
                            text: Wallpaper.fillNames[index]
                            selected: Wallpaper.settings.fill === modelData
                            onClicked: Wallpaper.setFill(modelData)
                        }
                    }
                }

                // Only matter when the image does not cover the screen, so they
                // are dimmed and inert under Crop and Stretch.
                Column {
                    width: side.width
                    spacing: 8
                    readonly property bool relevant: Wallpaper.settings.fill === "fit"
                        || Wallpaper.settings.fill === "center"
                    enabled: relevant
                    opacity: relevant ? 1 : 0.4

                    Text {
                        textFormat: Text.PlainText
                        text: "Edge colour"
                        color: Theme.textFaint
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }

                    Row {
                        spacing: 8

                        Repeater {
                            model: ["#000000", "#ffffff", page.cardHex]

                            delegate: Rectangle {
                                required property string modelData
                                width: 22
                                height: 22
                                radius: Theme.isFramed ? Math.max(4, Theme.itemRadius - 4) : 6
                                color: modelData
                                border.width: 1
                                border.color: Theme.rim

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: Wallpaper.setFillColor(parent.modelData)
                                }
                            }
                        }

                        Rectangle {
                            id: fillBox
                            width: 140
                            height: 22
                            radius: Theme.isFramed ? Math.max(6, Theme.itemRadius - 2) : height / 2
                            color: Theme.popBg
                            border.width: 1
                            border.color: fillField.activeFocus ? Theme.accent : Theme.rim

                            TextInput {
                                id: fillField
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.t1
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                // The colour alone, not the settings object: every
                                // change replaces that whole object, and a binding on
                                // it wrote the stored colour over what was being typed
                                // whenever any other setting changed. A string
                                // property signals only when its value changes.
                                readonly property string stored: Wallpaper.settings.fillColor
                                text: fillField.stored

                                // Enter, or leaving the field (a click anywhere else on
                                // the page, see clickWatch): a colour is applied,
                                // anything else is put back.
                                onEditingFinished: {
                                    if (!/^#[0-9a-fA-F]{6}$/.test(fillField.text))
                                        // Put the binding back, not just the value: a
                                        // plain assignment would stop the field
                                        // following the setting from here on.
                                        fillField.text = Qt.binding(() => fillField.stored);
                                    else if (fillField.text !== fillField.stored)
                                        Wallpaper.setFillColor(fillField.text);
                                }
                            }
                        }
                    }
                }
            }

            // Transition ───────────────────────────────────────────────────────
            Column {
                width: side.width
                spacing: 8

                SectionTitle { text: "Transition" }

                Flow {
                    width: side.width
                    spacing: 6

                    Repeater {
                        model: Wallpaper.transitions

                        delegate: Chip {
                            required property string modelData
                            required property int index
                            text: Wallpaper.transitionNames[index]
                            selected: Wallpaper.settings.transition === modelData
                            onClicked: Wallpaper.setTransition(modelData)
                        }
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    text: "Duration: " + durationSlider.shownValue.toFixed(2).replace(/0$/, "") + " s"
                    color: Theme.textFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                SettingsSlider {
                    id: durationSlider
                    width: side.width
                    from: 0.5
                    to: 3
                    stepSize: 0.25
                    value: Wallpaper.settings.transitionDuration
                    // awww ignores the duration for a plain fade, and "none"
                    // has no transition to time at all.
                    enabled: Wallpaper.settings.transition !== "none"
                    onCommitted: (v) => Wallpaper.setTransitionDuration(v)
                }
            }

            // Colours ──────────────────────────────────────────────────────────
            Column {
                width: side.width
                spacing: 10

                SectionTitle { text: "Colours" }

                SwitchRow {
                    id: matugenSwitch
                    width: side.width
                    text: "Colours from wallpaper (matugen)"
                    on: Wallpaper.settings.colorSource === "wallpaper"
                    // `on` is the state being left, not the one being entered:
                    // switching it off means the preset themes.
                    onToggled: Wallpaper.setColorSource(matugenSwitch.on ? "preset" : "wallpaper")
                }

                Text {
                    textFormat: Text.PlainText
                    width: side.width
                    wrapMode: Text.WordWrap
                    color: Theme.textFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    text: (Wallpaper.settings.colorSource === "wallpaper")
                        ? "Colours follow the All screens wallpaper."
                        : "Pick a theme. Wallpaper changes keep these colours."
                }

                // matugen on: the scheme and contrast matugen reads the image with.
                Column {
                    width: side.width
                    spacing: 8
                    visible: Wallpaper.settings.colorSource === "wallpaper"

                    Flow {
                        width: side.width
                        spacing: 6

                        Repeater {
                            model: Wallpaper.schemes

                            delegate: Chip {
                                required property string modelData
                                required property int index
                                text: Wallpaper.schemeNames[index]
                                selected: Wallpaper.settings.scheme === modelData
                                onClicked: Wallpaper.setScheme(modelData)
                            }
                        }
                    }

                    Text {
                        textFormat: Text.PlainText
                        text: "Contrast: " + (contrastSlider.shownValue === 0
                            ? "Standard"
                            : (contrastSlider.shownValue > 0 ? "+" : "") + contrastSlider.shownValue.toFixed(2).replace(/0$/, ""))
                        color: Theme.textFaint
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }

                    SettingsSlider {
                        id: contrastSlider
                        width: side.width
                        from: -1
                        to: 1
                        stepSize: 0.25
                        value: Wallpaper.settings.contrast
                        onCommitted: (v) => Wallpaper.setContrast(v)
                    }
                }

                // matugen off: one card per preset theme.
                Column {
                    width: side.width
                    spacing: 6
                    visible: Wallpaper.settings.colorSource === "preset"

                    Repeater {
                        model: Wallpaper.presets

                        delegate: Rectangle {
                            id: presetCard
                            required property var modelData

                            width: side.width
                            height: 40
                            radius: Theme.radiusCard
                            color: modelData.surface
                            border.width: Wallpaper.settings.preset === modelData.id ? 2 : 1
                            border.color: Wallpaper.settings.preset === modelData.id
                                ? Theme.accent
                                : modelData.outlineVariant

                            Text {
                                textFormat: Text.PlainText
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: swatches.left
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: presetCard.modelData.name
                                elide: Text.ElideRight
                                color: presetCard.modelData.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                font.bold: true
                            }

                            Row {
                                id: swatches
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Repeater {
                                    model: [presetCard.modelData.primary, presetCard.modelData.secondary,
                                        presetCard.modelData.tertiary, presetCard.modelData.error,
                                        presetCard.modelData.fgDim]

                                    delegate: Rectangle {
                                        required property string modelData
                                        width: 12
                                        height: 12
                                        radius: height / 2
                                        color: modelData
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: Wallpaper.setPreset(presetCard.modelData.id)
                            }
                        }
                    }

                    Text {
                        textFormat: Text.PlainText
                        width: side.width
                        wrapMode: Text.WordWrap
                        visible: Wallpaper.presets.length === 0
                        text: "Couldn't read themes/presets.json"
                        color: Theme.t2
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }
                }
            }

            // Rotate ───────────────────────────────────────────────────────────
            Column {
                width: side.width
                spacing: 8

                SectionTitle { text: "Rotate" }

                SwitchRow {
                    id: rotateSwitch
                    width: side.width
                    text: "Change automatically"
                    on: Wallpaper.settings.rotate
                    onToggled: Wallpaper.setRotate(!rotateSwitch.on)
                }

                Flow {
                    width: side.width
                    spacing: 6
                    enabled: Wallpaper.settings.rotate
                    opacity: Wallpaper.settings.rotate ? 1 : 0.4

                    Repeater {
                        model: Wallpaper.rotateChoices

                        delegate: Chip {
                            required property int modelData
                            text: (modelData >= 60) ? (modelData / 60) + " h" : modelData + " min"
                            selected: Wallpaper.settings.rotateMinutes === modelData
                            onClicked: Wallpaper.setRotateMinutes(modelData)
                        }
                    }
                }

                SwitchRow {
                    id: favoritesSwitch
                    width: side.width
                    text: "Only favourites"
                    enabled: Wallpaper.settings.rotate
                    on: Wallpaper.settings.rotateFavoritesOnly
                    onToggled: Wallpaper.setRotateFavoritesOnly(!favoritesSwitch.on)
                }

                Text {
                    textFormat: Text.PlainText
                    width: side.width
                    wrapMode: Text.WordWrap
                    text: "Changes the All screens wallpaper; screens with their own keep it."
                    color: Theme.textFaint
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }
        }
    }

    // A click anywhere else on the page ends an edit of the edge colour, so a
    // typed colour is applied before whatever the click does. The buttons and
    // tiles take no keyboard focus, so the field would otherwise keep it, and
    // the colour would wait unapplied. It sits above everything and only
    // watches: a PointHandler lets the click through to what is under it, and
    // one on the page itself never sees a click a button below has taken.
    Item {
        id: clickWatch
        anchors.fill: parent

        PointHandler {
            id: clickPoint
            onActiveChanged: {
                if (clickPoint.active && fillField.activeFocus
                        && !fillBox.contains(fillBox.mapFromItem(clickWatch, clickPoint.point.position)))
                    searchField.forceActiveFocus();
            }
        }
    }

    // "Change folder…": a picker drawn over this page, inside the settings window.
    FolderPicker {
        id: folderPicker
        anchors.fill: parent
        title: "Wallpaper folder"
        home: Wallpaper.home
        onChosen: (path) => Wallpaper.setFolder(path)
        // The keyboard goes back to the search box, where it was.
        onClosed: searchField.forceActiveFocus()
    }
}
