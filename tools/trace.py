#!/usr/bin/env python3
"""Turn a Gemini page picture into region data (docs/REGION-FORMAT.md, v0).

Usage: trace.py art/window-cat.jpg pages/window-cat.json --id window-cat \
         --title "Window Cat" --world cozy-cottage --tier quick --colors 7

Method
1. Dark outline pixels become the `lines` layer.
2. Every other pixel goes to one of K palette colors (k-means). Same-color pixels that
   touch form one region.
3. Numbers rule (Kelly, Dec 29): a region only gets a number if its number fits on a
   phone screen. Reference screen: page 390 pt wide. A numbered region needs its shorter
   box side >= --min-side-pt (44) and an inscribed circle >= --min-circle-pt (30).
4. A region that is too small is either merged into the neighbour it shares the longest
   border with (same color), or kept as an "auto-fill detail": no number, own color, and it
   fills in when that neighbour (its parent) fills.
5. Each region is written as polygons with their holes (drawn even-odd). Numbered regions first, largest first, then
   details on top (a tap goes to the topmost; a tap on a detail counts as a tap on its parent).
Needs: numpy pillow scipy opencv-python-headless.
"""
import argparse, json, time
import numpy as np, cv2
from PIL import Image
from scipy import ndimage as ndi
from scipy.cluster.vq import kmeans2

SYMBOLS = ["circle", "triangle", "square", "diamond", "star", "cross", "heart", "moon",
           "drop", "leaf", "bolt", "hexagon", "ring", "wave", "flag", "plus"]
NAMES = {"Night blue": (50, 70, 110), "Wood brown": (118, 73, 44), "Curtain red": (200, 75, 85),
         "Orange": (232, 130, 55), "Cream": (250, 235, 190), "Leaf green": (110, 160, 100),
         "Gold": (240, 190, 90), "Peach": (240, 185, 140), "Rose": (225, 120, 130),
         "Deep brown": (90, 55, 35), "Sky blue": (140, 200, 232), "Lilac": (160, 130, 190),
         "Stone grey": (150, 150, 145), "Pink": (240, 150, 170), "Sunset red": (230, 95, 85),
         "Yellow": (250, 225, 110), "Green": (120, 170, 90), "Tan": (210, 170, 110),
         "Light wood": (169, 115, 74)}


