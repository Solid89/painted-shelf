#!/usr/bin/env python3
"""Turn a Gemini page picture into region data (docs/REGION-FORMAT.md, v0).

Usage: trace.py art/window-cat.jpg pages/window-cat.json --id window-cat \
         --title "Window Cat" --world cozy-cottage --tier quick --colors 7 --target 50

Method: dark outline pixels become the `lines` layer. Every other pixel is put into
one of K palette colors (k-means). Same-color pixels that touch form one region. Small
regions are merged into the neighbour they share the longest border with until the page
is under the region target. Each region is written as an outer polygon; regions are
listed largest first so smaller ones sit on top (a tap goes to the topmost).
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
         "Yellow": (250, 225, 110), "Green": (120, 170, 90), "Tan": (210, 170, 110)}


def neighbours(L):
    """Shared border length between every pair of touching labels."""
    a = np.concatenate([L[:, :-1].ravel(), L[:-1, :].ravel()])
    b = np.concatenate([L[:, 1:].ravel(), L[1:, :].ravel()])
    m = a != b
    lo, hi = np.minimum(a[m], b[m]), np.maximum(a[m], b[m])
    keys, counts = np.unique(lo.astype(np.int64) * 1_000_000 + hi, return_counts=True)
    pairs = {}
    for k, c in zip(keys, counts):
        pairs[(int(k // 1_000_000), int(k % 1_000_000))] = int(c)
    return pairs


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
    ap.add_argument("--colors", type=int, default=7); ap.add_argument("--target", type=int, default=50)
    ap.add_argument("--min-area", type=int, default=500)
    ap.add_argument("--ink", type=int, default=55)
    a = ap.parse_args()
    t0 = time.time()

    im = np.asarray(Image.open(a.src).convert("RGB"))
    H, W = im.shape[:2]
    lum = im.astype(float).mean(2)
    ink_core = (lum < a.ink).astype(np.uint8)
    ink = cv2.dilate(ink_core, np.ones((3, 3), np.uint8), iterations=1).astype(bool)

    # palette from non-outline pixels
    px = im[~ink].astype(float)
    rng = np.random.default_rng(1)
    sample = px[rng.choice(len(px), min(60000, len(px)), replace=False)]
    centers, _ = kmeans2(sample, a.colors, minit="++", seed=1)
    d = ((im[:, :, None, :].astype(float) - centers[None, None]) ** 2).sum(3)
    pal = d.argmin(2).astype(np.uint8)
    # outline pixels take the palette of the nearest non-outline pixel
    idx = ndi.distance_transform_edt(ink, return_distances=False, return_indices=True)
    pal = pal[idx[0], idx[1]]
    pal = cv2.medianBlur(pal, 5)

    # regions = touching same-color pixels
    L = np.zeros((H, W), np.int32); n = 0; region_pal = {}
    for c in range(a.colors):
        lab, k = ndi.label(pal == c)
        L[lab > 0] = lab[lab > 0] + n
        for i in range(1, k + 1): region_pal[n + i] = c
        n += k
    initial = len(np.unique(L))

    # merge small regions into the neighbour with the longest shared border
    while True:
        ids, areas = np.unique(L, return_counts=True)
        small = int(np.argmin(areas))
        if len(ids) <= a.target and areas[small] >= a.min_area:
            break
        victim = int(ids[small])
        nb = {}
        for (p, q), c in neighbours(L).items():
            if p == victim: nb[q] = c
            elif q == victim: nb[p] = c
        if not nb: break
        target = max(nb, key=nb.get)
        L[L == victim] = target
    ids = [int(i) for i in np.unique(L)]

    # palette numbers, 1..K by first use, and display colors from the real picture
    used = sorted({region_pal[i] for i in ids})
    num = {c: i + 1 for i, c in enumerate(used)}
    palette = []
    for c in used:
        mask = (pal == c) & ~ink
        rgb = im[mask].mean(0).round().astype(int)
        name = min(NAMES, key=lambda nm: sum((rgb[j] - NAMES[nm][j]) ** 2 for j in range(3)))
        palette.append({"n": num[c], "hex": "#%02x%02x%02x" % tuple(rgb), "name": name,
                        "symbol": SYMBOLS[num[c] - 1]})
    seen = {}
    for p in palette:                       # keep names unique
        seen[p["name"]] = seen.get(p["name"], 0) + 1
        if seen[p["name"]] > 1: p["name"] += f" {seen[p['name']]}"

    # one polygon per region (outer outline only), biggest first
    regions = []
    for i in ids:
        # merged regions can be several pieces; keep each as one region only if connected
        mask = (L == i).astype(np.uint8)
        grown = cv2.dilate(mask, np.ones((3, 3), np.uint8), iterations=1)
        cnts, _ = cv2.findContours(grown, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        if not cnts: continue
        ds = []
        parts = []
        for cnt in cnts:
            if cv2.contourArea(cnt) < 30: continue
            p = poly_path(cnt, 1.2)
            if p: parts.append(p); ds.append(cv2.contourArea(cnt))
        if not parts: continue
        dist = cv2.distanceTransform(np.pad(mask, 1), cv2.DIST_L2, 5)   # pad: page edge is not open space
        y, x = np.unravel_index(dist.argmax(), dist.shape)
        x -= 1; y -= 1
        regions.append({"area": sum(ds), "id": "", "n": num[region_pal[i]], "d": "".join(parts),
                        "label": [int(x), int(y)]})
    regions.sort(key=lambda r: -r["area"])
    for k, r in enumerate(regions, 1):
        r["id"] = f"r{k:02d}"; del r["area"]

    # outline layer: filled (even-odd) shapes of the dark pixels
    cnts, _ = cv2.findContours(ink_core, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
    lines = "".join(p for p in (poly_path(c, 0.8) for c in cnts if cv2.contourArea(c) >= 6
                                or len(c) > 12) if p)

    page = {"format": 0, "id": a.id, "title": a.title, "world": a.world, "tier": a.tier,
            "kind": a.kind, "size": [W, H], "palette": palette, "regions": regions,
            "lines": lines, "wake": {"layers": []}}
    with open(a.out, "w") as f:
        json.dump(page, f, separators=(",", ":"))
    print(f"{a.id}: {initial} regions before merging, {len(regions)} after, "
          f"{len(palette)} colors, file {len(json.dumps(page))//1024} KB, "
          f"{time.time()-t0:.1f}s to trace")


if __name__ == "__main__":
    main()
