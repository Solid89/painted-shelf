# iCloud sync (v0)

Kelly's ruling, Dec 30: progress, purchase state and settings follow the player across iPhone and iPad, without losing
or overwriting progress. Status: written and logic-tested here; the Swift is uncompiled and nothing has run against real
iCloud. Claude cannot test iCloud from this container.

## What is synced, and how

Uses the iCloud key-value store (`NSUbiquitousKeyValueStore`): small, no server, no account of ours.

| Data | Rule | Why |
|---|---|---|
| Page progress (Guided: filled regions; Cozy: color per region), one per page per mode | **Union.** Every region filled on either device stays filled. A Cozy region colored differently on both: the newer edit wins. | Nothing is ever lost. |
| Starting a page again (reset) | Each reset raises the page's **epoch** by 1. The higher epoch wins whole. | An old device can't undo a deliberate restart. |
| Finished pages | **Union.** Once finished, finished everywhere. | Matches the rule that finished pages stay finished. |
| Signed & Shelved dates | The **earliest** date wins. | The first signing is the real one. |
| Settings: Glide, Reduce motion, Music, Sound | The **most recent change** wins, per setting. | The last thing the player chose. |
| Not synced: Reminders, tutorial hints | Per device. | iOS notification permission belongs to the device; a new iPad should show the hints. |
| Not synced: purchases | Apple's StoreKit restores them (next step). | Apple is the record of what was bought. |

Every write follows one rule: **merge the two sides, then write the merged result to both.** The same merge runs after
each save, when the app opens, when it returns to the foreground, and when iCloud says something changed.

## Where the rules live

- `tools/sync_model.js`: the rules as a small model, with `tools/sync_model.test.js` (run `node tools/sync_model.test.js`).
  11 checks pass, including a 500-round random check that no filled region is ever lost, and that merging in either
  order gives the same answer.
- `source/Sources/SyncMerge.swift`: a line-for-line port. Keep the two in step.
- `source/Sources/CloudSync.swift`: reads and writes the key-value store, listens for changes from other devices.
- Settings: "Sync with iCloud" (on by default). If the player isn't signed in to iCloud, the row says so and nothing syncs.

## For Alfred / Kelvin (Xcode)

1. Target > Signing & Capabilities > + Capability > **iCloud**, tick **Key-value storage**. Nothing else (no CloudKit,
   no iCloud Documents).
2. Without the capability, or without an iCloud sign-in, sync silently does nothing and the game works as before.

## Limits and risks

- The store holds 1 MB in total and 1024 keys. One key per page per mode (up to about 160 for 80 pages) plus 4 small keys.
  A Cozy page stores a color for each numbered region and each colorable detail; a detailed page is a few KB. Well inside the limit.
  If a future page needs more, split it across keys.
- iCloud may deliver changes late. The game never waits for it.
- A page open on one device while the other changes it: the open page keeps what it shows and merges on its next save.
  It does not live-update.
- Cozy conflicts (same region, two colors) go to the newer edit; the older color is lost. That is the only place a choice can be overwritten.

## Test on real devices (needs two devices or a device and a simulator signed in to the same iCloud)

1. Color different regions of one page on each device. Both show all regions after a minute.
2. Finish a page on one. The other shows it finished and the next page unlocked.
3. Start a page again on one. The other shows it empty, and stays empty.
4. Change Glide on one. The other follows.
5. Turn iCloud off in Settings, play, turn it on. Nothing is lost.
6. Sign out of iCloud. The game works and the row explains.
