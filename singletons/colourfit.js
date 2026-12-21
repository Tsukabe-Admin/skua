.pragma library
.import "looks.js" as Looks

// The visible slot order is deliberate: Skua's live dots use tertiary,
// not secondary. Keep the family names out of the editor and its settings.
var roles = ["primary", "tertiary", "secondary"];
var labels = ["Main", "Live", "Apps"];

// OKLab on linear sRGB (Björn Ottosson's D65 matrices). Moving along L with
// a and b constant holds OKLCH hue and chroma until the sRGB gamut runs out.
function lab(hex) {
    var ch = Looks.parseColorChannels(hex);
    var r = Looks.linearizeChannel(ch.r), g = Looks.linearizeChannel(ch.g), b = Looks.linearizeChannel(ch.b);
    var l = Math.cbrt(0.4122214708*r + 0.5363325363*g + 0.0514459929*b);
    var m = Math.cbrt(0.2119034982*r + 0.6806995451*g + 0.1073969566*b);
    var s = Math.cbrt(0.0883024619*r + 0.2817188376*g + 0.6299787005*b);
    return [0.2104542553*l + 0.793617785*m - 0.0040720468*s,
        1.9779984951*l - 2.428592205*m + 0.4505937099*s,
        0.0259040371*l + 0.7827717662*m - 0.808675766*s];
}

function cube(v) { return v*v*v; }

function rgb(L, a, b) {
    var l = cube(L + 0.3963377774*a + 0.2158037573*b);
    var m = cube(L - 0.1055613458*a - 0.0638541728*b);
    var s = cube(L - 0.0894841775*a - 1.291485548*b);
    return [4.0767416621*l - 3.3077115913*m + 0.2309699292*s,
        -1.2684380046*l + 2.6097574011*m - 0.3413193965*s,
        -0.0041960863*l - 0.7034186147*m + 1.707614701*s];
}

function inGamut(v) {
    return v.every(function (c) { return c >= -1e-7 && c <= 1.0000001; });
}

function tone(p, L) {
    var v = rgb(L, p[1], p[2]);
    if (!inGamut(v)) {
        var lo = 0, hi = 1;
        for (var i = 0; i < 14; i++) {
            var k = (lo + hi) / 2;
            if (inGamut(rgb(L, p[1]*k, p[2]*k))) lo = k;
            else hi = k;
        }
        v = rgb(L, p[1]*lo, p[2]*lo);
    }
    return "#" + v.map(function (c) {
        return Looks.channelHex(c <= 0.0031308 ? 12.92*c : 1.055*Math.pow(c, 1/2.4) - 0.055);
    }).join("");
}

// Search against the rounded display value, including gamut reduction. Keep
// the actual pick when it already passes. Infeasible targets get the strongest
// available tone and a warning, never a silently reduced contrast setting.
function fit(hex, lighter, passes) {
    if (passes(hex)) return hex;
    var p = lab(hex), fail = p[0], pass = lighter ? 1 : 0;
    var result = lighter ? "#ffffff" : "#000000";
    for (var i = 0; i < 13; ++i) {
        var mid = (fail + pass) / 2;
        var c = tone(p, mid);
        if (passes(c)) { result = c; pass = mid; }
        else fail = mid;
    }
    return result;
}

function distance(a, b) {
    var p = lab(a), q = lab(b);
    return 100 * Math.hypot(p[0]-q[0], p[1]-q[1], p[2]-q[2]);
}

