--[[
	SpawnLayout: where the things round the spawn stand, and a mover that puts them there.

	Eight launchpad spots ring the plaza, one per sky floor (2 to 9), clockwise from the north-west.
	A floor that exists (Config.World.Layers) has a working Sky Spring pad on its
	spot; the others show a pale "Soon" slab that does nothing. When a floor is added,
	GrayboxBuilder.buildSkySprings() swaps its slab for a real pad.

	This is the data (docs/spawn-layout.md): GrayboxBuilder builds the pads from it, HubDecor the
	benches, and both keep off the critter display. The NPCs' spots are in NpcSpots. After a change,
	from the command bar in Edit mode:

		require(game.ServerScriptService.Server.Dev.SpawnLayout).apply()

	It moves what is there and changes nothing the second time.

	Directions are degrees clockwise from north (-Z).
]]

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SpawnLayout = {}

local function polar(degrees: number, r: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(r * math.sin(a), 0, -r * math.cos(a))
end

-- The pads stand on the paved ring, this far from the spawn, each turned to face it.
SpawnLayout.PAD_RADIUS = 38
SpawnLayout.PAD_SIZE = 10

-- The gaps between them leave the spokes (90, 180, 270 and the Loop's 338) and Wendell's stall (68)
-- open. The south-west (180 to 270) has no pads: Pip and Tally stand there.
SpawnLayout.PADS = {
	{ layer = 2, angle = 293 },
	{ layer = 3, angle = 315 },
	{ layer = 4, angle = 0 },
	{ layer = 5, angle = 22.5 },
	{ layer = 6, angle = 45 },
	{ layer = 7, angle = 113 },
	{ layer = 8, angle = 135 },
	{ layer = 9, angle = 157 },
}

-- Ground-level middle of a pad's spot, turned so its front faces the spawn.
function SpawnLayout.padCFrame(angle: number): CFrame
	return CFrame.lookAt(polar(angle, SpawnLayout.PAD_RADIUS), Vector3.zero)
end

-- The critter display: one row per floor on the grass south of the plaza, half each side of the
-- south spoke, facing the plaza.
local ROWS = {
	{ z = 60, "Puff", "Drifflet", "Fluffkin", "Cloudapillar", "Moomulus", "Nimbee", "Alpuffa", "Billowhale" },
	{ z = 68, "Flitwing", "Ribboneel", "Diamondback", "Dachsock", "Skirrel", "Deltaray", "Frillow", "Drakite" },
	{
		z = 76,
		"Puddlehop",
		"Dripsnail",
		"Prismole",
		"Wellyduck",
		"Drizzolotl",
		"Brollyfish",
		"Raincoon",
		"Drizzlesaur",
	},
	{ z = 84, "Boomlet", "Zaprat", "Sparkram", "Wattbat", "Ohmster", "Zebolt", "Boomceros", "Dynamoose" },
}
local ROW_X = { -34, -27, -20, -13, 13, 20, 27, 34 }

SpawnLayout.CRITTERS = {} :: { [string]: Vector3 }
for _, row in ROWS do
	for i, name in ipairs(row) do
		SpawnLayout.CRITTERS[name] = Vector3.new(ROW_X[i], 0, row.z)
	end
end

-- Benches: in front of and behind the critter display, facing it.
SpawnLayout.BENCHES = {
	{ at = Vector3.new(-23, 0, 50), facing = Vector3.new(-23, 0, 60) },
	{ at = Vector3.new(23, 0, 50), facing = Vector3.new(23, 0, 60) },
	{ at = Vector3.new(-23, 0, 94), facing = Vector3.new(-23, 0, 84) },
	{ at = Vector3.new(23, 0, 94), facing = Vector3.new(23, 0, 84) },
}

-- Ground HubDecor keeps its props off: middle and radius.
function SpawnLayout.keepClear(): { { at: Vector3, r: number } }
	local out = {}
	for _, pad in SpawnLayout.PADS do
		table.insert(out, { at = polar(pad.angle, SpawnLayout.PAD_RADIUS), r = SpawnLayout.PAD_SIZE * 0.75 })
	end
	for _, at in SpawnLayout.CRITTERS do
		table.insert(out, { at = at, r = 4 })
	end
	return out
end

-- Height of the solid ground at a point, ignoring the display itself.
local function groundAt(at: Vector3, params: RaycastParams): number
	local hit = Workspace:Raycast(Vector3.new(at.X, 12, at.Z), Vector3.new(0, -20, 0), params)
	assert(hit, string.format("no ground at %.1f, %.1f: build HubGround first", at.X, at.Z))
	return hit.Position.Y
end

-- Moves the display's critters to their places, keeping each one's facing and its height over the
-- ground. Returns how many moved.
local function placeCritters(): number
	local showcase = Workspace:FindFirstChild("CritterShowcase")
	if not showcase then
		warn("[SpawnLayout] no Workspace.CritterShowcase")
		return 0
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- Not the stalls either: one may stand where a critter is going, or where it comes from.
	local ignore: { Instance } = { showcase }
	for _, name in { "NPCShowcase", "NPCStalls" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(ignore, found)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local moved = 0
	for _, model in showcase:GetChildren() do
		local target = SpawnLayout.CRITTERS[model.Name]
		if not target or not model:IsA("Model") then
			warn("[SpawnLayout] no place for " .. model:GetFullName())
			continue
		end
		local middle = model:GetBoundingBox().Position
		local across = Vector3.new(target.X - middle.X, 0, target.Z - middle.Z)
		if across.Magnitude > 0.05 then
			local rise = groundAt(target, params) - groundAt(middle, params)
			model:PivotTo(model:GetPivot() + across + Vector3.new(0, rise, 0))
			moved += 1
		end
	end
	return moved
end

-- The plaza's old orange block looked like a launchpad and did nothing: training is on each plot.
local function archiveSpringboard(hub: Instance): boolean
	local block = hub:FindFirstChild("Springboard")
	if not block then
		return false
	end
	local archive = ServerStorage:FindFirstChild("Archive")
	if not archive then
		archive = Instance.new("Folder")
		archive.Name = "Archive"
		archive.Parent = ServerStorage
	end
	block.Parent = archive
	return true
end

-- Brings the saved map to this layout. Returns one line per kind of thing on what it did.
function SpawnLayout.apply(): { string }
	local GrayboxBuilder = require(script.Parent.GrayboxBuilder)
	local HubDecor = require(script.Parent.HubDecor)
	local NpcSpots = require(script.Parent.NpcSpots)

	local report = {}
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	assert(hub, "Workspace.Graybox is not built")
	table.insert(report, "springboard block archived: " .. tostring(archiveSpringboard(hub)))
	-- The old pads go first, so the NPCs' ground check doesn't find them, then the NPCs.
	GrayboxBuilder.buildSkySprings()
	for _, line in NpcSpots.place() do
		table.insert(report, line)
	end
	table.insert(report, string.format("critters moved: %d", placeCritters()))
	table.insert(report, string.format("benches: %d", HubDecor.rebuildBenches()))
	return report
end

return SpawnLayout
