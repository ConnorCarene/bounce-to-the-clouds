# Canal village (Daisy Loop)

2026-12-11. Daisy Loop's six placeholder cottages are replaced by a canal-house village built from Connor's Claude Design kit (`roblox-research/ideas/bounce-to-the-clouds/art/environment/canal-house-kit/`, 38 GLBs, prompt `art/environment/amsterdam-buildings-design-prompt.md`).

## What's there

- A paved square round the well (local x 12..68, z 130..177), with lamps and planters at its corners.
- 13 canal houses in five rows facing the square: north-west and north-east (the path up the big hill goes between them), west, east, and two south of the canal. Mixed widths (12/16/20), 2 to 4 storeys, all four gables, eight facade colours, flower boxes, shutters, shop awnings and hoisting beams.
- A little canal along the square's south side (x 4..76, z 179..187), water sunk 2 studs into the meadow with stone quays, railings, and the kit's footbridge where the Loop's path crosses it at (40, 183).
- Hiding spots (-40, 200) and (90, 195) keep 11+ studs of open ground; the island checkpoint volume and every route are unchanged.

## How it's built

- Data: `Islands.Layer1.Daisy.village` (`square`, `canals`, `rows`, `props`), moved to world coordinates by `Islands.placed`.
- Builder: `src/server/Dev/CanalHouses.luau` assembles a house from plinth + bodies + gable + facade pieces using the kit's snap table; `IslandBuilder` carves the canal, builds the village, keeps scatter (trees, shrubs) off it and leaves path pavers out where the bridge crosses.
- The kit lives in the place as `ServerStorage.CanalHouseKit`: one recoloured Model per piece, pivot at the kit's origin, front along the pivot's LookVector. Each MeshPart has attributes `Part` (Wall, Trim, Door...) and `ColorName`. Bodies, plinths and gables come in Rose and are recoloured per house by `Part == "Wall"`.
- Rebuild as before: `require(game.ServerScriptService.Server.Dev.IslandBuilder).buildAll()` (mind the require cache, see zones-layer1.md).

## Import findings

- GLBs arrived at the right stud size but grey (colours set from the last name segment, `colors.csv`), each piece with a random yaw, and every MeshPart re-centred on its own bounds, so the kit's origins were lost. The templates were rebuilt from the GLB vertex bounds.
- The importer turns each piece 180° about Y: a kit snap at (x, y, z) is `CFrame.new(-x, y, -z)` from the template pivot (`CanalHouses.at`).
- Outline meshes are inverted hulls: they render fine, but are set non-collide and shadowless. Windows, shutters, awnings, hoist beams, planters and bikes don't collide either.

## Checked

- Every storey and gable seats with 0.00 gap; every window, shutter and door sits on the wall's front face; stoops on the base stone.
- Playtest walk (Humanoid:MoveTo) from the Loop terrace across the bridge, through the square, up to the hill, out the east road to the Windmill bridge landing and down to the fast drop: every waypoint reached.
- Hunt: the three Loop spawns rolled critters at their hiding spots; no hiding spot, spawn marker or path touches a house.
- Not checked by eye: Studio's screenshot tool returns a blank viewport, so the look (colours, proportions from 50 studs) still needs Connor's eyes.

## Asset IDs (all Approved, creator user 7011641006)

| Piece | Asset ID |
|---|---|
| Ams_Awning_Std | 138320308886607 |
| Ams_BikeRack_Std | 125678298198762 |
| Ams_Body_12 | 93717665941676 |
| Ams_Body_16 | 125439273694044 |
| Ams_Body_20 | 118419484653611 |
| Ams_DoorFanlight_Coral | 120702257893122 |
| Ams_DoorFanlight_Leaf | 117125357222629 |
| Ams_DoorFanlight_Teal | 71536597417987 |
| Ams_DoorPlain_Coral | 109603883922936 |
| Ams_DoorPlain_Leaf | 86080407973384 |
| Ams_DoorPlain_Teal | 116691694870253 |
| Ams_Footbridge_Std | 116015785437570 |
| Ams_GableBell_12 | 108796781978436 |
| Ams_GableBell_16 | 95621780885609 |
| Ams_GableBell_20 | 111870872766112 |
| Ams_GableNeck_12 | 105379294255777 |
| Ams_GableNeck_16 | 133322630130118 |
| Ams_GableNeck_20 | 96360262208549 |
| Ams_GableSpout_12 | 73587939049342 |
| Ams_GableSpout_16 | 131130389607572 |
| Ams_GableSpout_20 | 76186682878367 |
| Ams_GableStep_12 | 91502202236863 |
| Ams_GableStep_16 | 76726172787529 |
| Ams_GableStep_20 | 83980268940210 |
| Ams_HoistBeam_Std | 108205051436173 |
| Ams_Planter_Std | 111141500336154 |
| Ams_Plinth_12 | 108132074964756 |
| Ams_Plinth_16 | 117668512216056 |
| Ams_Plinth_20 | 109990100308228 |
| Ams_Railing_Std | 80313688699234 |
| Ams_Shutters_Coral | 98427016621187 |
| Ams_Shutters_Leaf | 95866962592779 |
| Ams_Shutters_Teal | 101569027139878 |
| Ams_StoopSteps_Std | 91607696575999 |
| Ams_StreetLamp_Std | 134827691683756 |
| Ams_WindowArch_Std | 102137293724347 |
| Ams_WindowFlowerBox_Std | 125127043750985 |
| Ams_WindowSash_Std | 102324080812308 |
