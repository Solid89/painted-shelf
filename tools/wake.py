#!/usr/bin/env python3
"""Add wake-up layers to a traced page, found by points so they survive a re-trace.

Usage: wake.py pages/window-cat.json tools/wake/window-cat.json

Spec: {"layers": [{"name", "animation", "points": [[x, y], ...],
                   "withDetails": false, "exclude": [[x, y], ...], "pivot": [x, y]}]}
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
        picked = [top(p) for p in L["points"]]
        if any(p is None for p in picked):
            sys.exit(f"{L['name']}: a point hits no region")
        ids = [p["id"] for p in picked]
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
