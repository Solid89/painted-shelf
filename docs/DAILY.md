# Daily picture and streak (v0)

Kelly, Dec 31: "Next: daily picture and streak." CONCEPT: the daily picture is free forever. Kelly's ruling (Dec 30):
a Guided daily does NOT count toward the leaderboard, and (CONCEPT) never counts toward a book.
Status: logic tested here and the web check version tested in a browser; the Swift is uncompiled and untested.

## Rules
- **One picture a day, chosen by the date.** `pick(ids, day)` = the playable pages in catalog order, `dayNumber mod count`.
  No server, so every device shows the same page on the same day. It rotates through every playable page, so it repeats
  after as many days as there are pages (14 today). New pages join the rotation automatically.
- **Days are the player's local calendar days** (`YYYY-MM-DD`). Travelling or changing time zone changes "today" with the clock.
- **It plays like Guided** (numbers, Glide, wake-up, tutorial hints) but saves under that day
  (`ps.progress.daily.<day>`), so it never touches the page's Guided progress.
- **Finishing it adds the day to `ps.dailyDone`** and nothing else: no unlock, no spine, no leaderboard score, no
  "first wake-up" achievement. The done card says "Daily done · N-day streak".
- **Streak** = consecutive finished days ending today, or ending yesterday if today isn't done yet (it lives until
  midnight). Missing a whole day ends it. The best streak is kept for achievements. Dates after today are ignored, so
  setting the clock forward can't build a streak.
- **Old days** can be played from the archive calendar (below).
- **A page left half-colored on a past day** simply stays on that day; it is never offered again.

## iCloud
Only the list of finished days syncs (`ps.daily`, union: days only ever get added, so two devices can complete a streak
neither had alone). In-progress daily pages stay on the device: one key per day would run into the 1024-key limit.
Finish on one device, then open the daily on the other: it starts from its own progress, or shows done if the day merged first.

## Game Center
Daily Starter (7-day streak, best streak), Thirty Days Running (30), A Hundred Dailies (100 days finished).
IDs and values are in `docs/GAME-CENTER.md`; the reporter takes them from `ProgressStore.dailyDone`.

## Where it lives
- `tools/daily_model.js` + `tools/daily_model.test.js` (20 checks: same page everywhere, rotation, streak alive until
  midnight, missed day, month/year ends, future dates, merge, achievements). Run `node tools/daily_model.test.js`.
- `source/Sources/Daily.swift` (port), `ShelfView.dailyButton`, `PageViewModel(dailyKey:)`.
- `viewer/slice.html`: the daily button on the shelf. Test hook `?today=YYYY-MM-DD` fakes the date.

## Kelly's rulings, Dec 31 (built)
- **Streak freeze:** one forgiven day, earnable, no currency. **My reading of "earnable" (please confirm):** finishing a 7-day
  streak earns one freeze; at most one is held; it quietly covers one missed day and the streak keeps its length; a second
  missed day in a row ends the streak. It is worked out from the day lists, so devices agree without extra state. The shelf
  shows "1 freeze saved" while one is held.
- **Archive calendar:** every day from the first day the game was opened up to today, any time, free. A month grid (Settings-style
  rows 44 pt). A done day shows a tick. **My reading (please confirm):** a catch-up fills the calendar and counts toward A Hundred
  Dailies but never changes the streak, so catching up can't repair a streak for free and the freeze stays meaningful.
  iCloud syncs the catch-up list and the first day (earliest wins).
- **Reminder:** may mention the streak gently. Only when today's daily is done (so the streak is still alive when it arrives
  tomorrow at 6 pm): "Today's picture is ready whenever you are. Your N-day streak is happy to wait." Otherwise the normal line.
  Still one reminder, after a day away.

## Not built / open
- The concept also lists a weekly album, a payout for finishing and a day-7 streak bonus. Not built: they need cosmetics/ornaments that don't exist yet. (The freeze is the only day-7 reward for now.)
- Themes rotate the 8 worlds and Sundays are detailed (CONCEPT). Not built: today's pick just rotates through all pages; it needs more pages and tier tags.
