# Audio licences

**Rule (Kelly, Dec 31): music is licensed, tool sounds are recorded, every file's licence is recorded here, and Kelly
approves the final picks by ear.** No audio file goes into `audio/` without a row below. `python3 tools/check_audio.py`
fails if a file has no complete row.

## What is allowed
- Licensed for commercial use in a paid-free-with-purchases app on iOS, web and Android, with no end date.
- Public domain (CC0) or a paid licence with a receipt, or CC-BY where the credit can be shown in the app (Settings > Credits).
- **Not allowed:** non-commercial (NC) licences, "free for personal use", music from video platforms or streaming, AI-made
  audio whose terms don't clearly allow this use, samples lifted from other products, anything where we can't keep proof.
- Keep proof: the licence page saved as a PDF or the receipt, kept by Kelly (the "Proof" column says where). The repo holds only this table.
- Recorded tool sounds are recorded by us or by someone who assigns the rights in writing; write that in the Source column.

## Files
One row per file. Every column must be filled in; "Approved by Kelly" is the date Kelly said yes after listening.
Credit text is what the app shows in Settings > Credits ("n/a" if the licence needs none).

| File | What it is | Creator | Source (where we got it) | Licence | Licence link | Got it on | Proof kept | Credit text | Approved by Kelly |
|---|---|---|---|---|---|---|---|---|---|

(No audio has been added yet. Nothing in `audio/manifest.json` has a file.)

## Process
1. Kelly or Claude shortlists candidates. Claude can describe what each layer needs (see `audio/manifest.json`), but
   cannot listen, and cannot check a licence's proof. Kelly listens and decides.
2. Add the file under `audio/` and its row here. Claude runs `tools/check_audio.py` (and `--credits` to rebuild
   `audio/credits.json`, which the app's Credits screen reads).
3. Kelly approves each file by ear on a device. Put the date in the last column.
4. A file without an approval date is treated as a draft: the check lists it and the release build should not ship it.
