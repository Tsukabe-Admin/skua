import QtQuick
import "../singletons"

// The keys of one item of a pill (a bar item, a tray icon) while its pill is
// in the card of the pills the bar has no room for (views/OverflowView.qml),
// where the card, or the Frame's drawer, has the keyboard. Tab and Shift+Tab
// go from item to item (the arrow keys too: the card's own, as they also leave
// its Arrange button); Space or Enter is a click, the Menu key or Shift+F10 a
// right-click, and + and - a notch of the wheel up and down. On the bar no
// pill has the keyboard, and Tab never reaches the item there: in the Frame
// look the bar and the drawer are one window.
//
// Put it in the item, after everything it draws: its ring is drawn over them.
// It takes no clicks.
Item {
    id: keys

    // False for an item a click does nothing on (the CPU and memory
    // readouts): Tab goes past it.
    property bool reachable: true

    signal activated()
    signal menuAsked()
    signal stepped(int delta)

    // Whether the pill this item is in is in the card (Pill.inCard), read
    // from the nearest pill up: an item can be inside another in its pill.
    readonly property bool inCard: {
        for (let p = keys.parent; p !== null; p = p.parent) {
            if (p.inCard !== undefined)
                return p.inCard;
        }
        return false;
    }

    anchors.fill: parent
    activeFocusOnTab: keys.inCard && keys.reachable

    // A held key repeats: one press is one click, while a held + goes on
    // turning, as the wheel does.
    Keys.onPressed: (event) => {
        const key = event.key;
        if (key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (!event.isAutoRepeat)
                keys.activated();
        } else if (key === Qt.Key_Menu || (key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
            if (!event.isAutoRepeat)
                keys.menuAsked();
        } else if (key === Qt.Key_Plus || key === Qt.Key_Equal) {
            keys.stepped(1);
        } else if (key === Qt.Key_Minus || key === Qt.Key_Underscore) {
            keys.stepped(-1);
        } else {
            // The arrows, Esc and the rest go on to the card.
            event.accepted = false;
            return;
        }
        event.accepted = true;
    }

    // Made only while the item has the keyboard: a bar holds dozens of items.
    Loader {
        anchors.fill: parent
        active: keys.activeFocus
        sourceComponent: Component {
            FocusRing {
                target: keys
                radius: Theme.itemRadius
            }
        }
        // A ring made where it shows at once hears no change of `visible`:
        // the card is brought to it here (it can be taller than the screen).
        onLoaded: item.reveal()
    }
}
