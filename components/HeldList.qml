import QtQuick
import "../singletons/listorder.js" as Order

// `source` for a Repeater, except that while `hold` is true its rows keep
// their places: new items join at the end and items that left drop out, but
// nothing moves up or down. A list sorted live (by signal, by name) otherwise
// rebuilds under the pointer, and a click lands on whatever row moved there.
// `items` is only replaced when its contents change, so the Repeater does not
// rebuild its rows for an update that keeps the order.
QtObject {
    id: list

    property var source: []
    property bool hold: false
    property var items: []

    function update() {
        const live = Array.from(list.source || []);
        const next = list.hold ? Order.held(list.items, live) : live;
        if (!Order.same(next, list.items))
            list.items = next;
    }

    onSourceChanged: list.update()
    onHoldChanged: list.update()
    Component.onCompleted: list.update()
}
