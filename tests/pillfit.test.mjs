// What the bar does with pills that do not fit (singletons/pillfit.js). Run with: node --test tests/
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "../singletons/pillfit.js"), "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "");
const { fit, need } = new Function(src + "\nreturn { fit, need };")();

const pill = (id, width, min = width, optional = false) => ({ id, width, min, optional });
// An answer without what it was given for (`key` and `asked`, which only the next call reads).
const plan = (rows, o) => {
    const { key, asked, ...rest } = fit(rows, o);
    return rest;
};
// Numbers below `n` that are the same on every run. The product is taken in whole 32-bit numbers (Math.imul):
// as a plain product it is past what a number holds exactly, and the generator then runs in a loop of some ten
// thousand draws, so that 3000 rounds were about 300 different ones.
const numbers = (seed) => (n) => {
    seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
    return (seed >>> 8) % n;
};
// The Pills look's numbers; `mergeAt: Infinity` is a look whose groups never merge.
const opts = (room, more = {}) => Object.assign({ room, gap: 6, spacing: 6, mergeAt: Infinity, mark: 40 }, more);
// The groups as the bar draws them from an answer: the pills left out gone,
// the marker at the right group's inner end, the cut pills at their caps.
const drawn = (rows, o, answer) => {
    const out = {};
    for (const side of ["left", "center", "right"])
        out[side] = rows[side].filter((p) => !answer.out.includes(p.id) && !answer.gone.includes(p.id))
            .map((p) => pill(p.id, p.id in answer.caps ? answer.caps[p.id] : p.width));
    if (answer.out.length > 0)
        out.right.unshift(pill("", o.mark));
    return out;
};
// Whether each group's left-out pills are those at its end nearest the middle of the bar (the last of the left
// and of the centre group, the first of the right one), with no pill on the bar between them.
const fromTheMiddle = (rows, answer) => ["left", "center", "right"].every((side) => {
    const away = rows[side].filter((p) => !p.optional).map((p) => answer.out.includes(p.id));
    if (side !== "right")
        away.reverse();
    return !away.includes(false) || away.lastIndexOf(true) < away.indexOf(false);
});

test("pills that fit are left alone, to the pixel", () => {
    const rows = { left: [pill("launcher", 40), pill("title", 200, 78)], center: [pill("clock", 180)], right: [pill("system", 100)] };
    // 40 + 6 + 200, 180, 100, and a gap on each side of the centre: 538.
    assert.deepEqual(plan(rows, opts(538)), { caps: {}, gone: [], out: [], tight: false });
    assert.deepEqual(fit(rows, opts(537)).caps, { title: 199 });
});

test("a pill that can be cut gives what is missing, and no pill is left out for it", () => {
    const rows = { left: [pill("launcher", 40), pill("title", 300, 78)], center: [pill("clock", 180)], right: [pill("system", 100)] };
    const answer = fit(rows, opts(538));
    assert.deepEqual(answer.out, []);
    assert.deepEqual(answer.caps, { title: 200 });
});

test("of two pills that can be cut, the one that comes first on the bar is cut to its least before the other gives anything", () => {
    const rows = { left: [pill("title", 300, 78)], center: [pill("clock", 180), pill("media", 250, 78)], right: [pill("system", 100)] };
    // All of it: 300 + 6 + (180 + 6 + 250) + 6 + 100 = 848.
    assert.deepEqual(fit(rows, opts(748)).caps, { title: 200 });
    assert.deepEqual(fit(rows, opts(626)).caps, { title: 78 });
    assert.deepEqual(fit(rows, opts(576)).caps, { title: 78, media: 200 });
});

