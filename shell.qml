import QtQuick
import Quickshell
import Quickshell.Io
import "components"
import "singletons"

ShellRoot {
    id: shell

    // Every IPC call answers with one line: "ok", or "refused: " and why it
    // did nothing (`bar cycleLook` answers with the look it switched to).
    // `qs ipc call` exits 0 whatever happens, even for a function that does
    // not exist, so a script reads this line, not the exit status.
    function reply(refusal) {
        return refusal ? "refused: " + refusal : "ok";
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            ScreenBarShell {}
        }
    }

    // One floating pet, on the output the engine's settings name (layer surfaces
    // cannot be dragged across outputs, so "Move to next screen" writes the
    // setting instead of moving the window).
    Loader {
        active: !!(Poke.status && Poke.status.pet && Poke.status.pet.enabled)
        sourceComponent: Component {
            PokePet {}
        }
    }

    // The settings page is a single window for the whole shell — not one per
    // screen — created while it is open and destroyed when it closes.
    Loader {
        active: BarConfig.settingsOpen
        sourceComponent: Component {
            SettingsWindow {}
        }
    }

    // The launcher card: one window for the whole shell, kept alive between
    // openings so opening costs no QML compilation and icons stay cached.
    LauncherWindow {}

    // Volume and Brightness OSDs: one surface each for the whole shell, shown
    // near the bottom of the focused screen when volume or brightness changes,
    // and the same kind of surface for the bar's own short messages (Notice).
    VolumeOsd {}
    BrightnessOsd {}
    NoticeOsd {}

    // Questions BlueZ asks during a pairing (a PIN, a number to compare), when
    // skua-helper is installed, and the Wi-Fi password: one window each for the
    // whole shell.
    BluetoothPrompt {}
    WifiPrompt {}

    // New notifications, top right on the focused screen (see Notifications).
    NotificationToasts {}

    IpcHandler {
        target: "settings"

        // Mod+B and the gear: the layout editor.
        function toggle(): string {
            BarConfig.toggleSettings("layout");
            return "ok";
        }

        function open(): string {
            BarConfig.openSettings("layout");
            return "ok";
        }

        function look(): string {
            BarConfig.toggleSettings("look");
            return "ok";
        }

        // Mod+W and the tools pill's wallpaper button.
        function wallpaper(): string {
            BarConfig.toggleSettings("wallpaper");
            return "ok";
        }

        // Right-click on the ASCII pill: the animated-wallpaper and pill controls.
        function ascii(): string {
            BarConfig.toggleSettings("ascii");
            return "ok";
        }

        // The version you have and the changelog.
        function about(): string {
            BarConfig.toggleSettings("about");
            return "ok";
        }

        function close(): string {
            BarConfig.settingsOpen = false;
            return "ok";
        }
    }

    // Keyboard shortcuts: quickshell ipc -c skua call launcher <toggle|clipboard|power|close>
    IpcHandler {
        target: "launcher"

        function toggle(): string {
            Launcher.toggleOnFocused("all", "");
            return "ok";
        }

        function clipboard(): string {
            Launcher.toggleOnFocused("all", ";");
            return "ok";
        }

        function power(): string {
            Launcher.toggleOnFocused("power", "");
            return "ok";
        }

        function close(): string {
            Launcher.close();
            return "ok";
        }
    }

    // The terminal shortcut (Mod+Return, Mod+T): the same launch as the pill,
    // so the tab opens in a window that is brought forward first.
    IpcHandler {
        target: "tern"

        function open(): string {
            return shell.reply(Tern.open());
        }
    }

    // quickshell ipc -c skua call bar <calendar|media|quickSettings|notifications|overflow|plugin ID|cycleLook|cycleStyle|close>
    IpcHandler {
        target: "bar"

        function calendar(): string {
            return shell.reply(Popups.toggle("calendar", Popups.focusedScreenName()));
        }

        function media(): string {
            return shell.reply(Popups.toggle("media", Popups.focusedScreenName()));
        }

        function quickSettings(): string {
            return shell.reply(Popups.toggle("quick", Popups.focusedScreenName()));
        }

        function notifications(): string {
            return shell.reply(Popups.toggle("notifications", Popups.focusedScreenName()));
        }

        // The card of the pills the bar has no room for, as a click on its
        // "+N" pill opens it; refused where the bar has room for every pill.
        function overflow(): string {
            return shell.reply(Popups.toggle("overflow", Popups.focusedScreenName()));
        }

        // A plugin's view, by the plugin's id (its folder name in
        // ~/.config/skua/plugins). A plugin that is not available has nothing
        // to show, so its view stays shut; one that was open when that
        // happened can still be closed.
        function plugin(id: string): string {
            const refusal = Plugins.refusal(id);
            if (refusal === "")
                return shell.reply(Popups.toggle(id, Popups.focusedScreenName()));
            if (Popups.open === id && Plugins.byId(id) !== null)
                Popups.close();
            return shell.reply(refusal);
        }

        // Answers with the look it switched to ("pills" or "frame").
        function cycleLook(): string {
            return BarConfig.cycleLook();
        }

        // Answers with the style it switched to ("skua" or "tiira").
        function cycleStyle(): string {
            return BarConfig.cycleStyle();
        }

        function close(): string {
            Popups.close();
            return "ok";
        }
    }

    // quickshell ipc -c skua call notifications <clear|toggleDnd>
    IpcHandler {
        target: "notifications"

        function clear(): string {
            Notifications.clear();
            return "ok";
        }

        function toggleDnd(): string {
            Notifications.toggleDnd();
            return "ok";
        }
    }

    // Singletons are built the first time something uses them, so without this
    // the rotation timer and the screen hotplug handler would not exist until
    // the Wallpaper tab had been opened once. NightLight, Brightness, Weather
    // and Updates likewise; the notification server has to own its bus name
    // from the start, whatever the bar shows; NetStatus watches the IP mask,
    // whose change (Mod+P) gets a message even with the network pill hidden;
    // and the clipboard history has to record from the start, not from the
    // first time the launcher lists it. The list of installed apps is read the
    // same way: started by the first launcher opening, it arrived while the
    // card was already up, and the selection followed whichever app had been
    // first in the half-read list, several rows down.
    Component.onCompleted: {
        Wallpaper.rescan();
        NightLight.available;
        Brightness.available;
        Weather.wanted;
        Updates.wanted;
        Plugins.scanned;
        Notifications.dnd;
        NetStatus.ipShown;
        ClipboardHistory.active;
        DesktopEntries.applications;
    }
}
