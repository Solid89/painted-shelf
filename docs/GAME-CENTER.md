# Game Center: IDs and reporting rules (v0)

Approved by Kelly, Dec 30: all her games support Game Center. Achievements mirror the in-game ones (the in-game
design stays as it is). One leaderboard: pages finished in Guided, all-time.
Alfred/Kelvin register these in App Store Connect later. Claude builds the reporting code. Nothing here is
registered or tested yet, and the Swift is uncompiled.

IDs are free-form strings; the exact `ps.` prefix can change if Kelvin wants a different scheme, as long as
the table in this file and `GameCenterIDs` in the Swift stay in sync.

## Leaderboard (1)

| ID | Name | Type | Score | Sort |
|---|---|---|---|---|
| `ps.lb.guided_pages` | Pages Finished | Classic (all-time) | Number of different pages finished in Guided | High to low |

## Achievements (19, total 1000 points, the Game Center maximum)

All 19 are visible (none are secret) and match CONCEPT.md "Achievements (19)".

| # | ID | Name | Goal | Pts | Progress reported |
|---|---|---|---|---|---|
| 1 | `ps.ach.first_wake` | First Wake-Up | First page woken up (Guided finish) | 25 | one-shot |
| 2 | `ps.ach.book_finished` | Book Finished | 1 book finished | 50 | one-shot |
| 3 | `ps.ach.three_books` | Three Books | 3 books finished | 75 | n of 3 |
| 4 | `ps.ach.whole_shelf` | The Whole Shelf | all 8 worlds finished | 75 | n of 8 |
| 5 | `ps.ach.mystery_solver` | Mystery Solver | all 8 mystery pages | 50 | n of 8 |
| 6 | `ps.ach.twist_master` | Twist Master | all 8 twist pages | 50 | n of 8 |
| 7 | `ps.ach.finale_night` | Finale Night | all 8 finale pages | 75 | n of 8 |
| 8 | `ps.ach.four_ways` | Four Ways | one page finished in all four modes | 40 | n of 4 modes (best page) |
| 9 | `ps.ach.guided_hand` | Guided Hand | 10 pages in Guided | 50 | n of 10 |
| 10 | `ps.ach.free_spirit` | Free Spirit | 10 pages in Cozy | 50 | n of 10 |
| 11 | `ps.ach.season_keeper` | Season Keeper | 10 pages in Seasons | 50 | n of 10 |
| 12 | `ps.ach.storyteller` | Storyteller | 10 pages in Story | 50 | n of 10 |
| 13 | `ps.ach.postcard_sent` | Postcard Sent | shared a postcard | 20 | one-shot |
| 14 | `ps.ach.album_maker` | Album Maker | 10 favorites | 40 | n of 10 |
| 15 | `ps.ach.daily_starter` | Daily Starter | 7-day daily streak | 50 | n of 7 |
| 16 | `ps.ach.thirty_days` | Thirty Days Running | 30-day streak | 50 | n of 30 |
| 17 | `ps.ach.hundred_dailies` | A Hundred Dailies | 100 dailies finished | 75 | n of 100 |
| 18 | `ps.ach.year_of_seasons` | A Year of Seasons | 4 seasonal events | 50 | n of 4 |
| 19 | `ps.ach.every_page` | Every Page, Every Way | 80 pages in Guided + Cozy, Seasons where suitable, Story per book | 75 | n of 80 pages |

Points: 25+50+75+75+50+50+75+40+50+50+50+50+20+40+50+50+75+50+75 = 1000.

## Reporting rules

1. **The in-game achievement is the truth.** Game Center only mirrors it. The in-game payout (cosmetic or shelf
   ornament) happens whether or not the player is signed in to Game Center.
2. **Never nag.** Authenticate once at launch with `GKLocalPlayer.local.authenticateHandler`. If the player isn't
   signed in or declines, the game works as normal and asks nothing more. No Game Center screens block play.
3. **Report on change only.** Report an achievement when its progress moves, as `percentComplete` = progress / goal
   x 100 (capped at 100). Never report a lower number than one already reported. Set `showsCompletionBanner = true`
   on the first 100 only.
4. **Leaderboard score** = the count of *different* page IDs the player has finished in Guided, forever.
   - Resetting and re-finishing a page doesn't add to it.
   - Cozy, Seasons and Story don't count.
   - Submit after every Guided finish, and again on sign-in.
   - Daily pictures: **open question for Kelly.** My default is that a Guided daily does not count (it never
     counts toward a book), so the score tops out at the banked pages.
5. **Offline and failures.** If a report fails (offline, not signed in yet), keep the latest values locally and send
   them at the next launch or sign-in. Sending the same value twice is harmless.
6. **iCloud sync.** Progress merges from iCloud first (union of what's finished), then the achievement and
   leaderboard values are worked out from the merged progress and reported. A second device may report an
   achievement the first already reported; that's fine.
7. **Backfill.** On first sign-in, report everything already earned, so a player who signed in late isn't behind.
8. **No data leaves except these IDs and numbers.** No names, no page content, no photos.

## Where it lands in the code

- `GameCenterIDs`: one enum holding the IDs. **Built now: the leaderboard and 9 achievements** (First Wake-Up, Book Finished, Three Books, The Whole Shelf, Guided Hand, Free Spirit, Daily Starter, Thirty Days Running, A Hundred Dailies; the three daily ones use the best streak and the total days finished, see `docs/DAILY.md`). The other 10 need features that don't exist yet and are added with them. Nothing is reported for them until then.
- `GameCenterReporter` (`source/Sources/GameCenterReporter.swift`): works out the values from the merged progress and reports increases. Tested model: `tools/gc_model.js` (`node tools/gc_model.test.js`, 11 checks).
- Sign-in: the iOS sign-in screen is never shown automatically (rule 2). Settings has an opt-in **Sign in to Game Center** button (Kelly, Dec 31) that shows it; it disappears once signed in.
- Xcode: add the **Game Center** capability (Alfred/Kelvin), then register the IDs in App Store Connect.
- The Game Center capability and the achievement/leaderboard setup in App Store Connect are Alfred/Kelvin's.
