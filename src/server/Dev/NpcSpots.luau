--[[
	NpcSpots: where each hub NPC stands, and a mover that puts them there.

	Each NPC has a spot that suits its job (docs/npc-spots.md). SPOTS is the data: change a spot
	there, then move everyone from the command bar:

		require(game.ServerScriptService.Server.Dev.NpcSpots).place()

	An NPC with a stall moves together with it, keeping its place behind the counter. Both are set on
	whatever ground is under the stall. Running it again changes nothing. HubDecor reads SPOTS too and
	keeps its props off them, so the order of HubGround.build() and place() doesn't matter, but place()
	needs the hub's ground to be there.

	Studio-only developer tool. The models are Workspace.NPCShowcase (the NPCs) and
	Workspace.NPCStalls (the stalls); a stall's front is its pivot's LookVector.
]]

local Workspace = game:GetService("Workspace")

local NpcSpots = {}

export type Spot = {
	npc: string,
	-- The stall it stands in, or nil for an NPC in the open.
	stall: string?,
	-- Middle of the stall (or the NPC), and the point it faces, at ground level.
	at: Vector3,
	facing: Vector3,
	-- Ground kept clear round `at` by HubDecor, studs.
	clear: number,
}

-- "The spawn" is the origin, the middle of the plaza. Players join on their own nest plot
-- (PlotService) and walk in from any side.
NpcSpots.SPOTS = {
	-- Launch official: on the paved ring across the west spoke from the first launchpad, the one a new
	-- player wants next, facing the spawn.
	{
		npc = "Launchmaster_Pip",
		stall = "Stall_Pip",
		at = Vector3.new(-34.5, 0, 14.7),
		facing = Vector3.zero,
		clear = 8,
	},
	-- Daily gift and mail: on the ring between the launchpads and the east spoke, facing the spawn.
	{
		npc = "Wendell",
		stall = "Stall_Wendell",
		at = Vector3.new(34.8, 0, -14),
		facing = Vector3.zero,
		clear = 8,
	},
	-- Cloud Market: on the ring beside the south spoke, which leads to the nest plots.
	{
		npc = "Tally",
		stall = "Stall_Tally",
		at = Vector3.new(-20.4, 0, 31.4),
		facing = Vector3.zero,
		clear = 8,
	},
	-- Naturalist: beside the paved path to the Loop's start pad, facing players who come up it. Its
	-- counter is inside the hub SafeZone, which ends at z = -170.
	{
		npc = "Bramblewick",
		stall = "Stall_Bramblewick",
		at = Vector3.new(-77, 0, -165),
		facing = Vector3.new(-58, 0, -150),
		clear = 8,
	},
	-- Coach: on the plaza, facing the spawn. No stall.
	{
		npc = "Coach_Boing",
		at = Vector3.new(18, 0, 8),
		facing = Vector3.zero,
		clear = 4,
	},
} :: { Spot }

-- Corners of a stall's platform, for finding the ground under it.
local HALF_WIDTH, HALF_DEPTH = 5.4, 3.8

-- Height of the ground at a point: the highest solid thing there that isn't an NPC or a stall.
local function groundAt(p: Vector3, params: RaycastParams): number
	local hit = Workspace:Raycast(Vector3.new(p.X, 12, p.Z), Vector3.new(0, -20, 0), params)
	assert(hit, string.format("no ground at %.1f, %.1f: build HubGround first", p.X, p.Z))
	return hit.Position.Y
end

-- Moves every NPC and stall to its spot. Returns one line per NPC on what it did.
function NpcSpots.place(): { string }
	local npcs = Workspace:FindFirstChild("NPCShowcase")
	local stalls = Workspace:FindFirstChild("NPCStalls")
	assert(npcs and stalls, "Workspace.NPCShowcase or Workspace.NPCStalls is missing")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { npcs, stalls }

	local report = {}
	for _, spot in NpcSpots.SPOTS do
		local npc = npcs:FindFirstChild(spot.npc) :: Model?
		local stall = if spot.stall then stalls:FindFirstChild(spot.stall) :: Model? else nil
		assert(npc and (stall or not spot.stall), "missing the model for " .. spot.npc)

		local flat = CFrame.lookAt(spot.at, Vector3.new(spot.facing.X, spot.at.Y, spot.facing.Z))
		local y = groundAt(spot.at, params)
		if stall then
			for _, corner in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
				local at = flat * Vector3.new(corner.X * HALF_WIDTH, 0, corner.Y * HALF_DEPTH)
				if math.abs(groundAt(at, params) - y) > 0.05 then
					warn(string.format("[NpcSpots] uneven ground under %s", spot.npc))
				end
			end
		end

		-- The model whose pivot is the spot: the stall, or the NPC when it has none.
		local base: Model = stall or npc
		local target = flat + Vector3.new(0, y - spot.at.Y, 0)
		local moved = not target:FuzzyEq(base:GetPivot(), 1e-4)
		if moved then
			local behindCounter = base:GetPivot():ToObjectSpace(npc:GetPivot())
			base:PivotTo(target)
			if stall then
				npc:PivotTo(target * behindCounter)
			end
		end
		table.insert(
			report,
			string.format(
				"%s %s at %.1f, %.2f, %.1f",
				spot.npc,
				if moved then "moved" else "already",
				target.X,
				target.Y,
				target.Z
			)
		)
	end
	return report
end

return NpcSpots
