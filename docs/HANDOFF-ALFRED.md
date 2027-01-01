# Handoff for Alfred (Xcode build)

**Not to be sent to Alfred yet.** Kelly's rule: Alfred isn't told until the Swift compiles, and
that needs someone with Xcode. Who that is stays open. This file is kept current so it is ready.

Painted Shelf is a coloring game. iOS native Swift app first, then web, then Android
(Kelly's ruling, Dec 29, 2026). Claude writes the code on Linux and cannot compile Swift,
so the first Xcode build will show small compile errors. Please report them.

## What this build is
The playable slice so far: a title screen (the shelf-home art), the shelf home with eight
spines that fill with color as Guided pages finish, a book screen with ten page slots that
unlock in order, and the page screen (Guided mode): palette at the bottom, Glide zoom
(toggle in the top bar), fixed-size numbers, a wrong color pulses the number, progress saved.
First launch goes straight into Window Cat; the shelf appears after it is finished.
Cozy mode (free color, any region, repaint freely, no numbers) opens after the first page is finished; finishing a Cozy page plays "Signed & Shelved" (gold frame draws itself, ribbon, plate with name and date). Cozy never unlocks pages or fills spines.
Finishing a Guided page plays the wake-up (Window Cat: stars twinkle, moon glows, steam drifts, cat breathes; other pages: sparkles and a light sweep). It is skipped when iOS Reduce Motion is on.
Settings (gear on the shelf): Glide, Reduce motion, Music and Sound effects (saved, no audio yet), Reminders (one local notification at most, 6 pm the day after the player last opened the app; iOS asks permission when the toggle goes on; no capability needed).
First-time hints (tutorial): four short cards, each shown once and dismissable (first launch, first fill, first wrong color, first Cozy page). Settings has Replay tutorial.
iCloud sync (needs one capability, below). Game Center reporting (9 achievements + leaderboard; needs the Game Center capability and the IDs registered). StoreKit 2 skeleton and Restore Purchases (`docs/STOREKIT.md`; no shop screen yet because nothing sold exists). Daily picture and streak (`docs/DAILY.md`). iPhone/iPad and landscape layout (`docs/LAYOUT.md`; set Device Family and orientations in Xcode). Music and sound plumbing (`docs/AUDIO.md`; no audio files exist yet, the game is silent until Kelly adds approved ones). Soft haptics on fills (`Haptics.swift`, Settings > Haptics). Not built yet: shop screen.

The same rules run and are tested in a browser: `viewer/slice.html` (serve the repo root
with `python3 -m http.server` and open `/viewer/slice.html`).

## Set up (once)
1. Xcode: File > New > Project > iOS > App. Product name `PaintedShelf`, Interface SwiftUI,
   Language Swift. Minimum iOS 16. Save it in `ios/` (Alfred owns `ios/`; Claude owns the rest).
2. Delete the template's `PaintedShelfApp.swift` and `ContentView.swift`.
3. Add every file in `source/Sources/` to the app target (drag them in, tick "Add to targets").
4. Add to the app target and Copy Bundle Resources (untick "Copy items if needed"):
   - `pages/catalog.json` and the 14 page files from `pages/` (not `sample.json`)
   - `assets/shelf-home.jpg`, and add it to an asset catalog or the bundle as image `shelf-home`
     (the title screen uses `Image("shelf-home")`; in an asset catalog, name the image set `shelf-home`)
5. Signing & Capabilities > + Capability > iCloud > tick **Key-value storage** only. See `docs/ICLOUD-SYNC.md`.
6. Run on an iPhone simulator.

## What a good run looks like
- Title screen for about 2 seconds (or tap), then Window Cat with numbers and a palette.
- Fill every region. The wake-up plays and a "Page complete" card appears at the bottom; its button goes to the shelf.
- On the shelf, Cozy Cottage's spine is 10% filled. Tap it: ten tiles, Window Cat checked,
  Teapot & Cups open, the rest locked.
- Relaunch: it goes straight to the shelf.
- Tap Window Cat's tile: choose Guided or Cozy. Cozy starts blank with round color swatches (the page colors plus 10 extras); color every region and the Signed & Shelved frame plays.

## What to send back (in #painted-shelf)
- Every compile error, copied exactly, with file and line.
- Screenshots of the title, shelf, book and page screens.
- Xcode version and the iOS version you built for.
If you fix a compile error yourself, say which file and what you changed so Claude keeps the same fix.

## Rules
- Don't edit `docs/REGION-FORMAT.md`, `CONCEPT.md` or files in `pages/`. Report problems instead.
- No licences, art or sound have been added beyond the shelf-home art and icon. Don't add any.
- Nothing is submitted or priced without Kelvin's word.

## Files (`source/Sources/`)
- `PageModel.swift`: the page file's shape, and the loader.
- `SVGPathParser.swift`: reads region outlines.
- `PageViewModel.swift`: taps, fills, Glide, zoom, saving.
- `PageView.swift`: the page screen.
- `ProgressStore.swift`: saved progress, finished pages, Glide setting.
- `Catalog.swift`: the eight books and their page slots, unlock order.
- `ShelfViews.swift`: title screen, spines, shelf home, book screen.
- `SettingsView.swift`: the settings screen.
- `Notifier.swift`: the opt-in reminder.
- `Daily.swift`: daily picture and streak (tested model `tools/daily_model.js`).
- `AudioManager.swift`: music layers and tool sounds (files in `audio/`).
- `Store.swift`: StoreKit 2.
- `GameCenterReporter.swift`: Game Center (IDs in `docs/GAME-CENTER.md`).
- `SyncMerge.swift`, `CloudSync.swift`: iCloud sync (tested model in `tools/sync_model.js`).
- Settings also links to the Privacy and Support pages (`site/`, address in `AppLinks`, not live until the site is published).
- `PaintedShelfApp.swift`: the app entry and screen flow.
