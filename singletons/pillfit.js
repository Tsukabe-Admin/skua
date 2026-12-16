.pragma library

// What a bar does when its pills ask for more room than it has
// (components/BarContent.qml). The left group starts at the bar's left end,
// the right group ends at its right end and the centre group lies between
// them; without this, groups that do not fit are drawn over each other.
//
// 1. Pills that can be cut give way first, in the order they stand on the bar
//    (the window title, then the media title), each down to its least width.
// 2. Then an optional pill goes altogether, and nothing on the bar says so
//    (the window title: it comes and goes with the focused window, and should
//    not push another pill off the bar each time it comes). Which other pills
//    are left out is settled without it; it has the room that is over then.
// 3. When that is not enough, pills are left out one at a time, from the group
//    that takes the most room, at its end nearest the middle of the bar: the
//    last pill of the left and of the centre group, the first of the right
//    one. A group gives its last pill only when no group has two. So the pills
//    at the bar's two ends and the first of the centre go last, and the order
//    on the Layout tab decides what stays. A marker pill joins the right
//    group, at that end, in place of what is left out.
//
// The answer follows from what the pills ask for, never from what the bar
// shows: a pill cannot come back by having been left out.
//
// 4. A readout that is a digit wider every few seconds would send a pill off
//    a nearly full bar and back each time. So a pill that went comes back
//    only when there is room to spare (`slack`), for as long as the same
//    pills ask, on a bar of the same width, for about as much room as when
//    the answer was last worked out afresh (within `slack`, at their least
//    widths). That is all the answer before is used for. When a pill comes or
//    goes, when the bar's width changes, or when the pills ask for clearly
//    more or less (a pill gets its text, a long title becomes a short one),
//    the answer is worked out afresh, as if the bar had just started. And an
//    optional pill is back at once, without room to spare, when other pills
//    have gone or come back since it went.
//    What is kept away never breaks the order of rule 3: a pill comes back
//    only when no pill of its own group that stands further from the middle
//    of the bar is away. A group's left-out pills are always those at its
//    inner end, whatever went before.

// A group's width with its pills at their "width" or their "min". A group of
// `mergeAt` pills or more is one island and has no spacing, unless `open` asks
// for the width it has while its spacing is still open.
function groupWidth(pills, key, opts, open) {
    let sum = 0;
    for (let i = 0; i < pills.length; i++)
        sum += pills[i][key];
    return pills.length === 0 ? 0 : sum + (!open && pills.length >= opts.mergeAt ? 0 : opts.spacing) * (pills.length - 1);
}

// The room the three groups take, with the gaps the bar keeps between them.
function need(rows, key, opts, open) {
    const sides = groupWidth(rows.left, key, opts, open) + groupWidth(rows.right, key, opts, open);
    if (rows.center.length > 0)
        return sides + groupWidth(rows.center, key, opts, open) + 2 * opts.gap;
    return sides + (rows.left.length > 0 && rows.right.length > 0 ? opts.gap : 0);
}

// The groups without the pills `gone` and `out`; with `marked`, the marker
// leads the right group.
function standing(rows, gone, out, marked, opts) {
    const kept = {};
    for (const side of ["left", "center", "right"])
        kept[side] = rows[side].filter((pill) => gone.indexOf(pill.id) === -1 && out.indexOf(pill.id) === -1);
    if (marked)
        kept.right.unshift({ id: "", width: opts.mark, min: opts.mark });
    return kept;
}

// The widest group, at its pills' least widths, that has `own` pills or more
// to give (the marker, first in the right group, is not one); "" for none.
function widest(kept, own, opts) {
    let from = "";
    for (const side of ["right", "left", "center"]) {
        if (kept[side].length - (side === "right" ? 1 : 0) >= own
                && (from === "" || groupWidth(kept[side], "min", opts) > groupWidth(kept[from], "min", opts)))
            from = side;
    }
    return from;
}

// Whether every pill that stands further from the middle of the bar than the
// left-out pill `id`, in its group, is on the bar: of a group's left-out
// pills, the one that may come back. The left and the centre group give
// their last pill first, the right group its first.
function outermost(rows, out, id) {
    for (const side of ["left", "center", "right"]) {
        const pills = rows[side];
        const at = pills.findIndex((pill) => pill.id === id);
        if (at === -1)
            continue;
        for (let i = side === "right" ? at + 1 : 0; i < (side === "right" ? pills.length : at); i++) {
            if (out.indexOf(pills[i].id) !== -1)
                return false;
        }
        return true;
    }
    return false;
}

