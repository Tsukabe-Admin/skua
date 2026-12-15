import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../singletons"

// Default sink volume pill. Click mutes, wheel steps 2%, right click opens
// pavucontrol. Glyphs match the waybar wireplumber module.
BarItem {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real vol: (root.sink && root.sink.audio) ? root.sink.audio.volume : 0
    readonly property bool muted: (root.sink && root.sink.audio) ? root.sink.audio.muted : false

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    // Nothing to play through: "—" in the faint colour, as the Tern pill writes
    // a count it cannot know, instead of a "0%" that looks like a real level.
    readonly property bool available: root.sink !== null && root.sink !== undefined
        && root.sink.audio !== null && root.sink.audio !== undefined

    text: !root.available ? "󰝟 —"
        : root.muted ? "󰝟 Muted"
        : (root.vol < 0.34 ? "󰕿" : root.vol < 0.67 ? "󰖀" : "󰕾")
          + " " + Math.round(root.vol * 100) + "%"
    fg: (!root.available || root.muted) ? Theme.t3 : Theme.t1

    onClicked: {
        if (root.sink && root.sink.audio)
            root.sink.audio.muted = !root.sink.audio.muted;
    }
    onRightClicked: Quickshell.execDetached(["pavucontrol"])
    // The wheel stops at 100%, but a volume already above it (set in
    // pavucontrol) is not cut back to 100% by a step up: it stays where it is,
    // and a step down goes down from there.
    onScrolled: (delta) => {
        if (root.sink && root.sink.audio) {
            const vol = root.sink.audio.volume;
            root.sink.audio.volume = Math.max(0, Math.min(Math.max(1, vol), vol + 0.02 * delta));
        }
    }
}
