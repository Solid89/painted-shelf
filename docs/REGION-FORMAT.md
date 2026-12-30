# Page format (v0 draft, to be proven on two pages)

One JSON file per page in `pages/`. Everything the game needs comes from it:
tapping, numbers, highlight, Glide, fill animations, wake-up, mystery veil, seasons.
The page is drawn as SVG, so it stays small and sharp at any zoom.

## Top level
| Field | Meaning |
|---|---|
| `format` | Always `0` until the test is done. |
| `id`, `title`, `world`, `tier` | `tier` is `quick`, `medium` or `detailed` (finale counts as detailed). |
| `kind` | `normal`, `mystery` or `twist`. |
| `size` | `[width, height]` of the drawing space, e.g. `[1000, 1000]`. |
| `palette` | The page's colors. Each is `{ "n": 1, "hex": "#d9a066", "name": "Honey", "symbol": "circle" }`. `symbol` is the colorblind-safe mark. |
| `regions` | The tappable areas, below. |
| `lines` | Optional SVG path data for the outline layer, drawn on top of the fills. The outlines are filled shapes, drawn even-odd (so holes work), not strokes. |
| `wake` | Wake-up layers, below. |
| `seasons` | Optional. Missing means Seasons is greyed out. `reason` explains why. |
| `story` | Optional. Palette shift per scene, set later. |

## Regions
Each region is one closed, tappable shape:
- `id`: unique within the page.
- `n`: the palette number that fills it correctly.
- `d`: SVG path data. It must be closed. Later regions draw on top of earlier ones.
- `label`: `[x, y]` where the number is drawn. Must be inside the shape.
- `layer`: optional, names the wake-up layer this region moves with.

### Auto-fill details (Kelly, Dec 29)
Tiny areas get no number. They are written as `{ "id", "d", "hex", "auto": "<parent region id>" }`:
no `n` and no `label`. A detail fills with its own `hex` when its parent fills, and a tap on a
detail counts as a tap on the parent. Details are listed after all numbered regions so they draw on top.
- `veil`: optional, only for mystery pages. Line-art-only until filled.

## Wake-up layers
`wake.layers` lists named groups of regions, each with an `animation`
(`sway`, `twinkle`, `drift`, `blink`, and so on), so each moving part is its own
group of regions. The animation itself lives in the game, not the page file.

## Rules for a valid page
1. Every numbered region is closed and has a label point inside it. A number only exists where
   it fits: shorter box side at least 44 pt and an inscribed circle of at least 30 pt on a 390 pt wide page.
2. Every `n` exists in the palette.
3. Regions are drawn in list order and a tap goes to the topmost one, so a window
   can sit on a wall without cutting a hole in it. Nothing may be left unfilled between regions.
4. Quick: up to about 50 numbered regions (Kelly, Dec 29), 5-7 colors. Medium: 50-90, 8-12. Detailed/finale: 100-160, 12-16.
5. No numbered region below 44 pt at default zoom (Kelly: 26 of 45 was not acceptable). Anything
   smaller is merged into a same-color neighbor or becomes an auto-fill detail.

## What the viewer reports (for the format test)
Per page: numbered region count, auto-fill detail count, color count, how many numbered regions
fall below 44 pt at the current zoom, and the smallest. Per session: how many correct and wrong taps.

## How a page is made
`tools/trace.py` turns a Gemini picture into a page file: dark outlines become `lines`, the rest is
sorted into palette colors, small areas are merged into their neighbors down to the region target, and
each region is written as an outer polygon, largest first. Hand cleanup comes after.

## Not decided yet
- Where the seasonal palettes and story palettes are stored.
- Nothing on platform: native Swift first, then web, then Android (Kelly, Dec 29).
