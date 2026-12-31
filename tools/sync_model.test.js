const assert = require('assert'); const { mergeProgress: mp, mergeSet, mergeSigned, mergeSettings } = require('./sync_model');
let n = 0; const t = (name, f) => { f(); n++; console.log('ok  ' + name); };
const P = (o) => ({ filled: [], colors: {}, updated: 0, epoch: 0, ...o });

t('two devices color different regions: both kept', () => {
  const r = mp(P({ filled: ['r01', 'r02'], updated: 10 }), P({ filled: ['r03'], updated: 20 }));
  assert.deepStrictEqual(r.filled, ['r01', 'r02', 'r03']);
});
t('Cozy: different regions both kept, conflict goes to the newer edit', () => {
  const a = P({ colors: { r01: '#111111', r02: '#222222' }, selectedHex: '#222222', updated: 10 });
  const b = P({ colors: { r02: '#999999', r03: '#333333' }, selectedHex: '#333333', updated: 20 });
  const r = mp(a, b);
  assert.deepStrictEqual(r.colors, { r01: '#111111', r02: '#999999', r03: '#333333' });
  assert.strictEqual(r.selectedHex, '#333333');
});
t('a reset wins over an older device, and is not undone', () => {
  const resetOnA = P({ filled: [], colors: {}, updated: 30, epoch: 1 });
  const oldB = P({ filled: ['r01', 'r02', 'r03'], updated: 25, epoch: 0 });
  assert.deepStrictEqual(mp(resetOnA, oldB).filled, []);
  assert.deepStrictEqual(mp(oldB, resetOnA).filled, []);
});
t('after a reset both devices keep adding at the new epoch', () => {
  const a = P({ filled: ['r05'], updated: 40, epoch: 1 }), b = P({ filled: ['r06'], updated: 41, epoch: 1 });
  assert.deepStrictEqual(mp(a, b).filled, ['r05', 'r06']);
});
t('merging is order-independent (same answer on both devices)', () => {
  const a = P({ filled: ['r01'], colors: { r01: '#aaaaaa' }, selected: 2, updated: 5 });
  const b = P({ filled: ['r02'], colors: { r01: '#bbbbbb' }, selected: 3, updated: 5 });   // same time: tie
  assert.deepStrictEqual(mp(a, b), mp(b, a));
});
t('merging is idempotent', () => {
  const a = P({ filled: ['r01', 'r04'], colors: { r01: '#abcdef' }, selected: 1, updated: 9 });
  assert.deepStrictEqual(mp(a, a), a);
  const m = mp(a, P({ filled: ['r09'], updated: 3 })); assert.deepStrictEqual(mp(m, a), m);
});
t('a page that exists on one device only comes across whole', () => {
  const a = P({ filled: ['r01'], updated: 4 });
  assert.deepStrictEqual(mp(a, undefined).filled, ['r01']); assert.deepStrictEqual(mp(undefined, a).filled, ['r01']);
});
t('no filled region is ever lost when epochs match (random check)', () => {
  for (let i = 0; i < 500; i++) {
    const ids = Array.from({ length: 30 }, (_, k) => 'r' + k), pick = () => ids.filter(() => Math.random() < .4);
    const a = P({ filled: pick(), updated: Math.random() * 100 | 0 }), b = P({ filled: pick(), updated: Math.random() * 100 | 0 });
    const m = mp(a, b); for (const id of [...a.filled, ...b.filled]) assert(m.filled.includes(id));
    assert.deepStrictEqual(mp(a, b), mp(b, a));
  }
});
t('finished pages and tutorial hints only ever grow', () => {
  assert.deepStrictEqual(mergeSet(['guided:window-cat'], ['guided:teapot-and-cups']), ['guided:teapot-and-cups', 'guided:window-cat']);
});
t('Signed & Shelved keeps the earliest date', () => {
  assert.deepStrictEqual(mergeSigned({ 'window-cat': '2026-12-31T10:00:00Z' }, { 'window-cat': '2026-12-30T09:00:00Z', 'garden-gate': '2027-01-02T00:00:00Z' }),
    { 'window-cat': '2026-12-30T09:00:00Z', 'garden-gate': '2027-01-02T00:00:00Z' });
});
t('settings: the most recent change wins, setting by setting', () => {
  const a = { glide: { v: false, t: 50 }, music: { v: true, t: 10 } }, b = { glide: { v: true, t: 40 }, music: { v: false, t: 60 } };
  assert.deepStrictEqual(mergeSettings(a, b), { glide: { v: false, t: 50 }, music: { v: false, t: 60 } });
  assert.deepStrictEqual(mergeSettings(a, b), mergeSettings(b, a));
});
console.log(`\n${n} passed`);
