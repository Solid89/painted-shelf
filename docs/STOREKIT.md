# StoreKit 2 and Restore Purchases (v0)

Status: written, uncompiled, never run against the App Store. Nothing is priced, registered or submitted without
Kelvin's word.

## Shape (Kelly's standing rules, CONCEPT.md "Money")
No ads, no subscription, no pay-to-win. All 8 worlds, the daily picture and holiday events are free forever. Only optional
extras are sold. Ownership comes from Apple (`Transaction.currentEntitlements`), so there is no account and no server, and
a new device gets its purchases back through Restore Purchases.

## What exists in the code (`source/Sources/Store.swift`)
- `ProductIDs`: four PROPOSED ids: `ps.iap.bundle_starter` ($2.99 plan), `ps.iap.bundle_supporter` ($5.99),
  `ps.iap.photo_to_page` ($2.99), `ps.iap.unlock_all_packs` ($5.99). Side packs ($1.99 each) and the $1.49-$1.99
  cosmetics are added when they exist. All are non-consumable (one-time).
- `Store`: loads products, buys, finishes verified transactions, listens for purchases that finish elsewhere
  (Ask to Buy, another device), refreshes what is owned, and restores.
- Settings: **Restore Purchases** row (required by App Review). It says "Purchases restored" or "No purchases found".
- Prices shown to the player must come from Apple's `Product.displayPrice`, not from our numbers.

## Not built (on purpose)
- **No shop screen and no effects for owned items.** Nothing sold exists yet (no cosmetics, no side packs, no photo feature),
  and selling something that isn't there would be wrong. The shop screen and each unlock arrive with their item.
  `Store.shared.isOwned(ProductIDs.x)` is the one check to use.
- A `.storekit` test configuration for the Xcode simulator is not included; Kelvin creates it from the registered products.

## For Alfred / Kelvin later
1. Decide the real product IDs and prices. Register them in App Store Connect (non-consumable). The IDs in `ProductIDs` change to match.
2. In Xcode add the In-App Purchase capability, and a StoreKit configuration file for testing.
3. Test: buy in the sandbox, delete and reinstall, tap Restore Purchases, confirm the item returns.
4. The privacy page already says purchases are handled by Apple. Re-check it against what is actually sold.

## Risks
- A purchase that finishes while the app is closed is picked up from `Transaction.updates` at next launch.
- Family Sharing, refunds (`revocationDate` is honored) and Ask to Buy are handled only as far as the code above;
  none of it has been exercised.
