# iPhone and iPad layout, and turning the device (v0)

Kelly, Dec 31: "Next: iPhone/iPad rotation layout." Status: checked in the browser at four sizes; the Swift is written to
match and has only had the syntax-only check (uncompiled, never run on a device).

## Rules
- **The number rule travels with the screen.** "Numbered regions at least 44 pt" was set for a 390 pt wide phone in portrait.
  The page's Glide zoom is now scaled by how big the page is drawn on this stage: `pageZoom = base x (390 / page width) / fit`
  (never below 1). A bigger stage (iPad) needs less zoom; a short stage (phone landscape) needs more. Max zoom raised 6 to 8
  (the finale page needs 6.2 on a phone in landscape).
- **Turning the device keeps what you're looking at:** the same centre of the page at the same size on screen (not below
  fit-to-screen); with Glide on, it then makes sure the next region of the selected color is in view.
- **Landscape or wide (width over height and at least 560 pt):** the palette moves to an 84 pt column beside the page, so
  the page keeps its height. Portrait: palette along the bottom, as before. Guided and Cozy palettes both do this.
- **iPad:** shelf, book, settings and the calendar stay 640 pt wide in the middle; book tiles go to 3 across.
- Tap targets stay at least 44 pt everywhere.

## Checked in the browser (web check version, 0 errors)
Window Cat (quick), Cottage at Sunset (detailed), The Whole Cottage at Dusk (finale), each at phone portrait 390x844,
phone landscape 844x390, iPad portrait 820x1180 and iPad landscape 1180x820: palette beside the page in landscape only; the
smallest numbered region on screen is 45 to 91 px at every size (47 at worst on the detailed ones); 0 tap targets under 44;
no sideways scrolling. Live rotation mid-page (including with Glide off): scale kept, numbers stay, next region in view.
Shelf, settings, calendar and book at both iPad sizes: 640 wide, no overflow, no small targets.

## For Alfred / Kelvin (Xcode)
Target > General > Deployment Info: Device Family **iPhone and iPad**. Supported orientations: iPhone portrait + landscape left/right;
iPad all four. (Without these the layout code never gets a rotation.) Check on a real iPad in Split View too: it uses the
same width/height rule, so a narrow slide-over window falls back to the portrait layout.

## Not done / open
- Not seen on a device or the simulator. The SwiftUI `GeometryReader` switch between the two layouts recreates the page
  view on rotation (the progress and view are kept in the view model); watch for a flash on turn.
- The title screen's artwork is one picture and crops on wide screens; the real art may want a landscape version.
