import QtQuick
import Quickshell
import "../singletons"
import "../singletons/follow.js" as Follow

// Floating PopupWindow wrapper used by the Pills look. Provides the
// click-outside backstop, exact pill-anchored positioning, and smooth 0.97->1.0
// fade+scale motion on both open and close. The surface covers the screen, so
// it takes input only while the card is open: during the closing fade a click
// goes straight to the window under it.
PopupWindow {
    id: pop

    property var barWindow: null
    property var screenInfo: null
    property Item anchorItem: null
    property string alignMode: "right" // "center" | "right"
    property bool open: false

    default property alias content: slot.data

    property bool shown: false
    property real savedX: 0

    readonly property bool hasAnchor: pop.anchorItem !== null && pop.anchorItem.visible
    // Follows the pill while the card is open (follow.js): a neighbour that
    // changes width moves it.
    readonly property point anchorPos: {
        if (!pop.open || !pop.hasAnchor)
            return Qt.point(0, 0);
        Follow.chain(pop.anchorItem);
        return pop.anchorItem.mapToItem(null, 0, 0);
    }

    readonly property real computedX: {
        const w = slot.children.length > 0 ? slot.children[0].implicitWidth : 320;
        if (pop.alignMode === "center") {
            return pop.hasAnchor
                ? Math.max(0, Math.min(pop.anchorPos.x + pop.anchorItem.width / 2 - w / 2, pop.width - w))
                : Math.max(0, Math.round((pop.width - w) / 2));
        }
        return pop.hasAnchor
            ? Math.max(0, Math.min(pop.anchorPos.x + pop.anchorItem.width - w, pop.width - w))
            : Math.max(0, pop.width - w);
    }

    function show() {
        closeTimer.stop();
        pop.savedX = pop.computedX;
        pop.shown = true;
    }

    onOpenChanged: {
        if (pop.open) {
            pop.show();
        } else if (pop.shown) {
            if (Looks.restyling || Theme.isFramed) {
                closeTimer.stop();
                pop.shown = false;
            } else {
                closeTimer.restart();
            }
        }
    }

    // A host made while its popup is already open (a monitor plugged back in)
    // gets no change signal for it.
    Component.onCompleted: if (pop.open) pop.show()

    onComputedXChanged: {
        if (pop.open)
            pop.savedX = pop.computedX;
    }

    Timer {
        id: closeTimer
        interval: Theme.motionFast
        onTriggered: pop.shown = false
    }

    Region {
        id: noInput
    }
    mask: pop.open ? null : noInput

    visible: pop.shown && pop.screenInfo !== null
    anchor.window: pop.barWindow
    anchor.rect.x: 0
    anchor.rect.y: 0
    anchor.rect.width: 1
    anchor.rect.height: 1
    grabFocus: false
    color: "transparent"
    implicitWidth: (pop.screenInfo ? pop.screenInfo.width : 1000) - Theme.barMarginSide
    implicitHeight: (pop.screenInfo ? pop.screenInfo.height : 1000) - Theme.barMarginTop

    // Any button, and the wheel, outside the card close it. With the left
    // button alone, a right or middle click or a scroll there reached neither
    // the card nor the window under it.
    MouseArea {
        anchors.fill: parent
        enabled: pop.open
        acceptedButtons: Qt.AllButtons
        onClicked: Popups.close()
        onWheel: Popups.close()
    }

    // As tall as its content, but never past the bottom of the screen: a long
    // list (quick settings after "Show N more") scrolls inside the card, so
    // what is below it can still be reached.
    readonly property real contentHeight: slot.children.length > 0 ? slot.children[0].implicitHeight : 120

    Rectangle {
        id: card
        width: slot.children.length > 0 ? slot.children[0].implicitWidth : 320
        height: Math.min(pop.contentHeight, pop.height - card.y - Theme.barMarginTop)
        x: pop.open ? pop.computedX : pop.savedX
        y: Theme.barHeight + 4
        radius: Theme.radiusCard
        color: Theme.popBg
        border.width: 1
        border.color: Theme.rim
        transformOrigin: Item.Top
        opacity: pop.open ? 1 : 0
        scale: pop.open ? 1.0 : 0.97

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveEffects
            }
        }

        // What the view lets through (a right or middle click, the wheel over
        // a view that does not scroll) is not "outside": it stops here.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        Flickable {
            id: scroll
            anchors.fill: parent
            clip: true
            interactive: contentHeight > height
            contentWidth: width
            contentHeight: pop.contentHeight
            boundsBehavior: Flickable.StopAtBounds

            Item {
                id: slot
                width: scroll.width
                height: pop.contentHeight
            }
        }
    }
}
