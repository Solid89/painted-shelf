#!/usr/bin/env python3
"""Turn a generated picture (any size, PNG or JPG) into the banked format: 864 x 1152 (3:4 portrait), RGB JPG.

Usage: prepare_art.py input.png art/<page-id>.jpg
A picture that isn't 3:4 is centre-cropped to 3:4 first (so keep important things away from the top/bottom or side edges),
then resized with area averaging. Prints what it did. Needs: pillow."""
import sys
from PIL import Image

def main(src, dst):
    im = Image.open(src).convert("RGB"); w, h = im.size
    want = 3 / 4
    if abs(w / h - want) > 0.002:
        if w / h > want: nw, nh = round(h * want), h
        else: nw, nh = w, round(w / want)
        x, y = (w - nw) // 2, (h - nh) // 2
        im = im.crop((x, y, x + nw, y + nh))
        print(f"cropped {w}x{h} to {nw}x{nh} (lost {w - nw} px across, {h - nh} px down)")
    if im.size[0] < 864: print(f"WARNING: only {im.size[0]} px wide; 864 or more is wanted")
    im.resize((864, 1152), Image.LANCZOS).save(dst, "JPEG", quality=92, dpi=(72, 72))
    print(f"wrote {dst} 864x1152")

if __name__ == "__main__":
    if len(sys.argv) != 3: sys.exit(__doc__)
    main(*sys.argv[1:])