// rows: { left, center, right }, each the pills of that group that have
// something to show, in order: { id, width, min, optional } (`min` below
// `width` for a pill that can be cut).
// opts: { room, gap, spacing, mergeAt, mark, slack }: the bar's width between
// its paddings, the gap between two groups, the spacing inside one, the number
// of pills from which a group is one island, the marker pill's width, and the
// room there must be to spare before a pill that went comes back.
// before: an earlier answer, if there is one. The bar gives the one it had
// when it was last at rest, not those of the frames while a width glides.
//
// Answers { caps, gone, out, tight, key, asked }: the width to cut a pill to,
// by id; the ids of the optional pills that went; the ids of the pills left
// out, which the marker stands for, in the order they went; whether the groups
// would not fit with every group's spacing open (so nothing may glide just
// then); and, for the next call to compare, which pills on what width the
// answer was given for and how much they asked for when it was last worked
// out afresh.
function fit(rows, opts, before) {
    const answer = { caps: {}, gone: [], out: [], tight: false, key: "", asked: 0 };
    // No width yet: the bar has not been placed.
    if (!(opts.room > 0))
        return answer;
    const all = rows.left.concat(rows.center, rows.right);
    const slack = opts.slack || 0;
    answer.key = all.map((pill) => pill.id).join(" ") + " in " + opts.room;
    answer.asked = all.reduce((sum, pill) => sum + pill.min, 0);
    answer.tight = need(rows, "width", opts, true) > opts.room;
    let was = { gone: [], out: [] };
    if (before && before.key === answer.key && Math.abs(answer.asked - before.asked) <= slack) {
        was = before;
        answer.asked = before.asked;
    }
    if (was.gone.length === 0 && was.out.length === 0 && need(rows, "width", opts) <= opts.room)
        return answer;

    // Whether the groups fit, every pill at its least width, without these
    // pills and with `spare` to spare.
    const fits = (gone, out, spare) => need(standing(rows, gone, out, out.length > 0, opts), "min", opts) <= opts.room - spare;

    // What went before is away to begin with. The optional pills go while
    // that is needed, then pills are left out; the marker's room is counted
    // from the first.
    const optional = all.filter((pill) => pill.optional).map((pill) => pill.id);
    let gone = optional.filter((id) => was.gone.indexOf(id) !== -1);
    const goneBefore = gone.length;
    let out = was.out.slice();
    for (let i = 0; i < optional.length && !fits(gone, out, 0); i++) {
        if (gone.indexOf(optional[i]) === -1)
            gone.push(optional[i]);
    }
    while (!fits(gone, out, 0)) {
        const stands = standing(rows, gone, out, true, opts);
        const from = widest(stands, 2, opts) || widest(stands, 1, opts);
        if (from === "")
            break;
        out.push((from === "right" ? stands.right[1] : stands[from][stands[from].length - 1]).id);
    }
    // The pills that were left out before come back last first, each only
    // when what stands then has room to spare. That is after the others went:
    // a wider pill that had to go just now may have made room for them, but
    // not for one of its own group that stands nearer the middle than it.
    for (let i = was.out.length - 1; i >= 0; i--) {
        if (!outermost(rows, out, was.out[i]))
            continue;
        const fewer = out.filter((id) => id !== was.out[i]);
        if (!fits(gone, fewer, slack))
            break;
        out = fewer;
    }
    // An optional pill is back when its least width fits in what is over. One
    // that was gone before needs room to spare, but only while the same pills
    // are away as then: room that another pill gave by going is its own.
    const same = gone.length === goneBefore && out.join(" ") === was.out.join(" ");
    for (const id of optional) {
        const fewer = gone.filter((other) => other !== id);
        if (fewer.length < gone.length && fits(fewer, out, same && was.gone.indexOf(id) !== -1 ? slack : 0))
            gone = fewer;
    }
    answer.gone = optional.filter((id) => gone.indexOf(id) !== -1);
    answer.out = out;

    const kept = standing(rows, answer.gone, answer.out, answer.out.length > 0, opts);
    let over = need(kept, "width", opts) - opts.room;
    for (const side of ["left", "center", "right"]) {
        for (const pill of kept[side]) {
            const give = Math.min(over, pill.width - pill.min);
            if (give > 0) {
                answer.caps[pill.id] = Math.floor(pill.width - give);
                over -= give;
            }
        }
    }
    return answer;
}
