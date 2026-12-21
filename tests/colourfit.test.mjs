import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const read = file => readFileSync(new URL(file, import.meta.url), 'utf8');
const js = name => read(`../singletons/${name}.js`).replace(/^\.(pragma|import).*$/gm, '');
const looks = new Function(`${js('looks')}\nreturn {parseColorChannels, linearizeChannel, channelHex, overColor, contrastRatio, lowestContrast};`)();
const fit = new Function('Looks', `${js('colourfit')}\nreturn {compose, diagnose, lab, tone, distance};`)(looks);
const sync = new Function(`${js('themesync')}\nreturn {recipes, fingerprint, complete, paletteOf};`)();
const base = JSON.parse(read('fixtures/matugen-4.2.0-colors.json'));
const vibrant = 'scheme-vibrant';

test('RGB round trip preserves saturated, neutral and near-black pixels', () => {
    for (const c of ['#b92025', '#000001', '#0066ff', '#808080', '#ffffff', '#00ff00']) {
        const p = fit.lab(c);
        assert.equal(fit.tone(p, p[0]), c);
    }
});

test('Main, Live, Apps fit on the card, their text and selected launcher surface', () => {
    const pins = ['#b92025', '#faaa6d', '#faabb0'];
    const before = JSON.stringify(base);
    const doc = fit.compose(base, pins, [base,base,base], vibrant, 0);
    assert.equal(JSON.stringify(base), before);
    assert.ok(sync.complete(doc));
    assert.equal(sync.paletteOf(doc).live, pins[1]);
    assert.equal(doc.colors.secondary.dark.color, pins[2]);
    assert.equal(doc.colors.primary.dark.color, doc.colors.surface_tint.dark.color);
    assert.notEqual(doc.colors.primary.dark.color, doc.colors.primary.light.color);
    assert.deepEqual(doc.colors.error, base.colors.error);
    assert.ok(fit.diagnose(doc).warnings.some(s => s.includes('error')));
    for (const key of ['primary','secondary','tertiary']) {
        for (const mode of ['light','dark','default']) {
            const c = name => doc.colors[name][mode].color;
            assert.ok(looks.lowestContrast(c(key), [c('on_'+key), c('surface'), c('surface_container_highest'), c('surface_container_lowest')]) >= 4.5);
            assert.ok(looks.contrastRatio(c('on_'+key+'_container'), c(key+'_container')) >= 4.5);
            if (mode === 'dark') {
                const bar = looks.overColor('#ffffff', c('surface_container_lowest'), 0.92);
                assert.ok(looks.contrastRatio(c(key), bar) >= 3);
            }
        }
    }
});

test('a live-only pin borrows fixed roles from the alternate source, never a previous preview', () => {
    const source = structuredClone(base);
    source.colors.primary_fixed.dark.color = '#ffffdf';
    const doc = fit.compose(base, ['', '#418899', ''], [base,source,null], vibrant, 0);
    assert.ok(fit.distance(doc.colors.tertiary_fixed.default.color, '#ffffff') < 7);
    assert.notEqual(doc.colors.tertiary_fixed.default.color, doc.colors.tertiary_fixed.light.color);
    assert.deepEqual(doc.colors.primary, base.colors.primary);
    assert.deepEqual(doc.colors.secondary, base.colors.secondary);
    assert.equal(fit.compose(base, ['','#418899',''], [base,source,null], 'scheme-monochrome', 0), base);
    assert.equal(fit.compose(base, ['','',''], [base,null,null], vibrant, 0), base);
});

test('two mid-tone fixed backgrounds cannot strand their common label below the contrast floor', () => {
    const src = structuredClone(base);
    src.colors.primary_fixed.light.color = '#ae666b';
    src.colors.primary_fixed_dim.light.color = '#813840';
    const doc = fit.compose(base, ['', '', '#faabb0'], [base, null, src], vibrant, 0.25);
    const light = name => doc.colors[name].light.color;
    for (const face of ['secondary_fixed', 'secondary_fixed_dim']) {
        for (const label of ['on_secondary_fixed', 'on_secondary_fixed_variant'])
            assert.ok(looks.contrastRatio(light(face), light(label)) >= 5.125);
    }
});

test('saturated red and blue pins do not lose readability at high contrast', () => {
    const doc = fit.compose(base, ['#000003','#da0000','#0000ff'], [base,base,base], vibrant, 1);
    assert.ok(fit.diagnose(doc).ratios.every(r => r >= 7));
    const partial = structuredClone(doc);
    delete partial.colors.primary.light;
    assert.equal(sync.complete(partial), false);
});

test('recipes follow content, ignore malformed entries and never implicitly pin support colours in One', () => {
    const id = 'a'.repeat(64);
    const pin = {hex:'#AF243b',x:0,y:7,size:5};
    const raw = {mode:'one',scheme:vibrant,contrast:-0.5,pins:[pin,pin,pin]};
    const all = sync.recipes({[id]:raw, invalid:raw, ['b'.repeat(64)]:{...raw, pins:[{hex:'no'},null,null]}}, [vibrant]);
    assert.deepEqual(Object.keys(all), [id]);
    assert.deepEqual(all[sync.fingerprint(`${id}  -\n`)].pins, [{...pin,hex:'#af243b'},null,null]);
    assert.equal(all[sync.fingerprint('c'.repeat(64)+'  -')], undefined);
});
