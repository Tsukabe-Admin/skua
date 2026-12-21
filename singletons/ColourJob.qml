import QtQuick
import Quickshell
import Quickshell.Io
import "themesync.js" as Sync
import "colourfit.js" as Fit

// One dry-run lane per editor, and another for restoring a saved mix. No
// FileViews, live config or template renderer in this component. A newer
// request supersedes the old one even if its process is already running.
Scope {
    id: job

    signal ready(var document)
    signal failed(string message)

    property var request: null
    property var cache: ({})
    property string cacheGroup: ""

    function generate(path, scheme, contrast, recipe) {
        const picks = recipe.pins.map(p => p ? p.hex : "");
        const mono = scheme === "scheme-monochrome";
        const mix = recipe.mode === "mix" && !mono;
        if (!mix) {
            picks[1] = "";
            picks[2] = "";
        }
        if (recipe.mode === "auto" || mono)
            picks[0] = "";
        job.request = { path, scheme, contrast, mix, picks };
        settle.restart();
    }

    function advance() {
        if (render.running || settle.running || !job.request)
            return;
        const r = job.request;
        const group = JSON.stringify([r.path, r.scheme, r.contrast]);
        if (job.cacheGroup !== group || Object.keys(job.cache).length > 24) {
            job.cache = {};
            job.cacheGroup = group;
        }
        for (let i = 0; i < 3; ++i) {
            const seed = r.picks[i];
            if ((i > 0 && !seed) || job.cache[seed])
                continue;
            const args = seed ? ["color", "hex", seed, "-t", r.scheme, "--contrast=" + r.contrast, "-j", "hex"]
                : Sync.matugenImageArgs(r.path, r.scheme, r.contrast);
            render.seed = seed;
            render.forRequest = r;
            render.command = Sync.dryRun(Quickshell.shellDir, args);
            render.running = true;
            return;
        }
        const sources = r.picks.map((hex, i) => i && !hex ? null : job.cache[hex]);
        job.request = null;
        try {
            const doc = r.mix ? Fit.compose(sources[0], r.picks, sources, r.scheme, r.contrast) : sources[0];
            // Preserve the wallpaper path for templates when the seed was a hex.
            if (r.picks[0])
                doc.image = r.path;
            job.ready(doc);
        } catch (e) {
            job.failed("Could not compose these colours: " + e.message);
        }
    }

    Timer {
        id: settle
        interval: 80
        onTriggered: job.advance()
    }

    Process {
        id: render
        property var forRequest
        property string seed
        stdout: StdioCollector { id: output }
        onExited: (code, status) => {
            if (render.forRequest !== job.request) {
                job.advance();
                return;
            }
            let doc = null;
            if (code === 0) {
                try { doc = JSON.parse(output.text); } catch (e) { doc = null; }
            }
            if (!Sync.complete(doc)) {
                job.request = null;
                job.failed(code === 127 ? "Install Matugen to generate colours"
                    : "Matugen could not generate a complete theme. Check the image and Matugen version.");
                return;
            }
            job.cache[render.seed] = doc;
            job.advance();
        }
    }
}
