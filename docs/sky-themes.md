# Sky themes per floor

Each floor has its own sky and lighting, and the sky fades from one floor's look to the next as you go up. The work is done on each player's own device (`src/client/Visuals/SkyThemes.luau`), from the themes in `Config.SkyThemes`.

## How it works

- **One theme per floor** in `Config.SkyThemes.Floors`, in layer order. A theme sets:
  - the Atmosphere: Color, Decay, Density, Offset, Glare, Haze;
  - Lighting: Ambient, OutdoorAmbient, Brightness, ClockTime (so the sun can move between floors);
  - a ColorCorrection tint (`Lighting.SkyTint`, made by the script): TintColor, Saturation, Contrast, Brightness;
  - optionally a skybox (`skybox = { Bk = "rbxassetid://…", Dn = …, Ft = …, Lf = …, Rt = …, Up = … }`). Floors without one keep the place's skybox.
- **Blend by height.** The camera's focus height (which follows the character, so zooming doesn't matter) becomes a "floor position": 1.0 on floor 1, 2.0 on floor 2, fractions between.
  - A floor's theme holds from `HoldBelow` (100) studs under its base to `HoldAbove` (200) over it. That covers its course and a sky layer's return cloud.
  - Between floors it blends, eased in and out. Climbing between floor 1 and floor 2 is really the Sky Spring launch, so the fade plays during that flight. A short launch's fall-short cloud sits partway, so it gets an in-between sky.
- **Skyboxes can't blend** (they're six fixed images). A floor's skybox swaps in halfway (`SkyboxSwapAt`). `MidHaze` thickens the haze in the middle of every blend so the swap can't be seen.
- Lighting changed on a client only affects that player, so each player sees the sky for their own height.

## Tuning in Studio (the Sky preview panel)

During a Studio playtest, a panel on the right of the screen (`Config.Dev.SkyPreview = true`) lets you:

1. **Drag the slider** to see the sky anywhere from floor 1 to the top floor. **Live** hands it back to your real height.
2. **Freeze** stops the script writing Lighting. Then change `Lighting`, its `Atmosphere` and `SkyTint` by hand in the Properties panel (in the Client view while playing).
3. **Print** writes the live values to the Output as a floor entry. Paste it into `Config.SkyThemes.Floors` in place of that floor.

The panel never shows in a live game.

## The placeholder themes

- **Meadow Hills (floor 1):** a clear afternoon, soft green-gold horizon. Close to the place's current lighting.
- **Kite Cliffs (floor 2):** golden hour, a peach sky and coral horizon, a little glare and haze.

They're there to make the fade obvious. Swap them for the final palette.

## Studio check (2026-12-08)

The same spot on the plaza at three preview positions:

| Floor 1 | Halfway (1.5) | Floor 2 |
|---|---|---|
| ![](screenshots/sky-floor1.jpg) | ![](screenshots/sky-floor1.5.jpg) | ![](screenshots/sky-floor2.jpg) |

- The blend and the panel work. Halfway is a soft grey-violet haze (MidHaze), and floor 2 has a warm coral horizon and peach-tinted ground.
- The place's skybox is a blue day sky, and Atmosphere only colors it near the horizon, so floor 2's upper sky still looks blue. For a sky that's peach all over, give floor 2 its own skybox, or raise floor 2's Atmosphere Density and Haze so more of the sky takes its color.

## Not built yet

- **Floating themed islands** around each floor. Put them in that floor's folder, out of reach (far enough out, or with collisions off). Streaming is on with a 1,024-stud radius, so islands farther out than that need low-detail stand-ins or to stay loaded.
- **Terrain clouds.** The place has none. Their color and cover could be added to the themes later.
