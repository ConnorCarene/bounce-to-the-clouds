# Spawn layout: eight launchpads

Connor, 2026-12-22: "restructure the spawn layout to accommodate an eventual 8 launchpads". Data and
mover: `src/server/Dev/SpawnLayout.luau`. NPCs: `NpcSpots.luau` ([npc-spots.md](npc-spots.md)).

Players join on their own nest plot and walk in from any side, so the ring faces inwards all round.
Everything but the critter display stands on the paved
ring (38 studs out), and the middle is open.

| Clockwise from north | What |
|---|---|
| 0, 22.5, 45 | Launchpads 4, 5, 6 |
| 68 | Wendell |
| 90 | East spoke |
| 113, 135, 157 | Launchpads 7, 8, 9 |
| 180 | South spoke; past the ring, the critter display either side of it |
| 213 | Tally |
| 247 | Pip |
| 270 | West spoke |
| 293, 315 | Launchpads 2 (Kite Cliffs), 3 (Rainbow Rafters) |
| 338 | Path to the Loop |

- Pads are numbered by floor. Floor 1 needs none, so eight pads reach floor 9.
- A floor that isn't in `Config.World.Layers` gets a pale flat slab, `SkySpringSpot_Layer<n>`, labelled
  "Floor n / Soon". It has no tag, so nothing happens on it.
- The critter display (`Workspace.CritterShowcase`) is one row of eight per floor at z = 60, 68, 76 and 84.
  Don't delete critters from it: `CritterModels` clones the models from there.
  Each device draws a critter only within about 75 studs of the camera (`Visuals/CritterDisplay`): from
  the plots the row was half of all the triangles and draw calls on screen.
- The plaza's orange Springboard block is in `ServerStorage.Archive`. It did nothing, and it looked
  like a launchpad.

## Launches curve into open sky

Floor 2's and 3's clouds cover most of the plaza (y 972 and 1996), so a pad used to need clear sky
straight up. Only the south-west has that. Now a launch leans into its floor's **column** within the
first 600 studs, below anything over the plaza (the lowest is floor 2's fall-short cloud, 702), then
goes straight up (`Config.SkySpring.LeanHeight`, `Columns`, `Column`; `SkyFlight.positionAt`).

- Floors 2 and 3 keep the columns they had: (-18, 0) and (-30, 0).
- Floors 4 and up default to (-32, 24): clear up to y 3200 except for floor 3's soft cloud balls, which
  don't collide. **Every new floor must leave that column open**, its catch clouds and fall-short
  cloud included.

## Adding a floor's pad

Add the floor to `Config.World.Layers` and build it, then in the command bar (Edit mode):
`require(game.ServerScriptService.Server.Dev.GrayboxBuilder).buildSkySprings()`. Its slab becomes a pad.

To move things, change the data and run `require(game.ServerScriptService.Server.Dev.SpawnLayout).apply()`.