def poly_path(cnt, eps):
    cnt = cv2.approxPolyDP(cnt, eps, True).reshape(-1, 2)
    if len(cnt) < 3:
        return None
    return "M" + str(cnt[0][0]) + " " + str(cnt[0][1]) + "".join(
        f"L{x} {y}" for x, y in cnt[1:]) + "Z"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src"); ap.add_argument("out")
    ap.add_argument("--id", required=True); ap.add_argument("--title", required=True)
    ap.add_argument("--world", default="cozy-cottage"); ap.add_argument("--tier", default="quick")
    ap.add_argument("--kind", default="normal")
    ap.add_argument("--colors", type=int, default=7)
    ap.add_argument("--min-side-pt", type=float, default=44)
    ap.add_argument("--min-circle-pt", type=float, default=30)
    ap.add_argument("--zoom", type=float, default=None,
                    help="Glide zoom at which numbers must fit; default by tier: quick 1, medium 2, detailed 3, finale 4")
    ap.add_argument("--keep", action="append", default=[], metavar="X,Y",
                    help="drawing-space point inside a region that must keep its own number (e.g. the moon)")
    ap.add_argument("--ref-width-pt", type=float, default=None, help="override: page width in pt (390 x zoom)")
    ap.add_argument("--ink", type=int, default=55)
    ap.add_argument("--no-check", action="store_true", help="skip the played-vs-original comparison")
    a = ap.parse_args()
    t0 = time.time()

    im = np.asarray(Image.open(a.src).convert("RGB"))
    H, W = im.shape[:2]
    zoom = a.zoom or {"quick": 1, "medium": 2, "detailed": 3, "finale": 4}.get(a.tier, 1)
    if a.ref_width_pt is None: a.ref_width_pt = 390 * zoom
    scale = a.ref_width_pt / W                      # points per drawing unit
    min_side = a.min_side_pt / scale
    min_circle = a.min_circle_pt / scale
    lum = im.astype(float).mean(2)
    ink_core = (lum < a.ink).astype(np.uint8)
    ink = cv2.dilate(ink_core, np.ones((3, 3), np.uint8), iterations=1).astype(bool)

    px = im[~ink].astype(float)
    rng = np.random.default_rng(1)
    sample = px[rng.choice(len(px), min(60000, len(px)), replace=False)]
    centers, _ = kmeans2(sample, a.colors, minit="++", seed=1)
    d = ((im[:, :, None, :].astype(float) - centers[None, None]) ** 2).sum(3)
    pal = d.argmin(2).astype(np.uint8)
    idx = ndi.distance_transform_edt(ink, return_distances=False, return_indices=True)
    pal = pal[idx[0], idx[1]]
    pal = cv2.medianBlur(pal, 5)

    # Regions are the areas the ink lines enclose: ink is a barrier, so two same-colored shapes
    # separated by a line (a cat and the cushion it sits on) stay two regions. Ink pixels then
    # join the nearest region so nothing is left uncovered under the outline layer.
    L = np.zeros((H, W), np.int32); n = 0; rpal = {}
    for c in range(a.colors):
        lab, k = ndi.label((pal == c) & ~ink)
        L[lab > 0] = lab[lab > 0] + n
        for i in range(1, k + 1): rpal[n + i] = c
        n += k
    L = L[idx[0], idx[1]]
    initial = len(np.unique(L))

    def crop(i, pad=0):
        sl = ndi.find_objects((L == i).astype(np.uint8))[0]
        y0, y1 = max(sl[0].start - pad, 0), min(sl[0].stop + pad, H)
        x0, x1 = max(sl[1].start - pad, 0), min(sl[1].stop + pad, W)
        return y0, y1, x0, x1

    stats = {}
    def get_stats(i):
        if i not in stats:
            y0, y1, x0, x1 = crop(i)
            m = (L[y0:y1, x0:x1] == i)
            dist = ndi.distance_transform_edt(np.pad(m, 1))
            stats[i] = (min(y1 - y0, x1 - x0), 2 * dist.max(), int(m.sum()))
        return stats[i]

    def too_small(i):
        side, circle, _ = get_stats(i)
        return side < min_side or circle < min_circle

    def borders(i):
        y0, y1, x0, x1 = crop(i, 2)
        sub = L[y0:y1, x0:x1]; m = sub == i
        ring = cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & ~m
        labs, cnt = np.unique(sub[ring], return_counts=True)
        return {int(l): int(c) for l, c in zip(labs, cnt) if l != i}

    parent = {}                                     # detail id -> parent id
    forced = set()                                  # too small, but only touch details: stays numbered
    for pt in a.keep:                               # --keep X,Y: this region always keeps its own number
        kx, ky = (int(float(v)) for v in pt.split(","))
        forced.add(int(L[ky, kx]))
    live = set(int(i) for i in np.unique(L))
    while True:
        cand = [i for i in live if i not in parent and i not in forced and too_small(i)]
        if not cand: break
        v = min(cand, key=lambda i: get_stats(i)[2])
        solid = {l: c for l, c in borders(v).items() if l not in parent}
        if not solid:
            # v only touches its own details (e.g. a flower centre ringed by its petals):
            # treat the whole cluster as one and hang it on the best solid region outside it
            cluster = {v}
            grew = True
            while grew:
                grew = False
                for k2, p2 in parent.items():
                    if p2 in cluster and k2 not in cluster: cluster.add(k2); grew = True
            m = np.isin(L, list(cluster))
            ys, xs = np.nonzero(m)
            y0, y1, x0, x1 = max(ys.min() - 2, 0), min(ys.max() + 3, H), max(xs.min() - 2, 0), min(xs.max() + 3, W)
            sub = L[y0:y1, x0:x1]; mm = m[y0:y1, x0:x1]
            ring = cv2.dilate(mm.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & ~mm
            labs, cnt = np.unique(sub[ring], return_counts=True)
            out = {int(l): int(c) for l, c in zip(labs, cnt) if int(l) not in cluster and int(l) not in parent}
            if not out:                                 # ringed by other regions' details: use their parents
                def top(i):
                    k = 0
                    while i in parent and parent[i] is not None and k < 50: i = parent[i]; k += 1
                    return i
                for l, c in zip(labs, cnt):
                    r_ = top(int(l))
                    if int(l) not in cluster and r_ not in cluster and r_ not in parent:
                        out[r_] = out.get(r_, 0) + int(c)
            if out:
                parent[v] = max(out, key=out.get)
            else:
                forced.add(v)                       # truly isolated: stays numbered
            continue
        best = max(solid, key=solid.get)
        if rpal[v] == rpal[best]:
            L[L == v] = best; live.discard(v); stats.pop(best, None); stats.pop(v, None)
            for k2, p2 in list(parent.items()):
                if p2 == v: parent[k2] = best
        else:
            parent[v] = best

    def root(i):
        seen = 0
        while parent.get(i) is not None and seen < 50:
            i = parent[i]; seen += 1
        return i
    numbered = [i for i in live if i not in parent]
    details = [i for i in live if i in parent]

    used = sorted({rpal[i] for i in numbered})
    num = {c: k + 1 for k, c in enumerate(used)}
    palette = []
    for c in used:
        m = np.zeros((H, W), bool)
        for i in numbered:
            if rpal[i] == c: m |= (L == i)
        rgb = im[m & ~ink].mean(0).round().astype(int)
        name = min(NAMES, key=lambda nm: sum((rgb[j] - NAMES[nm][j]) ** 2 for j in range(3)))
        palette.append({"n": num[c], "hex": "#%02x%02x%02x" % tuple(rgb), "name": name,
                        "symbol": SYMBOLS[num[c] - 1]})
    seen = {}
    for p in palette:
        seen[p["name"]] = seen.get(p["name"], 0) + 1
        if seen[p["name"]] > 1: p["name"] += f" {seen[p['name']]}"

    def outline(i):
        mask = (L == i).astype(np.uint8)
        grown = cv2.dilate(mask, np.ones((3, 3), np.uint8), iterations=1)
        cnts, hier = cv2.findContours(grown, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
        parts, area, polys = [], 0.0, []
        for j, cnt in enumerate(cnts):              # outer outlines and holes; paths are drawn even-odd
            if cv2.contourArea(cnt) < 30: continue
            p = poly_path(cnt, 1.2)
            if p:
                parts.append(p)
                if hier[0][j][3] == -1: area += cv2.contourArea(cnt)   # order by outer area
                polys.append(cv2.approxPolyDP(cnt, 1.2, True).reshape(-1, 2).astype(np.int32))
        return "".join(parts), area, mask, polys

    nums, dets, dropped = [], [], []
    for i in numbered:
        d_, area, mask, polys = outline(i)
        if not d_: continue
        dist = cv2.distanceTransform(np.pad(mask, 1), cv2.DIST_L2, 5)
        y, x = np.unravel_index(dist.argmax(), dist.shape)
        nums.append({"_i": i, "_a": area, "_p": polys, "n": num[rpal[i]], "d": d_,
                     "label": [int(x) - 1, int(y) - 1]})
    nums.sort(key=lambda r: -r["_a"])
    ident = {}
    for k, r in enumerate(nums, 1):
        r["id"] = f"r{k:02d}"; ident[r["_i"]] = r["id"]
    for i in details:
        d_, area, mask, polys = outline(i)
        pr = ident.get(root(i))
        if not d_ or pr is None:
            dropped.append((int(area), root(i), i in parent)); continue
        rgb = im[(L == i) & ~ink].mean(0).round().astype(int) if ((L == i) & ~ink).any() else (0, 0, 0)
        # Cozy can color a detail on its own when it is big enough to hit (a star, a window bar, a cushion);
        # slivers and specks are not paintable and a tap on them goes to the parent.
        k_ = W / 864.0
        paintable = 2 * cv2.distanceTransform(np.pad(mask, 1), cv2.DIST_L2, 5).max() >= 11 * k_ and int(mask.sum()) >= 250 * k_ * k_
        dets.append({"_a": area, "_p": polys, "d": d_, "hex": "#%02x%02x%02x" % tuple(rgb), "auto": pr, "paint": paintable})
    dets.sort(key=lambda r: -r["_a"])
    for k, r in enumerate(dets, 1): r["id"] = f"d{k:02d}"
    # A detail must never cover a number: draw everything in final order, then put each
    # number at the roomiest point of the part of its region that is actually visible.
    owner = np.zeros((H, W), np.int32)
    ordered = nums + dets
    for k, r in enumerate(ordered, 1): cv2.fillPoly(owner, r["_p"], k)
    covered_before, clearance = 0, []
    for k, r in enumerate(nums, 1):
        ox, oy = r["label"]
        if owner[oy, ox] != k: covered_before += 1
        vis = ((owner == k) & ~ink).astype(np.uint8)       # keep numbers off outline ink too
        if not vis.any(): vis = (owner == k).astype(np.uint8)
        if vis.any():
            dist = cv2.distanceTransform(np.pad(vis, 1), cv2.DIST_L2, 5)
            y, x = np.unravel_index(dist.argmax(), dist.shape)
            r["label"] = [int(x) - 1, int(y) - 1]; clearance.append(float(dist.max()) * scale)
    regions = []
    for r in nums:
        regions.append({"id": r["id"], "n": r["n"], "d": r["d"], "label": r["label"]})
    for r in dets:
        regions.append({"id": r["id"], "d": r["d"], "hex": r["hex"], "auto": r["auto"], **({"paint": True} if r["paint"] else {})})

    cnts, _ = cv2.findContours(ink_core, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
    lines = "".join(p for p in (poly_path(c, 0.8) for c in cnts
                                if cv2.contourArea(c) >= 6 or len(c) > 12) if p)

    page = {"format": 0, "id": a.id, "title": a.title, "world": a.world, "tier": a.tier, "zoom": zoom,
            "kind": a.kind, "size": [W, H], "palette": palette, "regions": regions,
            "lines": lines, "wake": {"layers": []}}
    with open(a.out, "w") as f:
        json.dump(page, f, separators=(",", ":"))

    # report, at the reference phone width
    sm = []
    for r in nums:
        ys, xs = np.nonzero(L == r["_i"])
        sm.append(min(np.ptp(ys) + 1, np.ptp(xs) + 1) * scale)
    below = sum(1 for s in sm if s < 44)
    kept = [int(L[int(pt.split(",")[1]), int(pt.split(",")[0])]) for pt in a.keep]
    keep_ok = all(k in numbered for k in kept)
    if dropped: print("dropped details (area, root, ...):", sorted(dropped, reverse=True)[:5], "total", len(dropped))
    print(f"{a.id}: {initial} areas found -> {len(nums)} numbered regions + {len(dets)} auto-fill details, "
          f"{len(palette)} colors ({len(forced & set(numbered))} kept numbered by --keep or because they touch no solid neighbour); numbered below 44 pt at {a.ref_width_pt:.0f} pt wide: {below}; "
          f"smallest numbered side {min(sm):.0f} pt; zoom {zoom:g}x; numbers under a detail before fix {covered_before}, "
          f"tightest number clearance {min(clearance):.0f} pt radius, {sum(1 for c in clearance if c < 9)} of {len(clearance)} under the 9 pt a 17 pt digit needs; kept-numbered points ok: {keep_ok}; file {len(json.dumps(page))//1024} KB; "
          f"{time.time()-t0:.1f}s to trace")

    if not a.no_check:                              # play the page perfectly and compare it with the art
        import os, sys
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from compare import compare
        os.makedirs("checks", exist_ok=True)
        r = compare(a.out, a.src, f"checks/{a.id}.jpg")
        print(f"check {a.id}: played vs original: mean difference {r['mean']:.1f}/255, {r['pct']:.1f}% of pixels clearly "
              f"different; most different: {r['where']}; {r['flag']}  (picture: checks/{a.id}.jpg)")


if __name__ == "__main__":
    main()
