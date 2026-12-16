import QtQuick
import "../../singletons"
import ".."

// The pills the bar has no room for, in the card (Pills look) or the drawer
// (Frame look) under the bar's "+N" pill.
// They are the bar's own pills: a click, a right-click or the wheel on one
// does what it does on the bar. A popup or a menu that one of them opens takes
// this view's place, as any popup does another's.
//
// BarContent.overflowBox, which holds them, is in this view for as long as
// the view exists, and is only shown and hidden with it. It is not moved in
// when the view opens: an item that is given another parent in the frame in
// which it is first shown is drawn nowhere (Qt 6.12; see Pill.qml).
Item {
    id: view

    property var screenInfo: null
    property bool active: false
    // The bar whose pills these are (a BarContent).
    property var bar: null
    // Whether this view is on screen, its closing fade included: the pills
    // are seen for as long.
    property bool shown: false
    // The widest this view can be where it is shown: the pills wrap to fit.
    property real room: Infinity

    readonly property Item box: view.bar ? view.bar.overflowBox : null
    readonly property int pad: 12

    implicitWidth: Math.max(title.implicitWidth + 12 + arrange.width, view.box ? view.box.width : 0) + 2 * view.pad
    implicitHeight: col.implicitHeight + 2 * view.pad
    width: view.implicitWidth
    height: view.implicitHeight

    function take() {
        if (!view.bar)
            return;
        view.bar.overflowHost = holder;
        view.bar.overflowRoom = view.room - 2 * view.pad;
    }

    onBarChanged: view.take()
    onRoomChanged: view.take()
    Component.onCompleted: view.take()
    // The pills go back to the bar's store before the item they are in is gone.
    Component.onDestruction: {
        if (view.bar && view.bar.overflowHost === holder) {
            view.bar.overflowHost = null;
            view.bar.overflowRoom = Infinity;
        }
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: col
        x: view.pad
        y: view.pad
        width: view.implicitWidth - 2 * view.pad
        spacing: 10

        Item {
            width: parent.width
            height: arrange.height

            Text {
                id: title
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "No room on the bar"
                color: Theme.t1
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                font.bold: true
            }

            // Where a pill is moved to another group or switched off.
            Chip {
                id: arrange
                anchors.right: parent.right
                text: "Arrange"
                onClicked: {
                    Popups.close();
                    view.bar.openSettings("layout");
                }
            }
        }

        // Where the bar's overflowBox is.
        Item {
            id: holder
            visible: view.shown
            width: parent.width
            height: view.box ? view.box.height : 0
        }
    }
}
