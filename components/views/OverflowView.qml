import QtQuick
import "../../singletons"
import ".."

// The pills the bar has no room for, in the card (Pills look) or the drawer
// (Frame look) under the bar's "+N" pill.
// They are the bar's own pills: a click, a right-click or the wheel on one
// does what it does on the bar. A popup or a menu that one of them opens takes
// this view's place, as any popup does another's. Their keys are in
// CardKeys.qml; Tab goes through them first, then to Arrange.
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
    implicitHeight: header.height + 10 + holder.height + 2 * view.pad
    width: view.implicitWidth
    height: view.implicitHeight

    // Each opening starts with the keyboard on the view itself and no item
    // picked: the first Tab or arrow goes to the first pill, not to where the
    // keyboard was left the last time (the Frame's drawer keeps it, as one
    // window with the bar). Forced through every scope around the view: in
    // the Frame look the drawer's slot is a Loader, a focus scope of its own,
    // and only a forced focus gets past it, so that the arrows reach the
    // view's keys before the first Tab.
    onActiveChanged: {
        if (view.active)
            view.forceActiveFocus();
    }

    // The arrow keys go from item to item as Tab and Shift+Tab do, from a pill
    // (CardKeys lets them through) and from Arrange alike: Right and Down to
    // the next, Left and Up to the one before.
    Keys.onPressed: (event) => {
        const key = event.key;
        const forward = key === Qt.Key_Right || key === Qt.Key_Down;
        const from = view.Window.activeFocusItem;
        if (!from || (!forward && key !== Qt.Key_Left && key !== Qt.Key_Up)) {
            event.accepted = false;
            return;
        }
        from.nextItemInFocusChain(forward).forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
        event.accepted = true;
    }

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

    // Where the bar's overflowBox is, under the header. Before it here, so
    // that Tab, which goes in this order, reaches the pills before Arrange.
    Item {
        id: holder
        visible: view.shown
        x: view.pad
        y: view.pad + header.height + 10
        width: view.implicitWidth - 2 * view.pad
        height: view.box ? view.box.height : 0
    }

    Item {
        id: header
        x: view.pad
        y: view.pad
        width: view.implicitWidth - 2 * view.pad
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
}