test("pills are left out from the widest group, at its end nearest the middle, and the marker's width is counted", () => {
    const rows = {
        left: [pill("launcher", 40), pill("workspaces", 100)],
        center: [pill("clock", 180), pill("weather", 70)],
        right: [pill("poke", 90), pill("updates", 60), pill("network", 120), pill("volume", 70), pill("system", 100)],
    };
    // Left 146, centre 256, right 464: with the two gaps 878.
    assert.deepEqual(fit(rows, opts(878)).out, []);
    // One pixel short. The right group is the widest; its first pill goes, and
    // the marker (40) comes: 146 + 256 + 12 + (40 + 60 + 120 + 70 + 100 + 24) = 828.
    assert.deepEqual(fit(rows, opts(877)).out, ["poke"]);
    assert.deepEqual(fit(rows, opts(828)).out, ["poke"]);
    assert.deepEqual(fit(rows, opts(827)).out, ["poke", "updates"]);
    // With network gone the right group is marker, volume, system (222), and
    // all of it 146 + 256 + 222 + 12 = 636. Below that the centre is the widest
    // and gives its last pill.
    assert.deepEqual(fit(rows, opts(636)).out, ["poke", "updates", "network"]);
    assert.deepEqual(fit(rows, opts(635)).out, ["poke", "updates", "network", "weather"]);
    // A group keeps its last pill while another has two: the clock (180, the
    // widest group by then) stays until the launcher, the clock and the system
    // pill are all that is left, at 40 + 180 + (40 + 6 + 100) + 12 = 378.
    assert.deepEqual(fit(rows, opts(378)).out, ["poke", "updates", "network", "weather", "volume", "workspaces"]);
    assert.deepEqual(fit(rows, opts(377)).out, ["poke", "updates", "network", "weather", "volume", "workspaces", "clock"]);
});

test("once pills are left out, a cut pill keeps the room that is over", () => {
    const rows = { left: [pill("launcher", 40), pill("title", 300, 78)], center: [pill("clock", 180)], right: [pill("resources", 130), pill("system", 100)] };
    // At their least: 124 + 180 + 236 + 12 = 552. One short of that, resources
    // goes and the marker comes: 124 + 180 + 146 + 12 = 462, so 89 are over.
    const answer = fit(rows, opts(551));
    assert.deepEqual(answer.out, ["resources"]);
    assert.deepEqual(answer.caps, { title: 78 + 89 });
});

test("an optional pill is cut first, then goes without a marker, before any other pill is left out", () => {
    const rows = { left: [pill("launcher", 40), pill("title", 300, 78, true)], center: [pill("clock", 180)], right: [pill("resources", 130), pill("system", 100)] };
    // At their least: 124 + 180 + 236 + 12 = 552.
    assert.deepEqual(plan(rows, opts(552)), { caps: { title: 78 }, gone: [], out: [], tight: true });
    // One short: the title goes, and the rest has 40 + 180 + 236 + 12 = 468.
    assert.deepEqual(plan(rows, opts(551)), { caps: {}, gone: ["title"], out: [], tight: true });
    assert.deepEqual(plan(rows, opts(468)), { caps: {}, gone: ["title"], out: [], tight: true });
    // Only then is a pill left out, and the marker (40) comes for that one
    // alone: 40 + 180 + 146 + 12 = 378. The 89 that are over hold the title
    // again (78 and its spacing), 5 wider than its least.
    assert.deepEqual(plan(rows, opts(467)), { caps: { title: 83 }, gone: [], out: ["resources"], tight: true });
    // With less over than that it stays away.
    assert.deepEqual(plan(rows, opts(461)), { caps: {}, gone: ["title"], out: ["resources"], tight: true });
});

test("a group of `mergeAt` pills has no spacing: one that fits only as an island is left alone, and is tight", () => {
    const rows = { left: [], center: [], right: [pill("a", 50), pill("b", 50), pill("c", 50), pill("d", 50)] };
    assert.deepEqual(plan(rows, opts(200, { mergeAt: 4 })), { caps: {}, gone: [], out: [], tight: true });
    assert.deepEqual(fit(rows, opts(218, { mergeAt: 4 })).tight, false);
    // The same four in a look that never merges need 218; one short of that,
    // the first goes and the marker (40) comes: 40 + 150 + 18 = 208.
    assert.deepEqual(fit(rows, opts(217)).out, ["a"]);
});

