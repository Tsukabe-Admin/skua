pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "looks.js" as LooksLib
import "themesync.js" as ThemeSync

// Colors follow the wallpaper or a preset theme. The Wallpaper tab's recolour
// (singletons/Wallpaper.qml) writes ~/.local/state/skua/palette.json; this
// singleton watches that file and crossfades to the new colors. With no
// palette file yet the bar keeps the fallbacks below, which are the
// dark-midnight entry of Tern's theme registry (src/themes.rs):
//   card #050F16, ink #EDEDED, muted #B0BEC5, dim #546E7A, darkGray #263238,
//   accent #2979FF, cyan #00E5FF, error #FF1744.
// Setup and the token mapping: README, "Wallpaper and colors".
Singleton {
    id: root

    readonly property string palettePath: BarConfig.palettePath
    readonly property string colorsPath: BarConfig.stateDir + "/colors.json"

    // Parsed palette; {} when the file is missing or not valid JSON.
    readonly property var palette: {
        try {
            const o = JSON.parse(paletteFile.text());
            return (o && typeof o === "object") ? o : {};
        } catch (e) {
            return {};
        }
    }

    function pick(key, fallback) {
        const v = root.palette[key];
        return (typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v)) ? v : fallback;
    }

    FileView {
        id: paletteFile
        path: root.palettePath
        blockLoading: true      // first frame already has the right colors
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    // Keep the eight-key palette compatible with external wallpaper tools.
    // The full Material file also carries secondary, used for bar details.
    FileView {
        id: materialFile
        path: root.colorsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        readonly property var document: {
            try { return JSON.parse(text()); }
            catch (e) { return null; }
        }
    }
    readonly property string secondary: ThemeSync.secondaryOf(materialFile.document, root.palette)
    readonly property color barDetail: root.secondary
        ? LooksLib.barDetailInk(root.secondary, root.card, root.t1, root.accent, Looks.activeSpec.frameAlpha)
        : root.t1

    // The Wallpaper tab just wrote a new palette. Toggling watchChanges rebuilds
    // the file watcher, then the file is read at once. Needed on a fresh
    // install: ~/.local/state/skua did not exist when the bar started, so
    // the watcher had no folder to watch and would never see the first palette.
    function reloadPalette() {
        for (const file of [paletteFile, materialFile]) {
            file.watchChanges = false;
            file.watchChanges = true;
            file.reload();
        }
    }

    // The same at start, for a palette written by anything else: matugen run
    // by another wallpaper tool (README, "Using your own matugen setup") only
    // writes the file, and on a fresh install its folder is missing while the
    // watcher is built, so the bar never saw it. The folder is made first.
    Process {
        running: true
        command: ["mkdir", "-p", BarConfig.stateDir]
        onExited: root.reloadPalette()
    }

    // ── Base colors (from the palette; animated so a wallpaper change fades) ──
    property color card: root.pick("card", "#050F16")
    property color t1: root.pick("ink", "#EDEDED")      // ink
    property color t2: root.pick("muted", "#B0BEC5")
    property color t3: root.pick("dim", "#546E7A")
    property color t4: root.pick("faint", "#263238")
    property color accent: root.pick("accent", "#2979FF")
    property color live: root.pick("live", "#00E5FF")
    property color bad: root.pick("bad", "#FF1744")

    // Status colors keep their meaning whatever the wallpaper is.
    readonly property color ok: "#00E676"
    readonly property color warn: "#FFEA00"

    Behavior on card { ColorAnimation { duration: root.paletteFade } }
    Behavior on t1 { ColorAnimation { duration: root.paletteFade } }
    Behavior on t2 { ColorAnimation { duration: root.paletteFade } }
    Behavior on t3 { ColorAnimation { duration: root.paletteFade } }
    Behavior on t4 { ColorAnimation { duration: root.paletteFade } }
    Behavior on accent { ColorAnimation { duration: root.paletteFade } }
    Behavior on live { ColorAnimation { duration: root.paletteFade } }
    Behavior on bad { ColorAnimation { duration: root.paletteFade } }

    // ── The active Look's tokens (see Looks.qml) ──
    readonly property bool isFramed: Looks.isFramed
    readonly property int frameThickness: Looks.frameThickness
    readonly property int innerRounding: Looks.innerRounding
    readonly property int wingRadius: Looks.wingRadius
    readonly property bool frameShadowEnabled: Looks.frameShadowEnabled
    readonly property real frameShadowKeyOpacity: Looks.frameDepthSpec.keyOpacity
    readonly property real frameShadowAoOpacity: Looks.frameDepthSpec.aoOpacity
    readonly property real frameShadowSigma: Looks.frameDepthSpec.sigma
    readonly property real frameShadowAoSigma: Looks.frameDepthSpec.aoSigma
    readonly property real frameShadowOffsetY: Looks.frameDepthSpec.offsetY
    readonly property int frameShadowExtent: Looks.frameDepthSpec.extent
    readonly property var curveSpatial: Looks.curveSpatial
    readonly property var curveSpatialFast: Looks.curveSpatialFast
    readonly property var curveEffects: Looks.curveEffects

    // ── Derived surfaces (Tern's ink-alpha convention) ──
    // Ink for a label on top of Theme.accent (today's date, the play button,
    // the active workspace chip): the card colour, as it has always been,
    // unless the accent is too dark for it; then a light ink.
    // (Not named "onAccent": QML reads a name that starts with "on" and a
    // capital letter as a signal handler. The property existed, its
    // calculation never ran, and the ink was always black.)
    readonly property color accentInk: LooksLib.contrastInk(root.accent, root.card, "#f5f7fa")

    // Capsule / frame fill: the card at Tern's --pop-bg alpha (92%, so the
    // requested backdrop blur keeps a hint of the wallpaper), or solid ink
    // with the Frame look's Solid finish.
    readonly property color popBg: Qt.alpha(root.card, Looks.activeSpec.frameAlpha)
    // Hairline: ink 9% PRE-computed over the card (instead of a translucent
    // border) so the 1px line stays neutral — a translucent border picks up the
    // wallpaper through the antialiased edge and reads as a tint.
    readonly property color rim: Qt.tint(root.card, Qt.alpha(root.t1, 0.09))
    readonly property color hover: Qt.alpha(root.t1, 0.06)   // --l1
    readonly property color l3: Qt.alpha(root.t1, 0.14)

    // ── The active Style's tokens (see Looks.qml and looks.js) ──
    // A style is how the controls and cards of the drawers and the settings
    // window are drawn. It leaves the bar's capsules, the popup cards and the
    // frame alone, and it brings no colour of its own: looks.js works each value
    // below out from the palette above, so it follows the wallpaper or preset.
    readonly property bool isTiira: Looks.styleId === "tiira"
    // Tiles, chips and cards stand on their surface, with a dark hair, a shadow
    // and a light top edge (components/Lift.qml, TopLight.qml), and sliders and
    // switches run in tracks pressed into it.
    readonly property bool raised: root.isTiira
    readonly property var styleTokens: LooksLib.styleTokens(Looks.styleId,
        { card: root.card, ink: root.t1, muted: root.t2, dim: root.t3, accent: root.accent })
    // A tile or chip at rest, and while its thing is on or chosen. Tints laid
    // over the surface in the Skua style, opaque faces in a raised one.
    readonly property color plate: root.raised ? root.styleTokens.plate : Qt.alpha(root.t1, 0.04)
    readonly property color plateOn: root.raised ? root.styleTokens.plateOn
        : Qt.alpha(root.accent, root.styleTokens.onAlpha)
    // A card that groups rows (raised styles), and a track pressed into the surface.
    readonly property color sheet: root.styleTokens.sheet
    readonly property color well: root.styleTokens.well
    // What a raised surface is drawn with: the shadow under it and the hair around it.
    readonly property color liftShade: Qt.alpha("#000000", 0.42)
    readonly property color liftHair: Qt.alpha("#000000", 0.55)
    readonly property color topLight: Qt.alpha(root.t1, 0.12)
    // Text in the drawers and the settings window: facts and second lines,
    // labels and hints, and the accent as words. Each is the palette's own
    // colour when that reads at 4.5 : 1 on the plates it stands on, and is
    // mixed toward the ink until it does when it does not. (The bar keeps t2
    // and t3 as they are.)
    readonly property color textSoft: root.styleTokens.textSoft
    readonly property color textFaint: root.styleTokens.textFaint
    readonly property color accentText: root.styleTokens.accentText
    // A control answers the pointer with `hover` and the press with one step
    // more; in a raised style a pressed tile or chip also shrinks a little.
    readonly property color press: Qt.alpha(root.t1, 0.12)
    readonly property real pressScale: root.raised ? 0.97 : 1.0
    // Corner of a tile, chip or row in a raised style (the Skua style keeps its
    // own: capsules in Pills, the item radius in Frame).
    readonly property int radiusControl: 8

    // Launch morph: the terminal's own black at the bar's translucency, so the
    // growing shape reads as a capsule of the same material as the bar and
    // dissolves into the real window. Fixed: it matches the terminal, not the bar.
    readonly property color morphFill: "#DB000000"

    // Bar geometry — delegated to active Look spec ("pills" keeps original pixels)
    readonly property int barHeight: Looks.activeSpec.barHeight
    readonly property int barMarginTop: Looks.activeSpec.barMarginTop
    readonly property int barMarginSide: Looks.activeSpec.barMarginSide
    readonly property int exclusiveZone: Looks.activeSpec.exclusiveZone
    readonly property int radiusCard: Looks.activeSpec.radiusCard

    // Capsules ("pills")
    readonly property int pillHeight: Looks.activeSpec.pillHeight
    readonly property int pillRadius: Looks.activeSpec.pillRadius
    readonly property int pillSpacing: Looks.activeSpec.pillSpacing
    readonly property int pillMergeThreshold: Looks.activeSpec.pillMergeThreshold
    readonly property int pillPadding: Looks.activeSpec.pillPadding
    readonly property int pillPaddingSide: Looks.activeSpec.pillPaddingSide
    readonly property int itemRadius: Looks.activeSpec.itemRadius
    readonly property int barPadding: Looks.activeSpec.barPadding

    // Launch morph: mirrors of niri's geometry (config.kdl: gaps 12; the bar
    // reserves workAreaTop from the top, and the Frame look its thickness on the
    // other three edges) used to aim the morph at the tile a new terminal lands in.
    readonly property int workAreaTop: Looks.activeSpec.workAreaTop
    readonly property int workAreaGap: 12

    // Motion (ms)
    readonly property int motionFast: Looks.durationFast
    readonly property int motionBase: Looks.durationBase
    readonly property int motionSlow: Looks.durationSlow
    readonly property int paletteFade: 600  // wallpaper change crossfade

    // Type
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
    // The drawers and the settings window use two sizes: fontSize for everything
    // that is read, fontSizeHead for a heading. Nothing is smaller than fontSize.
    readonly property int fontSizeHead: 17
    // Skerrie Round sets Skua's name in the settings window. The bar and
    // every sentence stay in the font above. Read the family from the bundled
    // file so nothing has to be installed.
    readonly property string nameFamily: nameFace.name

    FontLoader {
        id: nameFace
        source: Qt.resolvedUrl("../assets/fonts/SkerrieRound.ttf")
    }
}
