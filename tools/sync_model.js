// The iCloud merge rules for Painted Shelf, as a small model that can be tested here.
// source/Sources/SyncMerge.swift is a line-for-line port. Keep the two in step. See docs/ICLOUD-SYNC.md.
//
// Goal (Kelly, Dec 30): progress follows the player across iPhone and iPad without losing or overwriting anything.

const stable = o => JSON.stringify(o, Object.keys(o).sort());

// One page in one mode: { filled: [ids], selected, colors: {id: hex}, selectedHex, updated: seconds, epoch: int }
function mergeProgress(a, b) {
  a = a || { filled: [], colors: {}, updated: 0, epoch: 0 };
  b = b || { filled: [], colors: {}, updated: 0, epoch: 0 };
  // A deliberate reset bumps the epoch. The higher epoch wins whole, so a reset is not undone by an old device.
  if ((a.epoch || 0) !== (b.epoch || 0)) return structuredClone((a.epoch || 0) > (b.epoch || 0) ? a : b);
  // Same epoch: nothing is ever dropped. The newer edit only decides conflicts (same region, different color)
  // and the "last used color". Equal times break the tie the same way on both devices.
  const aNewer = a.updated > b.updated || (a.updated === b.updated && stable(a) >= stable(b));
  const [n, o] = aNewer ? [a, b] : [b, a];
  const out = {
    filled: [...new Set([...(o.filled || []), ...(n.filled || [])])].sort(),
    colors: { ...(o.colors || {}), ...(n.colors || {}) },
    updated: Math.max(a.updated || 0, b.updated || 0),
    epoch: a.epoch || 0,
  };
  if (n.selected !== undefined) out.selected = n.selected; else if (o.selected !== undefined) out.selected = o.selected;
  if (n.selectedHex !== undefined) out.selectedHex = n.selectedHex; else if (o.selectedHex !== undefined) out.selectedHex = o.selectedHex;
  return out;
}

// Finished pages, seen tutorial hints: a set. Once true, true everywhere.
const mergeSet = (a, b) => [...new Set([...(a || []), ...(b || [])])].sort();

// Signed & Shelved dates: { pageID: isoDate }. The earliest date is the real one.
function mergeSigned(a, b) {
  const out = { ...(a || {}) };
  for (const [k, v] of Object.entries(b || {})) out[k] = out[k] && out[k] <= v ? out[k] : v;
  return out;
}

// Settings: { key: { v, t } }. The most recently changed value wins, per setting.
function mergeSettings(a, b) {
  const out = { ...(a || {}) };
  for (const [k, e] of Object.entries(b || {})) {
    const m = out[k];
    if (!m || e.t > m.t || (e.t === m.t && stable(e) > stable(m))) out[k] = e;
  }
  return out;
}

module.exports = { mergeProgress, mergeSet, mergeSigned, mergeSettings };
