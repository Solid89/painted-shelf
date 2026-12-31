# Music and sound (v0)

Kelly, Dec 31: "music and sound: licensed music layers + recorded tool sounds, licences recorded in the repo, Kelly approves
final picks by ear." Status: the plumbing is built and tested; **no real audio exists yet**. Claude cannot listen, cannot
source licensed music or check a licence's proof, and cannot record sounds. So the game ships silent until Kelly adds files.

## What exists
- `audio/manifest.json`: the 7 tool sounds and the music scenes, with the file each one needs and when it plays.
- `audio/LICENSES.md`: the licence rules and the table every file must have a row in, including Kelly's approval date.
- `tools/check_audio.py`: lists what is present / still needed; fails if a file has no complete licence row (`--release`
  also fails on a missing file or missing approval; `--credits` writes `audio/credits.json` for the in-app Credits screen).
- `source/Sources/AudioManager.swift`: plays tool sounds and the music layers. A file that isn't in the app is skipped, so it
  works with no audio at all. Settings: Music, Sound effects, Credits.
- `viewer/slice.html`: the same events and layer behavior with PLACEHOLDER tones made in the browser, only so Kelly can hear
  *when* things sound and how the music builds. They are not the real sound and are not meant to ship.

## The sounds (when each plays)
`select` (a color is picked), `fill` (a space colored correctly), `wrong` (a wrong color gently blocked; soft, never a buzzer),
`paint` (Cozy), `complete` (a Guided page finished, with the wake-up), `signed` (Cozy chime), `daily` (today's picture finished).
Fills can come fast (a tap every fraction of a second), so `fill`, `paint` and `select` should be very short (under a third of a second).

## The music
- Scenes: `shelf` (home screen, one calm layer) and one per world (or the `default` set for every world).
- A page scene has **three layers of exactly the same length that loop seamlessly**: a warm base from the start, a gentle melody
  from about a third of the page, bells and shimmer from about two thirds. They start together and fade in (1.5 s) as the page fills,
  so the music grows with the coloring; Cozy sits at a calm middle level. Leaving a page returns to the shelf scene.
- Never plays over the player's own music or podcast; honors the iPhone silent switch; pauses in the background and on calls.
- Music and sound can each be turned off in Settings. The web check logs nothing as "played" when sound is off.

## Format for files
AAC in `.m4a` (or `.caf`), 44.1 kHz stereo. Tool sounds: short, no long silence at the end. Music layers: the same length to the
sample within a scene, loop-ready (no fade in or out at the ends), moderate level (the game plays them at about half volume).
Keep the whole `audio/` folder small (the app is also meant to download offline): a few MB for all of it.
The layers can't be checked for equal length here (needs a decoder); check them in an audio editor before adding.

## How Kelly adds a file
1. Pick it by ear. Check the licence allows commercial use in an app, with no end date (rules in `audio/LICENSES.md`).
2. Send it to Claude with: the licence name and link, who made it, where it came from, and where the proof is kept.
3. Claude files it under `audio/`, adds the row to `audio/LICENSES.md`, runs `tools/check_audio.py`, and posts the result.
4. Kelly confirms by ear on a device; the approval date goes in the table.

## For Alfred / Kelvin (Xcode)
Add the `audio/` folder to the app target as a **folder reference** (blue folder, "Create folder references"), so the files keep
their sub-folders. Also add `audio/manifest.json` and, once there are credits, `audio/credits.json`. No capability is needed.
The silent switch and mixing are handled in code (`AVAudioSession` ambient, mix with others).

## Not built / open
- No real audio, no per-world music, no sound on button taps or on the shelf, no haptics. (Haptics would be a separate small step.)
- No fade-out of the music when a page is finished beyond the full set playing through the wake-up.
- Swift is uncompiled and untested; nothing has been heard on a device.
