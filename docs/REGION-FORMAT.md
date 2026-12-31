# Page format (v0 draft, to be proven on two pages)

One JSON file per page in `pages/`. Everything the game needs comes from it:
tapping, numbers, highlight, Glide, fill animations, wake-up, mystery veil, seasons.
The page is drawn as SVG, so it stays small and sharp at any zoom.

## Top level
| Field | Meaning |
|---|---|
| `format` | Always `0` until the test is done. |
| `id`, `title`, `world`, `tier` | `tier` is `quick`, `medium`, `detailed` or `finale`. |
| `zoom` | Glide zoom at which every number fits and every tap is 44 pt: quick 1, medium 2, detailed 3, finale 4 (Kelly's region ladder, Dec 30). Numbers show once the view is at least this zoomed in. |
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
- `d`: SVG path data. It must be closed. Holes are extra subpaths: regions are filled and tapped
  even-odd, so a ring-shaped region does not cover what sits inside it. Later regions draw on top of earlier ones.
- `label`: `[x, y]` where the number is drawn. Must be inside the shape.
- `layer`: optional, names the wake-up layer this region moves with.

### Auto-fill details (Kelly, Dec 29)
Tiny areas get no number. They are written as `{ "id", "d", "hex", "auto": "<parent region id>" }`:
no `n` and no `label`. A detail fills with its own `hex` when its parent fills, and a tap on a
detail counts as a tap on the parent. Details are listed after all numbered regions so they draw on top.
- `veil`: optional, only for mystery pages. Line-art-only until filled.

## Wake-up layers
`wake.layers` lists named groups of regions: `{ "name", "animation", "regions": [ids], "pivot": [x, y] }`.
The animation itself lives in the game, not the page file. Built so far (web and Swift):
`twinkle` (scale and rotate with a glow), `glow` (soft halo pulse), `drift` (rise and fade, for steam),
`breathe` (slight stretch around `pivot`). A page with no layers gets sparkles on its regions. Every page also
gets one soft light sweep. Reduce Motion (system setting, or the game's own) shows a still page instead.
Region ids change on every re-trace, so layers are written by `tools/wake.py` from a point list in
`tools/wake/<page>.json` (`trace_all.sh` runs it after tracing). Only Window Cat has layers so far.
Not built: `blink` and a tail `swish` for Window Cat need the eyelids and tail as their own shapes.

## Rules for a valid page
1. Every numbered region is closed and has a label point inside it. A number only exists where
   it fits: shorter box side at least 44 pt and an inscribed circle of at least 30 pt, on a 390 pt wide
   screen at the page's `zoom`. A detail never covers a number: each label point is chosen inside the
   part of its region that is actually visible (details draw on top).
2. Every `n` exists in the palette.
3. Regions are drawn in list order and a tap goes to the topmost one, so a window
   can sit on a wall without cutting a hole in it. Nothing may be left unfilled between regions.
4. Region ladder (Kelly, Dec 30): quick about 15 numbered regions at normal zoom, medium about 40 at 2x,
   detailed about 75 at 3x, finale about 100 at 4x. Taps stay 44 pt at that zoom.
5. No numbered region below 44 pt at the page's `zoom` (Kelly: 26 of 45 was not acceptable). Anything
   smaller is merged into a same-color neighbor or becomes an auto-fill detail.

## What the viewer reports (for the format test)
Per page: numbered region count, auto-fill detail count, color count, how many numbered regions
fall below 44 pt at the current zoom, and the smallest. Per session: how many correct and wrong taps.

## How a page is made
`tools/trace.py` turns a Gemini picture into a page file: dark outlines become `lines`, the rest is
sorted into palette colors, small areas are merged into their neighbors down to the region target, and
each region is written as an outer polygon, largest first. Hand cleanup comes after.
Useful flags: `--tier` (sets the zoom), `--zoom`, `--keep X,Y` (this region keeps its own number, e.g.
the Window Cat moon).

## Not decided yet
- Where the seasonal palettes and story palettes are stored.
- Nothing on platform: native Swift first, then web, then Android (Kelly, Dec 29).

## Update (Dec 31): ink lines are barriers; paintable details

- **Regions are the areas the ink lines enclose.** The tracer no longer lets same-colored shapes merge across a line
  (a cat and the cushion under it are two regions). Ink pixels join the nearest region so nothing is uncovered.
- **`paint: true`** (optional, details only): the detail is big enough to hit and color on its own in Cozy
  (inscribed circle at least 11 units and area at least 250 square units at an 864 px wide page, scaled for other
  widths). Stars, window bars and cushions qualify; slivers and specks do not.
  - Cozy: a tap on a `paint` detail colors only that detail. A tap on any other detail colors its parent. A detail
    without its own color follows its parent's color.
  - Guided: unchanged. Details still fill with their own color when their parent is filled correctly.

## Automatic check after every trace (Dec 31)

`tools/trace.py` now plays the page it just traced (every numbered region in its right color, every detail in its
own, outline on top) and compares it with the art. It writes `checks/<id>.jpg` (original | played | difference) and
prints the mean difference per channel, the share of clearly different pixels, and the three most different areas.
It says `CHECK THE PICTURE` when the mean is over 10/255 or over 8% of pixels differ. `tools/compare.py` does the
same on its own: `compare.py pages/x.json art/x.jpg checks/x.jpg`. Skip it with `--no-check`.
The score mostly measures outline position and lost small detail (stripes, folds, grain). It does not judge taste,
so always look at the picture.

## Wake layers for every page (Dec 31)
All 14 pages now have wake layers from `tools/wake/<page>.json`, applied by `tools/wake.py` at the end of `tools/trace_all.sh`
(ids change on every re-trace, so layers are written by points and polygons, not ids). Layers use `points` (the topmost
region under each point) or `within` (a polygon, or a list of polygons: every region whose bounding box sits inside it, so a
whole animal with its spots moves as one). `tools/wake_check.py <page-id> out.png` paints each layer over the art for a visual
check. Animals breathe, sun/moon/lanterns/windows/fire glow, stars and spray twinkle, smoke/clouds/canopies/curtains drift.
Known limits: steam and curtains that merge with the wall can't be picked (skipped); blink and tail swish need separate shapes.