test("a pill that was left out comes back only with room to spare, so a readout that grows and shrinks does not send it to and fro", () => {
    const rows = (readout) => ({ left: [pill("launcher", 40)], center: [pill("clock", 180)], right: [pill("resources", readout), pill("volume", 70), pill("system", 100)] });
    const o = opts(538, { slack: 24 });
    // 40 + 180 + (130 + 70 + 100 + 12) + 12 = 544 with the readout at 130; 538 with it at 124.
    let answer = fit(rows(124), o);
    assert.deepEqual(answer.out, []);
    // A digit wider: it no longer fits, and the readout's pill goes.
    answer = fit(rows(130), o, answer);
    assert.deepEqual(answer.out, ["resources"]);
    // Back and forth between the two widths, it stays away: 538 has nothing to spare.
    for (const readout of [124, 130, 124, 130, 124]) {
        answer = fit(rows(readout), o, answer);
        assert.deepEqual(answer.out, ["resources"], `readout ${readout}`);
    }
    // 24 to spare bring it back: 40 + 180 + (100 + 70 + 100 + 12) + 12 = 514.
    answer = fit(rows(101), o, answer);
    assert.deepEqual(answer.out, ["resources"]);
    answer = fit(rows(100), o, answer);
    assert.deepEqual(answer.out, []);
    // And once back, it stays while it fits at all.
    answer = fit(rows(124), o, answer);
    assert.deepEqual(answer.out, []);
});

test("an optional pill that went comes back only with room to spare, too", () => {
    const rows = (readout) => ({ left: [pill("launcher", 40), pill("title", 300, 78, true)], center: [pill("clock", 180)], right: [pill("resources", readout), pill("system", 100)] });
    const o = opts(552, { slack: 24 });
    // At their least, with the readout at 130: 124 + 180 + 236 + 12 = 552.
    let answer = fit(rows(130), o);
    assert.deepEqual([answer.gone, answer.caps], [[], { title: 78 }]);
    answer = fit(rows(136), o, answer);
    assert.deepEqual(answer.gone, ["title"]);
    for (const readout of [130, 136, 130, 107]) {
        answer = fit(rows(readout), o, answer);
        assert.deepEqual(answer.gone, ["title"], `readout ${readout}`);
    }
    answer = fit(rows(106), o, answer);
    assert.deepEqual([answer.gone, answer.out], [[], []]);
});

test("an optional pill that went is back at once, without room to spare, when another pill is left out after it", () => {
    const rows = (readout) => ({ left: [pill("launcher", 40), pill("title", 300, 78, true)], center: [pill("clock", 180)], right: [pill("poke", 150), pill("resources", readout), pill("system", 100)] });
    const o = opts(570, { slack: 24 });
    // At their least: 124 + 180 + (150 + 70 + 100 + 12) + 12 = 648. The title goes, and that is enough: 564.
    let answer = fit(rows(70), o);
    assert.deepEqual([answer.gone, answer.out], [["title"], []]);
    // The readout is 20 wider, which is within the room to spare, so the answer before counts. 584 does not fit,
    // the first pill of the right group is left out, and with the marker in its place the title's least width
    // fits again: 124 + 180 + (40 + 90 + 100 + 12) + 12 = 558, with 12 to spare. The title did not go for
    // this, so it does not wait for 24.
    answer = fit(rows(90), o, answer);
    assert.deepEqual([answer.gone, answer.out, answer.caps], [[], ["poke"], { title: 90 }]);
    // And nothing changes when asked again.
    assert.deepEqual(fit(rows(90), o, answer), answer);
});

test("a pill that has to go lets one that was left out before come back, so no more are away than the bar needs", () => {
    const rows = (launcher) => ({ left: [pill("launcher", launcher), pill("poke", 160)], center: [pill("clock", 180)], right: [pill("updates", 60), pill("system", 100)] });
    const o = opts(550, { slack: 24 });
    // 206 + 180 + 166 + 12 = 564. With the marker the right group is the widest (212), so its first pill is left
    // out: 206 + 180 + 146 + 12 = 544.
    let answer = fit(rows(40), o);
    assert.deepEqual(answer.out, ["updates"]);
    // The launcher is 20 wider: 564 again, and now the left group is the widest (226), so its last pill goes: 398.
    // That leaves room to spare for the pill that was left out before: 60 + 180 + 212 + 12 = 464. One pill is
    // away, as on a bar that had just started, not two.
    answer = fit(rows(60), o, answer);
    assert.deepEqual(answer.out, ["poke"]);
    assert.deepEqual(fit(rows(60), o).out, ["poke"]);
    // And back: nothing changes, 564 has no room to spare.
    answer = fit(rows(40), o, answer);
    assert.deepEqual(answer.out, ["poke"]);
});

