pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "folderpath.js" as FolderPath
import "pilllayout.js" as PillLayout

// Plugins: pills that are not part of the bar. Each folder in
// ~/.config/skua/plugins is one, named by its pill's id, with a Plugin.qml
// whose root is a BarPlugin (README, "Plugins").
//
// The folder is read once, when the bar starts: a plugin that was added,
// changed or removed is picked up by the next start. A plugin is QML that runs
// inside the bar and can do whatever the bar can, so the bar loads what is in
// that one folder and nothing else. One that does not load is named in the log
// with the reason and left out; the bar goes on without it.
Singleton {
    id: root

    // "//" and a "/" at the end taken out.
    readonly property string dir: FolderPath.normalize(BarConfig.configDir + "/plugins")

    // The plugins that loaded, as their BarPlugin objects, in the order of
    // their folder names; and those of them that have a view.
    property var loaded: []
    readonly property var withView: root.loaded.filter((p) => p.view !== null)
    // True once the folder has been looked at, whether or not there is one:
    // `loaded` does not change after that.
    property bool scanned: false

    function byId(id) {
        for (let i = 0; i < root.loaded.length; i++) {
            if (root.loaded[i].pluginId === id)
                return root.loaded[i];
        }
        return null;
    }

    // "" when the view of plugin `id` can be opened now, else why not (an IPC
    // call answers with it).
    function refusal(id) {
        const plugin = root.byId(String(id));
        if (plugin === null)
            return PillLayout.validId(id) ? "there is no plugin named " + id : "that is not a plugin's name";
        const name = plugin.name || plugin.pluginId;
        if (plugin.view === null)
            return "the " + name + " plugin has no view";
        if (!plugin.available)
            return "the " + name + " plugin is not available" + (plugin.reason ? " (" + plugin.reason + ")" : "");
        return "";
    }

    function skipped(id, why) {
        console.warn("skua: the plugin in " + root.dir + "/" + id + " was not loaded: " + why);
    }

    // Makes the plugins of the folders `names`, in the order given.
    function load(names) {
        const made = [];
        for (let i = 0; i < names.length; i++) {
            const id = names[i];
            if (!PillLayout.validId(id)) {
                root.skipped(id, "a plugin's folder name is lower-case letters, digits and hyphens, starting with a letter");
                continue;
            }
            if (BarConfig.builtinPillIds.indexOf(id) !== -1) {
                root.skipped(id, "the bar has a pill of its own with that id");
                continue;
            }
            // A view is open under its plugin's id: not under the name of one
            // of the bar's own popups.
            if (Popups.ownNames.indexOf(id) !== -1) {
                root.skipped(id, "the bar has a popup of its own with that name");
                continue;
            }
            const component = Qt.createComponent(FolderPath.fileUrl(root.dir + "/" + id + "/Plugin.qml"));
            if (component.status !== Component.Ready) {
                root.skipped(id, component.errorString().trim().split("\n").join("; "));
                continue;
            }
            // A plugin whose pill is switched off in bar.json finds that out
            // from BarConfig.isHidden from its first moment, before the layout
            // below knows its pill.
            const plugin = component.createObject(root, { pluginId: id });
            if (plugin === null) {
                root.skipped(id, component.errorString().trim().split("\n").join("; ") || "it could not be made");
            } else if (!(plugin instanceof BarPlugin)) {
                root.skipped(id, "the root of its Plugin.qml is not a BarPlugin");
                plugin.destroy();
            } else if (plugin.pill === null) {
                root.skipped(id, "it has no pill");
                plugin.destroy();
            } else {
                made.push(plugin);
            }
        }
        root.loaded = made;
        BarConfig.setExtraPills(made.map((p) => ({ id: p.pluginId, name: p.name || p.pluginId })));
    }

    Process {
        id: lister

        property var names: []

        // The folders in the plugins folder, as the wallpaper folder is read
        // (Wallpaper.qml). A link to a folder counts, so a plugin can live
        // somewhere else; a name that starts with "." (a .git) is no plugin.
        // One name per NUL: a name can hold a line break, never a NUL.
        command: ["find", "-L", root.dir, "-mindepth", "1", "-maxdepth", "1", "-type", "d",
            "-not", "-name", ".*", "-printf", "%f\\0"]

        stdout: SplitParser {
            splitMarker: "\u0000"
            onRead: (name) => {
                if (name !== "")
                    lister.names.push(name);
            }
        }

        // With no plugins folder find says so, to nobody, and lists nothing:
        // the same answer as an empty one.
        onExited: {
            root.load(lister.names.sort());
            root.scanned = true;
        }
    }

    Component.onCompleted: lister.running = true
}
