# Testing (what is checked, and what cannot be checked here)

Claude works on Linux with no Swift compiler and no device, so the Swift is only syntax-checked. Behavior is tested in the
web check version (`viewer/slice.html`), which has the same rules, and in model tests.

- `node tools/playthrough.js [ids]` (with `python3 -m http.server 8765` running): every banked page, in a real browser.
  Guided (wrong color changes nothing, real taps land, reload mid-way keeps progress, plays to 100% with no blank regions,
  finished flag, wake-up animates, sounds fire once), Cozy (signs, never touches Guided progress), Daily (streak list gets the
  day, the page is not marked finished), and phone landscape / iPad portrait / iPad landscape (numbers visible, smallest numbered
  region at least 43 px, plays to 100%). Last run Jan 1 2027: all 14 pages pass.
- `node tools/sync_model.test.js` (iCloud merge, 11), `tools/gc_model.test.js` (Game Center, 11), `tools/daily_model.test.js`
  (daily and streak, 20).
- `python3 tools/check_audio.py` (audio files against the licence table).
- `tools/compare.py` (played page against the original art; run by the tracer on every trace).
- Swift: tree-sitter syntax parse only (`tree-sitter-swift`), 0 problems across 18 files. Not compiled.

Cannot be checked here: that the Swift compiles, the iCloud / Game Center / StoreKit / notification / audio / haptics behavior
on a device, and anything about how it sounds or feels.