test("a pill does not come back past one of its own group that is away: the order on the bar decides what stays, whatever went before", () => {
    const rows = (workspaces, volume = 53) => ({
        left: [pill("launcher", 41), pill("workspaces", workspaces)],
        center: [pill("clock", 217), pill("weather", 69)],
        right: [pill("undef", 69), pill("ascii", 123), pill("volume", volume), pill("system", 102)],
    });
    // 87 + 292 + 365 + 12 = 756. Without the right group's first pill, and with the marker: 87 + 292 + 336 + 12
    // = 727, to the pixel.
    const o = opts(727, { slack: 26 });
    let answer = fit(rows(40), o);
    assert.deepEqual(answer.out, ["undef"]);
    // The workspaces pill is one pixel wider (its screen has the focus). The next pill of the right group
    // goes: 88 + 292 + 207 + 12 = 599. The first would fit again in the room that gives (674), but it stands
    // nearer the middle than the one that just went, and stays away: the same as on a bar that had just started.
    answer = fit(rows(41), o, answer);
    assert.deepEqual(answer.out, ["undef", "ascii"]);
    assert.deepEqual(fit(rows(41), o).out, ["undef", "ascii"]);
    // The pixel back: 727 for the second pill has no room to spare.
    answer = fit(rows(40), o, answer);
    assert.deepEqual(answer.out, ["undef", "ascii"]);
    // With 26 to spare (the volume pill 26 narrower: 701) the pill that went last is back, and the first one
    // only after it: 730 without the marker does not fit.
    answer = fit(rows(40, 27), o, answer);
    assert.deepEqual(answer.out, ["undef"]);
});

test("when the pills ask for clearly more or less the answer is worked out afresh: a title that became short is back as soon as it fits", () => {
    const rows = (least) => ({ left: [pill("launcher", 40), pill("title", least === 78 ? 300 : least, least, true)], center: [pill("clock", 180)], right: [pill("resources", 130), pill("system", 100)] });
    const o = opts(540, { slack: 24 });
    // At their least: 124 + 180 + 236 + 12 = 552. The title goes.
    let answer = fit(rows(78), o);
    assert.deepEqual(answer.gone, ["title"]);
    // A title of 70 would fit with 4 to spare (544 is over, 536 is not: 116 + 180 + 236 + 12 = 544; so take 66:
    // 112 + 180 + 236 + 12 = 540). 12 less than before is within the room to spare, so it stays away.
    answer = fit(rows(66), o, answer);
    assert.deepEqual(answer.gone, ["title"]);
    // A title of 40 asks for 38 less than when the answer was worked out: afresh, and it fits (514).
    answer = fit(rows(40), o, answer);
    assert.deepEqual([answer.gone, answer.caps], [[], {}]);
    // The other way round: a pill that got its text. 40 + 180 + (60 + 100 + 6) + 12 = 398 fits in 420 with the
    // title away; then the readout has its text, 130, and its pill is left out: the title, with 78, is not kept
    // away by what was before: 124 + 180 + (40 + 100 + 6) + 12 = 462 does not fit, 40 + 180 + 146 + 12 = 378 does.
    const small = opts(420, { slack: 24 });
    const early = { left: [pill("launcher", 40), pill("title", 300, 78, true)], center: [pill("clock", 180)], right: [pill("resources", 60), pill("system", 100)] };
    answer = fit(early, small);
    assert.deepEqual([answer.gone, answer.out], [["title"], []]);
    answer = fit(rows(78), small, answer);
    assert.deepEqual([answer.gone, answer.out], [["title"], ["resources"]]);
    assert.deepEqual(plan(rows(78), small), { caps: {}, gone: ["title"], out: ["resources"], tight: true });
});

test("when a pill comes or goes the answer is worked out afresh: a pill that was left out is back as soon as it fits", () => {
    const right = (readout, caps) => [pill("updates", 60), pill("resources", readout)].concat(caps ? [pill("caps", 20)] : [], [pill("volume", 70), pill("system", 100)]);
    const rows = (readout, caps) => ({ left: [pill("launcher", 40)], center: [pill("clock", 180)], right: right(readout, caps) });
    const o = opts(620, { slack: 24 });
    // 40 + 180 + (60 + 130 + 20 + 70 + 100 + 24) + 12 = 636: the first pill of the right group is left out,
    // and 40 + 180 + (40 + 130 + 20 + 70 + 100 + 24) + 12 = 616 fits.
    let answer = fit(rows(130, true), o);
    assert.deepEqual(answer.out, ["updates"]);
    // The readout shrinks: 616 would fit, but not with 24 to spare.
    answer = fit(rows(110, true), o, answer);
    assert.deepEqual(answer.out, ["updates"]);
    // Another pill has nothing to show any more: 40 + 180 + (60 + 120 + 70 + 100 + 18) + 12 = 600 fits, and
    // 20 to spare is enough now.
    answer = fit(rows(120, false), o, answer);
    assert.deepEqual(answer.out, []);
    // The same on a bar whose width changed.
    answer = fit(rows(110, true), o, fit(rows(130, true), o));
    assert.deepEqual(answer.out, ["updates"]);
    assert.deepEqual(fit(rows(110, true), opts(621, { slack: 24 }), answer).out, []);
});

