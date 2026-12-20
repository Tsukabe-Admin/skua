pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "looks.js" as LooksLib
import "pilllayout.js" as PillLayout

// Bar preferences, persisted to ~/.config/skua/bar.json: the order of the pills in the
// bar's three groups ("left", "center", "right") and which of them are hidden.
// Edit it from the settings page — the gear in the tools pill, a right-click on
// the launcher, or Mod+B — or by hand, then restart the bar (the file is read
// once at start).
Singleton {
    id: root

    // The three groups, left to right on screen.
    readonly property var sides: ["left", "center", "right"]

    // The pills that are part of the bar, and the pills its plugins add
    // (singletons/Plugins.qml tells setExtraPills): [{ id, name }].
    property var extraPills: []
    // Every pill the bar has. A pill is known here under the same id it uses in
    // BarContent.pills. Any other id in bar.json is not shown and keeps its
    // place in the file: it may be a plugin's that is not there this time
    // (`parked`, pilllayout.js).
    readonly property var pillIds: root.builtinPillIds.concat(root.extraPills.map((p) => p.id))
    readonly property var builtinPillIds: ["launcher", "workspaces", "title", "clock", "weather", "media",
        "poke", "updates", "resources", "network", "ascii", "volume", "mic", "keyboard", "battery", "tray",
        "tools", "system", "tern"]

    // Display names for the settings page.
    readonly property var pillNames: {
        const names = Object.assign({}, root.builtinPillNames);
        for (let i = 0; i < root.extraPills.length; i++)
            names[root.extraPills[i].id] = root.extraPills[i].name;
        return names;
    }
    readonly property var builtinPillNames: ({
        launcher: "Launcher", workspaces: "Workspaces", title: "Window title", clock: "Clock",
        weather: "Weather", media: "Media", poke: "PokeToken", updates: "System updates",
        resources: "CPU & memory", network: "Network", ascii: "ASCII animation", volume: "Volume", mic: "Microphone",
        keyboard: "Keyboard layout", battery: "Battery", tray: "System tray", tools: "Tools",
        system: "System controls", tern: "Tern"
    })

    // The order the bar ships with — also what "Reset layout" restores. A pill
    // added to the bar in future lands in the group it appears in here; a
    // plugin's pill, after the network pill.
    readonly property var defaultLayout: ({
        left: root.builtinLayout.left,
        center: root.builtinLayout.center,
        right: PillLayout.insertAfter(root.builtinLayout.right, "network", root.extraPills.map((p) => p.id))
    })
    readonly property var builtinLayout: ({
        left: ["launcher", "workspaces", "title"],
        center: ["clock", "weather", "media"],
        right: ["poke", "updates", "resources", "network", "ascii", "volume", "mic", "keyboard", "battery",
            "tray", "tools", "system", "tern"]
    })

    // Current layout: { left: [pillId], center: [pillId], right: [pillId] }.
    property var layout: root.normalize(null, "")
    // Pills that keep their slot in the layout but are not shown on the bar.
    property var hidden: []
    // The pills a screen's bar has no room for just now, by screen name
    // (BarContent tells setNoRoom); the Layout tab says so beside them. Not
    // saved.
    property var noRoom: ({})
    // Ids bar.json names that the bar has no pill for, with where they stood
    // (pilllayout.js). Not in `layout` or `hidden`; written back by save().
    property var parked: []
    // True once bar.json has been read — or its absence established. Pills that
    // pause their polling while hidden must wait for it: until the file lands,
    // `hidden` is the empty default and a hidden pill would poll once.
    property bool configLoaded: false
    // Night light on/off (singletons/NightLight.qml), kept across restarts.
    property bool nightLight: false
    // Weather in Fahrenheit instead of Celsius; toggled from the forecast popup.
    property bool weatherFahrenheit: false
    // Do Not Disturb (singletons/Notifications.qml), kept across restarts.
    property bool doNotDisturb: false
    // Whether the settings page is open, and which of its three tabs it shows.
    // Neither is persisted, so a reload closes the page on the Layout tab.
    property bool settingsOpen: false
    property string settingsTab: "layout"

    // Active Look ("pills" | "frame") and its optional frame configuration.
    // restyling momentarily disables geometry/radius Behaviors while hot-swapping.
    property string look: LooksLib.DEFAULT_LOOK
    property var lookOptions: LooksLib.normalizeLookOptions(null)
    property bool restyling: false

    // Active Style ("skua" | "tiira"): how controls and cards are drawn. Its own
    // choice beside the Look; Reset Frame and cycleLook leave it alone.
    property string style: LooksLib.DEFAULT_STYLE

    // The launch morph animates a fullscreen overlay-layer surface. Stay opt-in:
    // on 2026-10-09 a *loop* of those (a temporarily armed test timer, since
    // removed) panicked niri's DRM compositor and logged the session out, so the
    // default is a plain terminal launch. Deliberately not persisted — every
    // reload returns to the safe default.
    property bool morphEnabled: false

    // ── Layout ─────────────────────────────────────────────────────────────
    // Every function below builds a *new* object or array and assigns it. QML
    // only emits change signals when a property is reassigned, so mutating
    // `layout` or `hidden` in place would leave the bar showing the old order.

    // Turn whatever was stored — or nothing at all — into a complete layout.
    // Unknown and duplicate ids disappear, and every known pill the stored value
    // does not mention lands in its default group. `legacyTernSide` is the old
    // single-pill setting, read once so an upgrade keeps the Tern pill where it
    // was; pass "" when the stored value already has a layout.
    function normalize(raw, legacyTernSide) {
        const seen = [];
        const out = { left: [], center: [], right: [] };
        const stored = (raw && typeof raw === "object") ? raw : null;

        for (let s = 0; s < root.sides.length; s++) {
            const side = root.sides[s];
            const list = (stored && Array.isArray(stored[side])) ? stored[side] : [];
            for (let i = 0; i < list.length; i++) {
                const id = list[i];
                if (root.pillIds.indexOf(id) !== -1 && seen.indexOf(id) === -1) {
                    seen.push(id);
                    out[side].push(id);
                }
            }
        }

        for (let d = 0; d < root.sides.length; d++) {
            const defSide = root.sides[d];
            const defs = root.defaultLayout[defSide];
            for (let j = 0; j < defs.length; j++) {
                const id = defs[j];
                if (seen.indexOf(id) !== -1)
                    continue;
                seen.push(id);
                const legacy = (id === "tern" && !stored && root.sides.indexOf(legacyTernSide) !== -1);
                const targetSide = legacy ? legacyTernSide : defSide;
                const targetList = out[targetSide];
                let insertPos = -1;
                if (!legacy) {
                    for (let k = j + 1; k < defs.length; k++) {
                        const pos = targetList.indexOf(defs[k]);
                        if (pos !== -1) {
                            insertPos = pos;
                            break;
                        }
                    }
                }
                if (insertPos !== -1)
                    targetList.splice(insertPos, 0, id);
                else
                    targetList.push(id);
            }
        }
        return out;
    }

    // Which group a pill currently sits in, or "" if it is in none.
    function sideOf(id) {
        for (let s = 0; s < root.sides.length; s++) {
            const side = root.sides[s];
            if ((root.layout[side] || []).indexOf(id) !== -1)
                return side;
        }
        return "";
    }

    // The pills the bar of `screenName` leaves out (none: an empty list).
    function setNoRoom(screenName, ids) {
        const old = root.noRoom[screenName] || [];
        if (old.length === ids.length && old.every((id, i) => id === ids[i]))
            return;
        const next = Object.assign({}, root.noRoom);
        if (ids.length > 0)
            next[screenName] = ids.slice();
        else
            delete next[screenName];
        root.noRoom = next;
    }

    // Also true for a parked id that bar.json has switched off, so that a
    // plugin knows before its pill is in the layout.
    function isHidden(id) {
        return root.hidden.indexOf(id) !== -1 || root.parked.some((p) => p.id === id && p.hidden);
    }

    // The pills the plugins add, from Plugins: [{ id, name }]. One that is
    // parked goes back where bar.json had it, any other to its default place,
    // and a pill that is no longer there is parked. Nothing is saved: a start
    // does not rewrite bar.json.
    function setExtraPills(pills) {
        const extras = [];
        for (let i = 0; i < pills.length; i++) {
            const id = pills[i].id;
            if (PillLayout.validId(id) && root.builtinPillIds.indexOf(id) === -1
                    && !extras.some((p) => p.id === id))
                extras.push({ id: id, name: String(pills[i].name || id) });
        }
        const known = root.builtinPillIds.concat(extras.map((p) => p.id));
        const parked = root.parked.concat(PillLayout.park(root.layout, root.hidden, known, root.sides));
        const next = PillLayout.adopt(root.layout, root.hidden, parked, known, root.sides);
        const hidden = next.hidden.filter((id) => known.indexOf(id) !== -1);

        if (JSON.stringify(extras) !== JSON.stringify(root.extraPills))
            root.extraPills = extras;
        // `hidden` before `parked`: a pill that is switched off is in one of
        // the two at every moment, so isHidden never says "shown" in between.
        if (JSON.stringify(hidden) !== JSON.stringify(root.hidden))
            root.hidden = hidden;
        root.parked = next.parked;
        const layout = root.normalize(next.layout, "");
        if (JSON.stringify(layout) !== JSON.stringify(root.layout))
            root.layout = layout;
    }

    // Show or hide one pill in place; its slot in the layout is kept.
    function setHidden(id, hide) {
        if (root.pillIds.indexOf(id) === -1)
            return;
        const want = !!hide;
        if (root.isHidden(id) === want)
            return;
        const next = root.hidden.filter(function (x) { return x !== id; });
        if (want)
            next.push(id);
        root.hidden = next;
        root.save();
    }

    // Move a pill to `index` inside `side`. `index` is the slot the drop was
    // aimed at, counted before the pill is taken out of the list it came from.
    function movePill(id, side, index) {
        if (root.pillIds.indexOf(id) === -1 || root.sides.indexOf(side) === -1)
            return;

        const next = {
            left: (root.layout.left || []).slice(),
            center: (root.layout.center || []).slice(),
            right: (root.layout.right || []).slice()
        };

        const oldSide = root.sideOf(id);
        const oldIndex = oldSide === "" ? -1 : next[oldSide].indexOf(id);
        if (oldIndex !== -1)
            next[oldSide].splice(oldIndex, 1);
        // Pulling a pill out of the same list shifts every slot after it up by
        // one, so a drop further down names a slot that no longer exists.
        if (oldSide === side && oldIndex !== -1 && index > oldIndex)
            index -= 1;

        const target = next[side];
        target.splice(Math.max(0, Math.min(index, target.length)), 0, id);

        if (JSON.stringify(next) === JSON.stringify(root.layout))
            return;
        root.layout = next;
        root.save();
    }

    // The Tern pill's right-click: on to the next group, wrapping around.
    function cycleTernPillSide() {
        const i = root.sides.indexOf(root.sideOf("tern"));
        const next = root.sides[(i + 1) % root.sides.length];
        root.movePill("tern", next, (root.layout[next] || []).length);
    }

    function resetLayout() {
        root.layout = root.normalize(root.defaultLayout, "");
        root.hidden = [];
        root.parked = [];
        root.save();
    }

    function setNightLight(on) {
        if (root.nightLight === !!on)
            return;
        root.nightLight = !!on;
        root.save();
    }

    function setWeatherFahrenheit(on) {
        if (root.weatherFahrenheit === !!on)
            return;
        root.weatherFahrenheit = !!on;
        root.save();
    }

    function setDoNotDisturb(on) {
        if (root.doNotDisturb === !!on)
            return;
        root.doNotDisturb = !!on;
        root.save();
    }

    function setLook(nextId) {
        const target = LooksLib.normalizeLook(nextId);
        if (root.look === target) return;
        root.restyling = true;
        restyleReset.restart();
        root.look = target;
        root.save();
    }

    function cycleLook() {
        root.setLook(LooksLib.nextLook(root.look));
        return root.look;
    }

    function setLookOptions(patch) {
        const current = LooksLib.normalizeLookOptions(root.lookOptions);
        const merged = Object.assign({}, current, (patch && typeof patch === "object") ? patch : {});
        const normalized = LooksLib.normalizeLookOptions(merged);
        if (JSON.stringify(normalized) === JSON.stringify(current)) return;
        root.lookOptions = normalized;
        root.save();
    }

    function setLookOption(key, value) {
        const patch = {};
        patch[key] = value;
        root.setLookOptions(patch);
    }

    function resetLookOptions() {
        const defaults = LooksLib.normalizeLookOptions(null);
        const current = LooksLib.normalizeLookOptions(root.lookOptions);
        if (JSON.stringify(defaults) === JSON.stringify(current)) return;
        root.lookOptions = defaults;
        root.save();
    }

    function setStyle(nextId) {
        const target = LooksLib.normalizeStyle(nextId);
        if (root.style === target) return;
        root.style = target;
        root.save();
    }

    function cycleStyle() {
        root.setStyle(LooksLib.nextStyle(root.style));
        return root.style;
    }

    Timer {
        id: restyleReset
        interval: 32
        repeat: false
        onTriggered: root.restyling = false
    }

    function save() {
        file.setText(JSON.stringify({
            layout: PillLayout.withParked(root.layout, root.parked, root.sides),
            hidden: PillLayout.hiddenWithParked(root.hidden, root.parked),
            nightLight: root.nightLight,
            weatherFahrenheit: root.weatherFahrenheit,
            doNotDisturb: root.doNotDisturb,
            look: root.look,
            lookOptions: root.lookOptions,
            style: root.style
        }, null, 2) + "\n");
    }

    // ── Settings page ──────────────────────────────────────────────────────

    // The settings window's title: how the compositor's window list names it,
    // and what the README's window rules match.
    readonly property string settingsTitle: "skua settings"

    // The settings window as the compositor lists it, or null.
    function settingsWindow() {
        const list = Compositor.windows;
        for (let i = 0; i < list.length; i++) {
            if (list[i].title === root.settingsTitle)
                return list[i];
        }
        return null;
    }

    // Open the page on `tab` — "layout", "look", "wallpaper", "ascii" or "about".
    // Anything else falls back to the layout editor. A page already open stays
    // wherever it was opened (another workspace, another screen), so it is
    // brought forward, as Tern.open does with a Tern window.
    function openSettings(tab) {
        root.settingsTab = ["look", "wallpaper", "ascii", "about"].includes(tab) ? tab : "layout";
        if (!root.settingsOpen) {
            root.settingsOpen = true;
            return;
        }
        const w = root.settingsWindow();
        if (w && !w.is_focused)
            Compositor.focusWindow(w.id);
    }

    // Mod+B and Mod+W (IPC `settings toggle` / `wallpaper`, also `look` and
    // `ascii`): close when the page is already showing `tab` in front,
    // otherwise switch to it. So pressing Mod+W twice opens and then closes,
    // rather than re-opening; and a page left on another workspace comes
    // forward instead of closing out of sight.
    function toggleSettings(tab) {
        const w = root.settingsOpen ? root.settingsWindow() : null;
        if (root.settingsOpen && root.settingsTab === tab && (!w || w.is_focused)) {
            root.settingsOpen = false;
        } else {
            root.openSettings(tab);
        }
    }

    // Where things live. Your settings go in $XDG_CONFIG_HOME/skua
    // (~/.config/skua), files the bar generates in $XDG_STATE_HOME/skua
    // (~/.local/state/skua), and everything else ships in this repo — so the
    // bar works for anyone who clones it, and `git pull` never touches your
    // settings. scripts/*.sh compute the same two folders the same way.
    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string configDir:
        (String(Quickshell.env("XDG_CONFIG_HOME") || "") || (root.home + "/.config")) + "/skua"
    readonly property string stateDir:
        (String(Quickshell.env("XDG_STATE_HOME") || "") || (root.home + "/.local/state")) + "/skua"
    readonly property string scriptsDir: Quickshell.shellDir + "/scripts"
    readonly property string configPath: root.configDir + "/bar.json"
    // The Wallpaper tab: the settings file it alone writes, the palette its
    // recolour generates, and the preset themes it lists.
    readonly property string wallpaperStatePath: root.configDir + "/wallpaper.json"
    // The ASCII tab's settings (wallpaper look/colour/speed, pill piece/colour/speed).
    readonly property string asciiStatePath: root.configDir + "/ascii.json"
    readonly property string palettePath: root.stateDir + "/palette.json"
    readonly property string themePresetsPath: Quickshell.shellDir + "/themes/presets.json"
    // The PokeToken plugin's data, where the Tern app keeps it.
    readonly property string pokeDataDir: root.home + "/.local/state/tern/plugin-data/poke"

    // bar.json's text into the settings above. Text that is not a JSON object
    // (a stray comma after a hand edit, say) is not the same as no file at all:
    // the bar starts on the defaults, says so in the log, and keeps the text in
    // bar.json.bad, because the next change on the settings page writes
    // bar.json again.
    function loadFromText(rawText) {
        let o = null;
        try {
            o = JSON.parse(rawText);
        } catch (e) {
            o = null;
        }
        if (o && typeof o === "object" && !Array.isArray(o)) {
            root.hidden = (Array.isArray(o.hidden) ? o.hidden : [])
                .filter((id, i, a) => root.pillIds.indexOf(id) !== -1 && a.indexOf(id) === i);
            root.layout = root.normalize(o.layout, o.ternPillSide);
            root.parked = PillLayout.park(o.layout, o.hidden, root.pillIds, root.sides);
            root.nightLight = o.nightLight === true;
            root.weatherFahrenheit = o.weatherFahrenheit === true;
            root.doNotDisturb = o.doNotDisturb === true;
            root.look = LooksLib.normalizeLook(o.look);
            root.lookOptions = LooksLib.normalizeLookOptions(o.lookOptions);
            root.style = LooksLib.normalizeStyle(o.style);
        } else if (String(rawText).trim() !== "") {
            rejected.setText(rawText);
        }
        root.configLoaded = true;
    }

    FileView {
        id: file
        path: root.configPath
        blockLoading: true
        // Quiet about reads: a missing bar.json is the normal first start.
        printErrors: false
        onSaveFailed: (error) => console.warn("skua: could not save " + root.configPath
            + ": " + FileViewError.toString(error))
    }

    // Where the text of an unreadable bar.json is kept. Only loadFromText
    // writes it, so these two handlers carry the message: it says the text was
    // kept only once it has been.
    FileView {
        id: rejected
        path: root.configPath + ".bad"
        preload: false
        printErrors: false
        onSaved: console.warn("skua: " + root.configPath + " does not hold a JSON object, so the default"
            + " layout is used. Your text was kept in " + root.configPath + ".bad")
        onSaveFailed: (error) => console.warn("skua: " + root.configPath + " does not hold a JSON object,"
            + " so the default layout is used. A copy could not be written to " + root.configPath + ".bad: "
            + FileViewError.toString(error))
    }

    Component.onCompleted: root.loadFromText(file.text())
}