// Expressive and Fruit Salad intentionally rotate the seed. A pin wins
// over that rotation throughout its ramp; unpinned roles keep the scheme.
function align(hex, p) {
    var q = lab(hex);
    var chroma = Math.hypot(p[1], p[2]);
    var scale = chroma < 0.001 ? 0 : Math.min(1, Math.hypot(q[1], q[2]) / chroma);
    return tone([q[0], p[1]*scale, p[2]*scale], q[0]);
}
function compose(base, picks, sources, scheme, contrast) {
    if (scheme === "scheme-monochrome" || !picks.some(Boolean)) return base;
    var doc = Object.assign({}, base);
    var colors = doc.colors = Object.assign({}, base.colors);
    var dark = {}, light = {};
    // Use Matugen's complete ramp for each pin, not four custom-colour
    // overrides. In particular the fixed pairs must not inherit the base hue.
    roles.forEach(function (role, i) {
        if (!picks[i]) return;
        var src = sources[i].colors;
        var p = lab(picks[i]);
        ["primary", "on_primary", "primary_container", "on_primary_container", "primary_fixed",
         "primary_fixed_dim", "on_primary_fixed", "on_primary_fixed_variant"].forEach(function (name) {
            var key = name.replace("primary", role);
            dark[key] = align(src[name].dark.color, p);
            light[key] = align(src[name].light.color, p);
        });
    });
    [dark, light].forEach(function (out) {
        var isDark = out === dark;
        function value(name) { return colors[name][isDark ? "dark" : "light"].color; }
        var card = value("surface_container_lowest");
        var grounds = [card, value("surface"), value("surface_container_highest")];
        // The lightest background behind an activity dot: the 92% fill of
        // Pills or translucent Frame over white. A solid frame is darker.
        var bar = isDark ? Looks.overColor("#ffffff", card, 0.92) : card;
        var minimum = 4.5 + Math.max(0, contrast) * 2.5;
        roles.forEach(function (role, i) {
            if (!picks[i]) return;
            var on = "on_" + role, container = role + "_container";
            // A low-contrast Material on-colour can itself be too bright
            // (dark scheme) or too dark (light scheme) even at the endpoint.
            var endpoint = isDark ? "#ffffff" : "#000000";
            out[on] = fit(out[on], !isDark, function (c) { return Looks.contrastRatio(c, endpoint) >= minimum; });
            var backgrounds = grounds.concat([out[on]]);
            out[role] = fit(picks[i], isDark, function (c) {
                return Looks.lowestContrast(c, backgrounds) >= minimum && Looks.contrastRatio(c, bar) >= 3;
            });
            // Content and Fidelity can put the container at the chosen tone.
            // Keep a step between it and the action, then recheck its label.
            var level = lab(out[role])[0], next = lab(out[container]);
            if ((level - next[0]) * (isDark ? 1 : -1) < 0.08)
                out[container] = tone(next, level + (isDark ? -0.08 : 0.08));
            function protect(keys, backgrounds) {
                var faces = backgrounds.map(function (key) { return out[key]; });
                var brighter = Looks.lowestContrast("#ffffff", faces) > Looks.lowestContrast("#000000", faces);
                var inkLimit = brighter ? "#ffffff" : "#000000";
                // A single fixed label must work on BOTH fixed surfaces.
                // If even black/white fails, move the limiting face first.
                backgrounds.forEach(function (key, j) {
                    faces[j] = out[key] = fit(out[key], !brighter, function (c) {
                        return Looks.contrastRatio(inkLimit, c) >= minimum;
                    });
                });
                keys.forEach(function (key) {
                    out[key] = fit(out[key], brighter, function (c) { return Looks.lowestContrast(c, faces) >= minimum; });
                });
            }
            protect([on + "_container"], [container]);
            protect([on + "_fixed", on + "_fixed_variant"], [role + "_fixed", role + "_fixed_dim"]);
        });
        if (picks[0]) {
            out.surface_tint = out.primary;
            out.inverse_primary = fit(align(value("inverse_primary"), lab(picks[0])), !isDark, function (c) {
                return Looks.contrastRatio(c, value("inverse_surface")) >= minimum;
            });
        }
    });
    Object.keys(dark).forEach(function (key) {
        colors[key] = { dark: {color:dark[key]}, "default": {color:dark[key]}, light: {color:light[key]} };
    });
    return doc;
}

function diagnose(doc) {
    var warnings = [], limits = [];
    function value(k) { return doc.colors[k].dark.color; }
    var ratios = roles.map(function (role, i) {
        var c = value(role);
        if (distance(c, value("error")) < 5)
            warnings.push(labels[i] + " is close to the error colour.");
        for (var j = 0; j < i; j++) {
            if (distance(c, value(roles[j])) < 4)
                warnings.push(labels[j] + " and " + labels[i] + " look alike.");
        }
        var pairs = [["label", value("on_" + role)], ["card", value("surface_container_lowest")],
            ["surface", value("surface")], ["selection", value("surface_container_highest")]];
        var measured = pairs.map(function (pair) { return {name:pair[0], ratio:Looks.contrastRatio(c, pair[1])}; });
        var lowest = measured.reduce(function (a, b) { return a.ratio < b.ratio ? a : b; });
        limits.push(lowest);
        return measured[0].ratio;
    });
    if (ratios.some(function (v) { return v < 4.5; }))
        warnings.unshift("Text on an accent is below 4.5:1. Raise contrast.");
    if (Looks.contrastRatio(value("tertiary"), value("surface_container_highest")) < 4.5)
        warnings.push("Selected matches in Fuzzel may be hard to read.");
    return { ratios:ratios, limits:limits, warnings:warnings };
}
