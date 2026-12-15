import QtQuick
import "../singletons"

// A group of rows under one label (the sound devices, the Wi-Fi networks, the
// Bluetooth devices). In the Skua style it is just the rows. In a raised style
// the group stands on a card of its own: the card reaches 8 px past the rows on
// either side, so its words keep the left edge of everything else in the
// drawer while its corner runs alongside the drawer's.
Item {
    id: card

    default property alias rows: body.data
    property int spacing: 2

    readonly property int pad: Theme.raised ? 8 : 0

    width: parent ? parent.width : 0
    implicitHeight: body.implicitHeight + 2 * card.pad
    height: implicitHeight

    Rectangle {
        visible: Theme.raised
        x: -8
        width: card.width + 16
        height: card.height
        radius: 12
        color: Theme.sheet
        border.width: 1
        border.color: Theme.rim

        Lift {}
        TopLight {}
    }

    Column {
        id: body
        y: card.pad
        width: card.width
        spacing: card.spacing
    }
}
