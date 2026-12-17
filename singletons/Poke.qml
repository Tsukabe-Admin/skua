pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Shared state for the PokeToken pill and the floating pet.
//
// The engine (a Tern plugin's Python half) rewrites `<data>/status.json` whole on
// every scan; this singleton polls it while Tern is installed, so a machine
// without Tern costs nothing. (Tern without the plugin still polls: the file can
// appear at any scan, and one read per interval is cheaper than missing it.)
// Each read is whole and done when pollNow() returns (a FileView with
// blockAllReads, as in SysStats.qml): a read in the background could hand over
// the file from before the engine's last write, and a stale read here would
// freeze the pill for a whole poll interval. It was `cat`, a program started
// every 2 s.
Singleton {
    id: root

    // Tern's plugin data dir (what the engine was handed as --data). The engine's
    // own status.json carries it back, so the bar never guesses twice.
    readonly property string dataDir: BarConfig.pokeDataDir

    property var status: null
    property bool available: false
    // Milliseconds since 1970: past what an `int` (32 bits) holds.
    property real generatedAt: 0
    // Polls in a row that found no status.json.
    property int misses: 0

    // Offline/stale: older than max(3 * refreshInterval, 900) seconds.
    readonly property bool stale: {
        if (!root.status || root.generatedAt <= 0)
            return true;
        var interval = root.status.refreshInterval || 120;
        var limit = Math.max(3 * interval, 900) * 1000;
        return (Date.now() - root.generatedAt) > limit;
    }

    function load(text) {
        try {
            var obj = JSON.parse(text.trim());
            if (!obj || typeof obj !== "object")
                return;
            root.status = obj;
            root.generatedAt = obj.generatedAt || 0;
            root.available = true;
        } catch (e) {
            // Keep the last good status; a half-written file must not blank the pill.
        }
    }

    // Open the Tern block on the given tab ("" = as it was). The engine leaves
    // empty sentinel files in the data dir; the plugin's window half routes
    // them to a new block on that tab, so no palette interaction is needed. A
    // block that is already open is only focused, and it changes tab when the
    // plugin sees tab.request (written first, as {"tab", "at"}).
    function open(tab) {
        if (!Tern.installed)
            return;
        var base = (root.status && root.status.data) ? root.status.data : root.dataDir;
        var file = base + "/open" + (tab ? "-" + tab : "") + ".poke";
        Quickshell.execDetached(["sh", "-c",
            "if [ -n \"$3\" ]; then "
            + "printf '{\"tab\": \"%s\", \"at\": %s}\\n' \"$3\" \"$4\" > \"$5/tab.request.tmp\" "
            + "&& mv \"$5/tab.request.tmp\" \"$5/tab.request\"; fi; "
            + "\"$1\" focus PokeToken >/dev/null 2>&1 || \"$1\" open \"$2\"",
            "sh", Tern.bin, file, tab || "", String(Date.now()), base]);
    }

    // Run one engine command detached (scan --force, act …).
    function run(args) {
        if (!root.status || !root.status.engine)
            return;
        Quickshell.execDetached(["python3", "-B", root.status.engine, "--data", root.status.data].concat(args));
    }

    // Reads status.json now. Three reads in a row without the file: it is gone
    // (the plugin was removed, the data folder wiped), not being rewritten, and
    // old numbers must not go on looking current.
    // A file that is not there reads as no text. FileView's own word on a read
    // is no use here: its loaded and loadFailed signals arrive after the read
    // (and the `loaded` property with them), and a read that finds what the
    // last one did sends none (Quickshell 0.3.2). The engine never writes an
    // empty file; one caught mid-write counts as one miss of the three.
    function pollNow() {
        statusFile.reload();
        const text = statusFile.text();
        if (text !== "") {
            root.misses = 0;
            root.load(text);
        } else if (++root.misses === 3) {
            root.status = null;
            root.generatedAt = 0;
            root.available = false;
        }
    }

    FileView {
        id: statusFile
        path: root.dataDir + "/status.json"
        blockAllReads: true
        printErrors: false
    }

    Timer {
        interval: 2000
        repeat: true
        // The status file only exists when Tern and its plugin are installed.
        running: Tern.installed
        triggeredOnStart: true
        onTriggered: root.pollNow()
    }
}
