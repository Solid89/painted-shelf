#!/usr/bin/env python3
"""Draw each wake layer over the art so it can be checked by eye. Usage: wake_check.py <page-id> <out.png>"""
import json, sys, os
import numpy as np, cv2
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from compare import rings
pid, out = sys.argv[1:3]
page = json.load(open(f"pages/{pid}.json")); art = cv2.imread(f"art/{pid}.jpg")
byid = {r["id"]: r for r in page["regions"]}
img = (art * .45 + 140).astype(np.uint8)
cols = [(0,0,255),(255,0,0),(0,160,0),(0,140,255),(200,0,200),(200,200,0),(0,0,0)]
for i, L in enumerate(page.get("wake", {}).get("layers", [])):
    c = cols[i % len(cols)]; ov = img.copy()
    for rid in L["regions"]:
        for g in rings(byid[rid]["d"]): cv2.fillPoly(ov, [g.astype(np.int32)], c)
    img = cv2.addWeighted(ov, .7, img, .3, 0)
    ys = [byid[r]["label"][1] if byid[r].get("label") else 0 for r in L["regions"]]
    cv2.putText(img, f"{L['name']}:{len(L['regions'])}", (6, 24 + 22 * i), cv2.FONT_HERSHEY_SIMPLEX, .7, c, 2)
cv2.imwrite(out, cv2.resize(img, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA))
