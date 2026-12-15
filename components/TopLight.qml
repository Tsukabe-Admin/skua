import QtQuick
import "../singletons"

// Light catching the top edge of a raised surface, between its two corners.
// Put it inside the surface, with Lift.qml; it shows only in a raised style.
Rectangle {
    readonly property real corner: (parent && parent.radius !== undefined) ? parent.radius : 0

    visible: Theme.raised && parent !== null && parent.enabled
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.leftMargin: corner
    anchors.rightMargin: corner
    anchors.topMargin: 1
    height: 1
    color: Theme.topLight
}
