.pragma library

// mapToItem() reads no property a binding can follow: a binding that places a
// popup under a pill with it is worked out once and stays put when the pill
// moves (a neighbour grows, the row re-centres). Called inside that binding,
// this reads the position of the item and of every item above it, so any of
// them moving runs the binding again. The sum itself means nothing.
function chain(item) {
    let sum = 0;
    for (let it = item; it; it = it.parent)
        sum += it.x + it.y;
    return sum;
}
