import QtQuick
import Quickshell
import Quickshell.Wayland
import "../singletons"
import "../singletons/follow.js" as Follow

// The card under a pill in the Pills look. Provides the click-outside
// backstop, exact pill-anchored positioning, and smooth 0.97->1.0 fade+scale
// motion on both open and close.
//
// A layer surface of its own, as the launcher is, and not a popup of the bar:
// a popup of a layer surface gets no keys (one that asks for them cannot be
// attached to it), so Esc and Tab went to the window underneath. It covers the
// bar's own area of the screen, from the bar's top-left corner down and to the
// right, so the card is placed in the bar's coordinates. It takes input only
// while the card is open: during the closing fade a click goes straight to the
// window under it.
PanelWindow {
    id: pop

    property var screenInfo: null
    property Item anchorItem: null
    property string alignMode: "right" // "center" | "right"
    property bool open: false

    default property alias content: slot.data

    property bool shown: false
    property real savedX: 0

    // The surface's size, known before the compositor has given it one.
    readonly property real spanWidth: (pop.screenInfo ? pop.screenInfo.width : 1000) - Theme.barMarginSide
    readonly property real spanHeight: (pop.screenInfo ? pop.screenInfo.height : 1000) - Theme.barMarginTop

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
                ? Math.max(0, Math.min(pop.anchorPos.x + pop.anchorItem.width / 2 - w / 2, pop.spanWidth - w))
                : Math.max(0, Math.round((pop.spanWidth - w) / 2));
        }
        return pop.hasAnchor
            ? Math.max(0, Math.min(pop.anchorPos.x + pop.anchorItem.width - w, pop.spanWidth - w))
            : Math.max(0, pop.spanWidth - w);
    }

    function show() {
        closeTimer.stop();
        pop.savedX = pop.computedX;
        // Each opening starts with no control picked: the first Tab goes to
        // the first one, not to where the keyboard was left last time.
        rest.focus = true;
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

    screen: pop.screenInfo
    visible: pop.shown && pop.screenInfo !== null
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins {
        top: Theme.barMarginTop
        left: Theme.barMarginSide
    }
    exclusionMode: ExclusionMode.Ignore
    // The bar's layer, above the bar because it is shown later, and below the
    // toasts and the volume pop-up as the card always was.
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "skua-popup"
    // Exclusive, like the Frame's drawers: a card opened from a keybind (or a
    // click on its pill) has to hear Esc without first being clicked. Given
    // back the moment it starts to close.
    WlrLayershell.keyboardFocus: pop.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // As tall as its content, but never past the bottom of the screen: a long
    // list (quick settings after "Show N more") scrolls inside the card, so
    // what is below it can still be reached.
    readonly property real contentHeight: slot.children.length > 0 ? slot.children[0].implicitHeight : 120

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Popups.close()

        // Where the keyboard is while no control has it.
        Item {
            id: rest
            focus: true
        }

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

        Rectangle {
            id: card
            width: slot.children.length > 0 ? slot.children[0].implicitWidth : 320
            height: Math.min(pop.contentHeight, pop.spanHeight - card.y - Theme.barMarginTop)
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
}
