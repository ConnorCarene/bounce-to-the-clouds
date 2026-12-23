# Golden feather cutscene

**Date:** 2026-12-23, branch `feather-cutscene` (off `secrets-and-lighthouses`). Connor asked for "a quick little cutscene to picking up the golden feathers with improved VFX and SFX".

About 1.7 seconds, on the finder's own screen only. Code: `src/client/Visuals/FeatherCutscene.luau`. Tuning: `Config.GoldenFeathers.Cutscene`.

| Beat | Seconds | What |
|---|---|---|
| Rise | 0 to 0.55 | The feather leaps off its spot and spirals up round you on a gold ribbon. The camera swings in low, cinema bars close, you turn to face it |
| Burst | 0.55 | Rays, a ring, sparks and drifting gold down over your head. You cheer. "Golden feather! 7 of 24 on Meadow Hills", with a pip per feather and the new one popping in |
| Hold | 0.8 | It's held up against the sky |
| Bank | 0.3 | The camera goes back while a feather flies into the Feathers counter, which ticks up as it lands |

- **A floor's last feather** gets 1.8 s of hold, a gold tint, up to 10 others circling it, five feathers to the counter and its own fanfare.
- **It never makes you fall.** The camera and the stop only happen when you're standing on ground that stays put. In the air, on a bounce cloud, a pink stone or a prism bridge, or during a hoop dash, the feather and its burst follow you and you keep control. Landing within the rise still gets the full version. While stopped you're held in place, so wind can't push you off.
- **Repeat finds:** a click, tap or jump skips to the end, and each find on a floor sounds a little higher than the last.
- With Reduced Motion on, there is no camera move.

## Sounds

Made from scratch by `synth_feather_sounds.py` (project files `art/audio/feather/`): grab, rise, reveal, set, bank. Uploaded 2026-12-23; the ids are in `Config.GoldenFeathers.Sounds`. A sound with an empty id plays the same moment on the training chime.

## Trying it in Studio

In a playtest, in the **client** view, set the attribute `DevFeatherPreview` on your own Player: `5` (the fifth of 12) or `set` (the last one). Nothing is saved. A golden feather has to be streamed in for it to have one to copy, so stand near one.
