import QtQuick
import "../singletons"

// The capsule on/off switch. Lifted out of the layout rows so the wallpaper
// page's switches cannot drift away from theirs. In a raised style it runs in
// a well pressed into the surface while off, and its knob takes the ink that
// reads on the accent while on.
Rectangle {
    id: root

    property bool on: false

    implicitWidth: 34
    implicitHeight: 18
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: root.on ? Theme.accent : Theme.raised ? Theme.well : Theme.l3
    border.width: (Theme.raised && !root.on) ? 1 : 0
    border.color: Theme.rim

    Behavior on color {
        ColorAnimation { duration: Theme.motionFast }
    }

    Rectangle {
        y: 2
        width: 14
        height: 14
        radius: height / 2
        color: !Theme.raised ? Theme.t1 : root.on ? Theme.accentInk : Theme.textSoft
        x: root.on ? parent.width - width - 2 : 2

        Behavior on x {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
            }
        }
    }
}