test("pills that grow and shrink by less than the room to spare change the bar at most twice, and never leave out more than the wider state needs", (t) => {
    const random = numbers(99);
    let moved = 0;
    for (let round = 0; round < 3000; round++) {
        const base = {};
        for (const side of ["left", "center", "right"]) {
            base[side] = [];
            for (let i = random(6); i > 0; i--) {
                const width = 30 + random(220);
                const cut = random(4) === 0;
                base[side].push(pill(`${side}${i}`, width, cut ? Math.min(width, 90) : width, cut && random(2) === 0));
            }
        }
        // Up to three pills that cannot be cut are wider in the second state, by 23 in all at most.
        let left = 23;
        const wider = {};
        for (const side of ["left", "center", "right"]) {
            for (const p of base[side]) {
                if (p.min === p.width && left > 0 && random(3) === 0) {
                    wider[p.id] = 1 + random(Math.min(left, 12));
                    left -= wider[p.id];
                }
            }
        }
        const state = (wide) => {
            const rows = {};
            for (const side of ["left", "center", "right"])
                rows[side] = base[side].map((p) => wide && wider[p.id] ? pill(p.id, p.width + wider[p.id], p.width + wider[p.id], p.optional) : p);
            return rows;
        };
        const o = opts(100 + random(1900), { mergeAt: random(2) === 0 ? 4 : Infinity, spacing: 4 + random(3), slack: 24 });
        const first = random(2) === 0;
        const off = (answer) => answer.out.length + answer.gone.length;
        const most = Math.max(off(fit(state(true), o)), off(fit(state(false), o)));
        let answer = null;
        const seen = [];
        for (let step = 0; step < 8; step++) {
            const rows = state(step % 2 === 0 ? first : !first);
            answer = fit(rows, o, answer);
            seen.push(JSON.stringify([answer.out, answer.gone]));
            const stands = drawn(rows, o, answer);
            assert.ok(need(stands, "width", o) <= o.room || stands.left.length + stands.center.length + stands.right.filter((p) => p.id !== "").length === 0, `round ${round} step ${step}: fits`);
            assert.ok(off(answer) <= most, `round ${round} step ${step}: ${seen[step]} leaves out more than ${most}`);
            assert.ok(fromTheMiddle(rows, answer), `round ${round} step ${step}: ${seen[step]} is not each group's end nearest the middle`);
        }
        for (let step = 3; step < 8; step++)
            assert.equal(seen[step], seen[2], `round ${round}: ${seen.join(" ")}`);
        if (seen[0] !== seen[2])
            moved++;
    }
    // The states differ often enough for the test to mean something.
    t.diagnostic(`rounds in which growing and shrinking changed the bar: ${moved} of 3000`);
    assert.ok(moved > 30, `only ${moved} rounds in which the bar changed at all`);
});

test("a bar that has no width yet leaves everything as it is", () => {
    const rows = { left: [pill("launcher", 40)], center: [pill("clock", 180)], right: [pill("system", 100)] };
    assert.deepEqual(plan(rows, opts(0)), { caps: {}, gone: [], out: [], tight: false });
    assert.deepEqual(plan(rows, opts(-12)), { caps: {}, gone: [], out: [], tight: false });
});

