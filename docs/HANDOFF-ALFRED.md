# Handoff for Alfred (Xcode build)

Painted Shelf is a coloring game. iOS native Swift app first, then web, then Android
(Kelly's ruling, Dec 29, 2026). Claude writes the code on Linux and cannot compile
Swift, so you are the first to build it. Expect small compile errors. Please report them.

## What this first build is
A single test screen that loads `pages/sample.json` and draws it. You can pick a color,
tap a region to fill it, and tap a wrong color to see the number pulse once. A stats line
shows region count, right and wrong taps, and how many regions are smaller than 44 pt.
No navigation, saving, sound or wake-up animation yet.

## Set up (once)
1. Xcode: File > New > Project > iOS > App. Product name `PaintedShelf`, Interface SwiftUI,
   Language Swift. Minimum iOS 16 or later (the tap gesture needs 16). Save it in
   `ios/` in this repo (Alfred owns `ios/`; Claude owns everything else).
2. Delete the template's `PaintedShelfApp.swift` and `ContentView.swift`.
3. Add the five files in `source/Sources/` to the app target (drag them in, tick "Add to targets").
4. Add `pages/sample.json` to the app target too. Tick "Copy items if needed" off, and check
   it appears under Build Phases > Copy Bundle Resources. Without this the app shows
   "Could not load the page".
5. Run on an iPhone simulator.

## What a good run looks like
- The cottage appears with numbers on each area and six colored circles at the bottom.
- Tap a wrong color then a region: nothing fills and its number grows once.
- Tap the right color then the region: it fills and the number disappears.
- The stats line says `quick: 9 regions, 6 colors` and `Below 44 pt: 5` (or close, it
  depends on the screen size).

## What to send back (in #painted-shelf)
- Every compile error, copied exactly, with file and line.
- A screenshot of the running screen.
- The stats line text.
- Xcode version and the iOS version you built for.
If you fix a compile error yourself, please say which file and what you changed so Claude
can keep the same fix.

## Rules
- Don't edit `docs/REGION-FORMAT.md`, `CONCEPT.md` or files in `pages/`. Report problems instead.
- No licences, art or sound have been added yet. Don't add any.
- Nothing here is final. The format is a v0 draft until the two-page test is done.

## Files
- `PageModel.swift`: the page file's shape, and the loader.
- `SVGPathParser.swift`: reads region outlines (absolute M, L, H, V, C, Z only).
- `PageViewModel.swift`: taps, fills, wrong-tap pulse, the small-region count.
- `PageView.swift`: the drawing, palette and stats.
- `PaintedShelfApp.swift`: the app entry and the test screen.
