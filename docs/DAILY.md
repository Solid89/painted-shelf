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
- **Old days can't be made up.** Only today's picture can be played.
- **A page left half-colored on a past day** simply stays on that day; it is never offered again.

## iCloud
Only the list of finished days syncs (`ps.daily`, union: days only ever get added, so two devices can complete a streak
neither had alone). In-progress daily pages stay on the device: one key per day would run into the 1024-key limit.
Finish on one device, then open the daily on the other: it starts from its own progress, or shows done if the day merged first.

## Game Center
Daily Starter (7-day streak, best streak), Thirty Days Running (30), A Hundred Dailies (100 days finished).
IDs and values are in `docs/GAME-CENTER.md`; the reporter takes them from `ProgressStore.dailyDone`.

## Where it lives
- `tools/daily_model.js` + `tools/daily_model.test.js` (12 checks: same page everywhere, rotation, streak alive until
  midnight, missed day, month/year ends, future dates, merge, achievements). Run `node tools/daily_model.test.js`.
- `source/Sources/Daily.swift` (port), `ShelfView.dailyButton`, `PageViewModel(dailyKey:)`.
- `viewer/slice.html`: the daily button on the shelf. Test hook `?today=YYYY-MM-DD` fakes the date.

## Not built / open
- No streak reminder notification. The reminder stays "at most one, after a day away".
- No streak freeze or repair (CONCEPT has no currency). Kelly decides whether a missed day should be forgiven.
- No calendar of past days. Wanted?
