#!/usr/bin/env python3
"""Check audio/ against audio/manifest.json and audio/LICENSES.md.

Usage: check_audio.py [--credits] [--release] [audio-dir]
  Lists every manifest entry as: ok / needed (no file yet) / problem.
  A problem (exit 1): a file in audio/ that no row in LICENSES.md covers or whose row has an empty column, a manifest file
  that is not under audio/, or music layers in one scene that differ in length (not checked here: needs a decoder, see docs/AUDIO.md).
  --release : also fail if any file is missing an approval date, or any manifest file is missing.
  --credits : write audio/credits.json from the Credit text column (rows whose credit is not "n/a").
"""
import json, os, sys

COLS = ["File", "What it is", "Creator", "Source", "Licence", "Licence link", "Got it on", "Proof kept", "Credit text", "Approved by Kelly"]
SKIP = {"LICENSES.md", "manifest.json", "credits.json", "README.md"}


def rows(path):
    out = []
    for line in open(path, encoding="utf-8"):
        if not line.startswith("|"): continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) != len(COLS) or cells[0] in ("File", "---") or set(cells[0]) <= set("-"): continue
        out.append(dict(zip(COLS, cells)))
    return out


def main(argv):
    credits = "--credits" in argv; release = "--release" in argv
    args = [a for a in argv if not a.startswith("--")]
    d = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
    manifest = json.load(open(os.path.join(d, "manifest.json"), encoding="utf-8"))
    table = {r["File"]: r for r in rows(os.path.join(d, "LICENSES.md"))}
    wanted = [(f"sounds/{k}", v["file"]) for k, v in manifest["sounds"].items()]
    for scene, s in manifest["music"].items(): wanted += [(f"music/{scene}", l["file"]) for l in s["layers"]]
    bad, present = [], set()
    for what, f in wanted:
        if os.path.exists(os.path.join(d, f)):
            present.add(f); r = table.get(f)
            if not r: bad.append(f"{f}: file exists but has no row in LICENSES.md"); status = "PROBLEM"
            elif any(not r[c] for c in COLS): bad.append(f"{f}: row has an empty column"); status = "PROBLEM"
            elif release and r["Approved by Kelly"].lower() in ("", "no", "n/a", "pending"): bad.append(f"{f}: not approved by Kelly yet"); status = "PROBLEM"
            else: status = "ok"
        else:
            status = "needed"
            if release: bad.append(f"{f}: missing")
        print(f"{status:8} {what:28} {f}")
    for root, _, files in os.walk(d):
        for n in files:
            rel = os.path.relpath(os.path.join(root, n), d)
            if n in SKIP or rel in present: continue
            if rel in table: continue
            bad.append(f"{rel}: in audio/ but not in the manifest or LICENSES.md")
    if credits:
        cr = sorted({r["Credit text"] for r in table.values() if r["Credit text"].lower() not in ("n/a", "")})
        json.dump({"credits": cr}, open(os.path.join(d, "credits.json"), "w", encoding="utf-8"), indent=1)
        print(f"credits.json: {len(cr)} credit line(s)")
    n_need = sum(1 for w, f in wanted if f not in present)
    print(f"{len(present)} file(s) present, {n_need} still needed, {len(bad)} problem(s)")
    for b in bad: print("PROBLEM:", b)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