test("whatever the pills ask for, what the bar draws fits, or nothing more can be left out", (t) => {
    const random = numbers(20261215);
    // How many rounds had each thing worth trying, so that the test cannot quietly stop trying it.
    const tried = { cut: 0, optional: 0, island: 0, fits: 0, capped: 0, gone: 0, out: 0, earlier: 0 };
    const kinds = new Set();
    for (let round = 0; round < 3000; round++) {
        let next = 0;
        const group = () => Array.from({ length: random(8) }, () => {
            const width = 20 + random(280);
            return pill("p" + next++, width, random(4) === 0 ? Math.min(width, 30 + random(60)) : width, random(6) === 0);
        });
        const rows = { left: group(), center: group(), right: group() };
        const o = opts(100 + random(1900), { mergeAt: random(2) === 0 ? 4 : Infinity, spacing: 4 + random(3) });
        const answer = fit(rows, o);
        // With room to spare asked for and the same answer as the one before, nothing changes;
        // and whatever was left out before, what is drawn fits.
        const sticky = Object.assign({}, o, { slack: 24 });
        assert.deepEqual(fit(rows, sticky, fit(rows, sticky)), fit(rows, sticky), `round ${round}`);
        const all = [].concat(rows.left, rows.center, rows.right);
        const earlier = { key: answer.key, asked: answer.asked, gone: all.filter((p) => p.optional && random(2) === 0).map((p) => p.id), out: all.filter((p) => !p.optional && random(3) === 0).map((p) => p.id) };
        const after = fit(rows, sticky, earlier);
        kinds.add(JSON.stringify([rows, o]));
        tried.cut += all.some((p) => p.min < p.width) ? 1 : 0;
        tried.optional += all.some((p) => p.optional) ? 1 : 0;
        tried.island += o.mergeAt === 4 && [rows.left, rows.center, rows.right].some((group) => group.length >= 4) ? 1 : 0;
        tried.fits += need(rows, "width", o) <= o.room ? 1 : 0;
        tried.capped += Object.keys(answer.caps).length > 0 ? 1 : 0;
        tried.gone += answer.gone.length > 0 ? 1 : 0;
        tried.out += answer.out.length > 0 ? 1 : 0;
        tried.earlier += JSON.stringify([after.gone, after.out]) !== JSON.stringify([answer.gone, answer.out]) ? 1 : 0;
        const stands = drawn(rows, sticky, after);
        assert.ok(need(stands, "width", sticky) <= sticky.room || stands.left.length + stands.center.length + stands.right.filter((p) => p.id !== "").length === 0, `round ${round}: after an earlier answer`);
        const shown = drawn(rows, o, answer);
        const left = shown.left.length + shown.center.length + shown.right.filter((p) => p.id !== "").length;
        assert.ok(need(shown, "width", o) <= o.room || left === 0, `round ${round}: ${need(shown, "width", o)} in ${o.room}`);
        assert.ok(fromTheMiddle(rows, answer), `round ${round}: ${JSON.stringify(answer.out)} is not each group's end nearest the middle`);
        // Nothing is cut or left out while everything fits as it is.
        if (need(rows, "width", o) <= o.room)
            assert.deepEqual([answer.caps, answer.gone, answer.out], [{}, [], []], `round ${round}`);
        // No pill goes while cutting would have been enough.
        if (need(rows, "min", o) <= o.room)
            assert.deepEqual([answer.gone, answer.out], [[], []], `round ${round}`);
        // Only optional pills go without a marker, and which other pills are
        // left out is the same as if no optional pill were there.
        const optional = [].concat(rows.left, rows.center, rows.right).filter((p) => p.optional).map((p) => p.id);
        assert.ok(answer.gone.every((id) => optional.includes(id)), `round ${round}`);
        const bare = { left: rows.left.filter((p) => !p.optional), center: rows.center.filter((p) => !p.optional), right: rows.right.filter((p) => !p.optional) };
        assert.deepEqual(answer.out, fit(bare, o).out, `round ${round}`);
        for (const side of ["left", "center", "right"]) {
            for (const p of rows[side]) {
                if (p.id in answer.caps)
                    assert.ok(answer.caps[p.id] < p.width && answer.caps[p.id] >= Math.floor(p.min), `round ${round}: ${p.id}`);
            }
        }
    }
    t.diagnostic(`different rounds: ${kinds.size} of 3000; rounds that tried: ${JSON.stringify(tried)}`);
    assert.ok(kinds.size >= 2990, `only ${kinds.size} different rounds`);
    for (const what in tried)
        assert.ok(tried[what] >= 150, `only ${tried[what]} rounds tried "${what}"`);
});
