.pragma library

// A list that holds still under the pointer, for HeldList.qml.

// live's items in the order `shown` has them, then the ones not shown yet in
// live's order. Items are compared by identity; one that left live is gone.
function held(shown, live) {
    const out = shown.filter((item) => live.includes(item));
    for (const item of live) {
        if (!out.includes(item))
            out.push(item);
    }
    return out;
}

// The same items in the same order.
function same(a, b) {
    return a.length === b.length && a.every((item, i) => item === b[i]);
}
