#!/usr/bin/env python3
"""Add wake-up layers to a traced page, found by points so they survive a re-trace.

Usage: wake.py pages/window-cat.json tools/wake/window-cat.json

Spec: {"layers": [{"name", "animation", "points": [[x, y], ...], "within": [[x, y], ...],
                   "withDetails": false, "exclude": [[x, y], ...], "pivot": [x, y]}]}
`within` is a polygon: every region whose centre is inside it joins the layer (for a whole animal, spots and all).
A region is taken only if its whole bounding box lies inside the polygon's bounding box (plus a small margin), so
backgrounds, walls and rugs that merely pass under it are never taken.
Each point picks the topmost region under it. `withDetails` also takes every detail whose parent was picked
(minus any region under an `exclude` point). Region ids change on every re-trace, so run this after trace.py
(tools/trace_all.sh does). Animations live in the game: twinkle, glow, drift, breathe (docs/REGION-FORMAT.md).
Needs: numpy opencv-python-headless.
"""
import json, os, sys
import numpy as np, cv2
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from compare import rings


def main(page_path, spec_path):
    page = json.load(open(page_path)); spec = json.load(open(spec_path))
    R = [(r, [g.reshape(-1, 1, 2).astype(np.float32) for g in rings(r["d"])]) for r in page["regions"]]

    def top(pt):
        for r, rg in reversed(R):
            if sum(cv2.pointPolygonTest(g, (float(pt[0]), float(pt[1])), False) >= 0 for g in rg) % 2 == 1:
                return r

    layers = []
    for L in spec["layers"]:
        picked = [top(p) for p in L.get("points", [])]
        if not L.get("points") and not L.get("within"):
            sys.exit(f"{L['name']}: needs points or within")
        if any(p is None for p in picked):
            sys.exit(f"{L['name']}: a point hits no region")
        ids = [p["id"] for p in picked]
        if L.get("within"):
            wl = L["within"]; wl = wl if isinstance(wl[0][0], list) else [wl]        # one polygon, or a list of polygons
            polys = [np.array(w, np.float32).reshape(-1, 1, 2) for w in wl]
            for r, rg in R:
                xs = [pt[0][0] for g in rg for pt in g]; ys = [pt[0][1] for g in rg for pt in g]
                c = (r["label"][0], r["label"][1]) if r.get("label") else ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)
                for poly in polys:
                    px0, py0 = poly[:, 0].min(axis=0); px1, py1 = poly[:, 0].max(axis=0)
                    inside = not (min(xs) < px0 - 30 or max(xs) > px1 + 30 or min(ys) < py0 - 30 or max(ys) > py1 + 30)
                    if inside and cv2.pointPolygonTest(poly, (float(c[0]), float(c[1])), False) >= 0: ids.append(r["id"]); break
        if L.get("withDetails"):
            skip = {top(p)["id"] for p in L.get("exclude", []) if top(p)}
            ids += [r["id"] for r in page["regions"] if r.get("auto") in set(ids) and r["id"] not in skip]
        out = {"name": L["name"], "animation": L["animation"], "regions": list(dict.fromkeys(ids))}
        if "pivot" in L: out["pivot"] = L["pivot"]
        layers.append(out)
    page["wake"] = {"layers": layers}
    json.dump(page, open(page_path, "w"), separators=(",", ":"))
    print(f"{page['id']}: wake layers " + ", ".join(f"{l['name']}({l['animation']}, {len(l['regions'])})" for l in layers))


if __name__ == "__main__":
    if len(sys.argv) != 3: sys.exit(__doc__)
    main(*sys.argv[1:])
