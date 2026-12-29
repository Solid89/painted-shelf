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
| `lines` | Optional SVG path data for the outline drawn on top of the fills. |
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
- `veil`: optional, only for mystery pages. Line-art-only until filled.

## Wake-up layers
`wake.layers` lists named groups of regions, each with an `animation`
(`sway`, `twinkle`, `drift`, `blink`, and so on), so each moving part is its own
group of regions. The animation itself lives in the game, not the page file.

## Rules for a valid page
1. Every region is closed and has a label point inside it.
2. Every `n` exists in the palette.
3. Regions are drawn in list order and a tap goes to the topmost one, so a window
   can sit on a wall without cutting a hole in it. Nothing may be left unfilled between regions.
4. Quick: 25-40 regions, 5-7 colors. Medium: 50-90, 8-12. Detailed/finale: 100-160, 12-16.
5. Smallest tap is about 44 pt at default zoom. Smaller regions are allowed
   but counted, because the magnifier and Glide have to carry them.

## What the viewer reports (for the format test)
Per page: region count, color count, how many regions fall below 44 pt at the
current zoom, and the smallest region. Per session: how many correct and wrong taps.

## Not decided yet
- How Gemini art becomes region data (trace, then clean up by hand, or by script).
- Where the seasonal palettes and story palettes are stored.
- Whether the game is a web app wrapped for iOS or native Swift (waiting on Kelly).
