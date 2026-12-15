import QtQuick
import "../singletons"

// What lies under a raised surface: a soft shadow below it and a dark hair just
// outside it. Put it inside the surface (a Rectangle with a radius); it sits
// beneath the surface's own face, and shows only in a raised style
// (Theme.raised) and while the surface can be used. The light along the top
// edge is TopLight.qml, which lies on the face.
Item {
    id: lift

    property real radius: (parent && parent.radius !== undefined) ? parent.radius : 0

    anchors.fill: parent
    z: -1
    visible: Theme.raised && parent !== null && parent.enabled

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: -3
        radius: lift.radius
        color: Theme.liftShade
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: lift.radius + 1
        color: "transparent"
        border.width: 1
        border.color: Theme.liftHair
    }
}
