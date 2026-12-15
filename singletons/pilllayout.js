.pragma library

// Pills that plugins add (singletons/Plugins.qml), and their places in bar.json.
//
// The bar learns which plugins it has a moment after it has read bar.json, and
// a plugin can be missing for one start. So an id in bar.json that the bar has
// no pill for is not thrown away. It is "parked": left out of the layout the
// bar works with, remembered with the ids that came after it in its group, and
// written back in that place whenever bar.json is saved. When its pill arrives
// it is taken from the parked ones and put back where it stood.

// A plugin's folder name, which is also its pill's id: lower-case letters,
// digits and hyphens, starting with a letter, 32 characters at most.
function validId(id) {
    return typeof id === "string" && /^[a-z][a-z0-9-]{0,31}$/.test(id);
}

// `list` with `ids` put in after `anchor` (at the end when it is not there).
function insertAfter(list, anchor, ids) {
    const out = list.slice();
    const at = out.indexOf(anchor);
    if (at === -1)
        return out.concat(ids);
    out.splice.apply(out, [at + 1, 0].concat(ids));
    return out;
}

// The ids of a stored layout and hidden list that are not in `known`, each as
// { id, side, before, hidden }: `before` is what followed it in its group, in
// order, and `side` is "" for one that was only in the hidden list.
function park(layout, hidden, known, sides) {
    const stored = (layout && typeof layout === "object") ? layout : {};
    const hid = Array.isArray(hidden) ? hidden : [];
    const out = [];
    const seen = [];
    for (let s = 0; s < sides.length; s++) {
        const list = Array.isArray(stored[sides[s]]) ? stored[sides[s]] : [];
        for (let i = 0; i < list.length; i++) {
            const id = list[i];
            if (!validId(id) || known.indexOf(id) !== -1 || seen.indexOf(id) !== -1)
                continue;
            seen.push(id);
            out.push({
                id: id,
                side: sides[s],
                before: list.slice(i + 1).filter((next) => validId(next) && next !== id),
                hidden: hid.indexOf(id) !== -1
            });
        }
    }
    for (let h = 0; h < hid.length; h++) {
        const id = hid[h];
        if (!validId(id) || known.indexOf(id) !== -1 || seen.indexOf(id) !== -1)
            continue;
        seen.push(id);
        out.push({ id: id, side: "", before: [], hidden: true });
    }
    return out;
}

// Puts a parked id into its group's list: in front of the first of the ids
// that followed it which is there, else at the end.
function place(list, entry) {
    if (list.indexOf(entry.id) !== -1)
        return;
    for (let i = 0; i < entry.before.length; i++) {
        const at = list.indexOf(entry.before[i]);
        if (at !== -1) {
            list.splice(at, 0, entry.id);
            return;
        }
    }
    list.push(entry.id);
}

function copyOf(layout, sides) {
    const out = {};
    for (let s = 0; s < sides.length; s++)
        out[sides[s]] = ((layout && layout[sides[s]]) || []).slice();
    return out;
}

// The layout to write to bar.json: `layout` with every parked id back in its
// place. Last to first, so that two parked neighbours keep their order (the
// first one finds the second already there).
function withParked(layout, parked, sides) {
    const out = copyOf(layout, sides);
    for (let i = parked.length - 1; i >= 0; i--) {
        if (out[parked[i].side])
            place(out[parked[i].side], parked[i]);
    }
    return out;
}

// The hidden list to write to bar.json.
function hiddenWithParked(hidden, parked) {
    const out = hidden.slice();
    for (let i = 0; i < parked.length; i++) {
        if (parked[i].hidden && out.indexOf(parked[i].id) === -1)
            out.push(parked[i].id);
    }
    return out;
}

// Pills have arrived: every parked id that is in `known` now goes back into
// the layout (and into `hidden` if it was switched off). One that was only in
// the hidden list has no place yet; the caller gives it its default one.
// Returns { layout, hidden, parked } with what is still parked.
function adopt(layout, hidden, parked, known, sides) {
    const out = copyOf(layout, sides);
    const hid = hidden.slice();
    const rest = [];
    for (let i = parked.length - 1; i >= 0; i--) {
        const entry = parked[i];
        if (known.indexOf(entry.id) === -1) {
            rest.unshift(entry);
            continue;
        }
        if (out[entry.side])
            place(out[entry.side], entry);
        if (entry.hidden && hid.indexOf(entry.id) === -1)
            hid.push(entry.id);
    }
    return { layout: out, hidden: hid, parked: rest };
}
