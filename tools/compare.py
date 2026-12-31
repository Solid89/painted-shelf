#!/usr/bin/env python3
"""Play a traced page as a perfect player would and compare it with the original art.

Usage: compare.py pages/window-cat.json art/window-cat.jpg [checks/window-cat.jpg]

Every numbered region gets its right palette color, every auto-fill detail its own color,
and the outline layer goes on top, exactly as the game draws a finished Guided page.
Writes a picture (original | played | difference) and prints a score.
Also called by trace.py after every trace.
Needs: numpy pillow opencv-python-headless.
"""
import json, re, sys
import numpy as np, cv2
from PIL import Image

NUM = re.compile(r"[ML]|Z|-?\d+(?:\.\d+)?")


def rings(d):
    """Split absolute M/L/Z path data (what trace.py writes) into point rings."""
    out, cur = [], []
    toks = NUM.findall(d)
    i = 0
    while i < len(toks):
        t = toks[i]
        if t in ("M", "L"):
            cur.append((float(toks[i + 1]), float(toks[i + 2]))); i += 3
        else:
            if len(cur) >= 3: out.append(np.round(np.array(cur)).astype(np.int32))
            cur = []; i += 1
    return out


def fill_even_odd(canvas, d, color):
    mask = np.zeros(canvas.shape[:2], np.uint8)
    for ring in rings(d):
        layer = np.zeros_like(mask)
        cv2.fillPoly(layer, [ring], 1)
        mask ^= layer                                   # holes cut out, as the game draws them
    canvas[mask.astype(bool)] = color


def render(page):
    W, H = page["size"]
    hexes = {c["n"]: c["hex"] for c in page["palette"]}
    rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
    canvas = np.full((H, W, 3), 244, np.uint8)
    for r in page["regions"]:
        fill_even_odd(canvas, r["d"], rgb(r["hex"] if "hex" in r else hexes[r["n"]]))
    fill_even_odd(canvas, page["lines"], (0x3a, 0x23, 0x18))
    return canvas


def compare(page_path, art_path, out_path=None, warn_mean=10.0, warn_pct=8.0):
    page = json.load(open(page_path))
    played = render(page)
    art = np.asarray(Image.open(art_path).convert("RGB").resize((played.shape[1], played.shape[0])))
    diff = np.abs(art.astype(int) - played.astype(int)).sum(2)
    mean, pct = diff.mean() / 3, (diff > 90).mean() * 100
    # the three worst 1/8-page blocks, so a reader knows where to look
    H, W = diff.shape
    names = ["top", "upper", "mid-upper", "mid", "mid-lower", "lower", "lower", "bottom"]
    blocks = []
    for by in range(0, H - H // 8 + 1, H // 8):
        for bx in range(0, W - W // 4 + 1, W // 4):
            blocks.append(((diff[by:by + H // 8, bx:bx + W // 4] > 90).mean() * 100, bx // (W // 4), by // (H // 8)))
    cols = ["left", "center-left", "center-right", "right"]
    worst = sorted(blocks, reverse=True)[:3]
    where = ", ".join(f"{names[min(by, 7)]} {cols[min(bx, 3)]} ({p:.0f}%)" for p, bx, by in worst)
    if out_path:
        heat = np.clip(diff / 3, 0, 255).astype(np.uint8)
        heat = cv2.applyColorMap(heat, cv2.COLORMAP_INFERNO)[:, :, ::-1]
        gap = np.full((H, 12, 3), 255, np.uint8)
        Image.fromarray(np.hstack([art, gap, played, gap, heat])).save(out_path, quality=82)
    flag = "OK" if mean <= warn_mean and pct <= warn_pct else "CHECK THE PICTURE"
    return {"mean": mean, "pct": pct, "where": where, "flag": flag}


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    r = compare(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
    print(f"played vs original: mean difference {r['mean']:.1f}/255, {r['pct']:.1f}% of pixels clearly different; "
          f"most different: {r['where']}; {r['flag']}")
