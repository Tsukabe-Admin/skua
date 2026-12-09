import QtQuick
import "../singletons/wheel.js" as Wheel

// A MouseArea that turns wheel and touchpad scrolling into whole steps:
// stepped(+1) per notch up, stepped(-1) per notch down, nothing for a sideways
// scroll or the empty events that open and close a touchpad swipe (wheel.js).
// A MouseArea, not a WheelHandler: see BarItem.
MouseArea {
    id: area

    // The most steps one touchpad swipe may make; 0 for no limit. 1 where a
    // step is a big jump (a keyboard layout, a month).
    property int stepsPerSwipe: 0
    property var wheelState: Wheel.fresh()

    signal stepped(int delta)

    acceptedButtons: Qt.NoButton
    onWheel: (wheel) => {
        const taken = Wheel.take(area.wheelState, wheel.angleDelta.y, wheel.phase, Date.now(), area.stepsPerSwipe);
        area.wheelState = taken.state;
        const one = taken.steps > 0 ? 1 : -1;
        for (let i = 0; i < Math.abs(taken.steps); i++)
            area.stepped(one);
    }
}
