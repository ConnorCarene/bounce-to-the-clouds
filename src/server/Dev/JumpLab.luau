--[[
	JumpLab: a Studio-only test course for measuring how far the default character can jump.

	It builds Workspace.JumpLab, a set of lanes. Each lane is a run-up pad followed by a gap and a
	6x6 landing pad, which may sit higher (up-step) or lower (drop-down) than the run-up pad.
	Every landing pad carries attributes the client harness (Client.Dev.JumpTrials) reads:
	Kind ("flat" | "up" | "down" | "grace"), Gap (studs, edge to edge), Rise (studs), EdgeX, Top.

	The lab is only built during a play session, so it never ends up saved in the place.
	See docs/jump-measurements.md for how to run it.
]]

local Workspace = game:GetService("Workspace")

local JumpLab = {}

-- Lab position: above the baseplate, away from the spawn, inside the default streaming radius.
local ORIGIN_X = 100
local TOP_Y = 100
local LANE_SPACING = 8
local RUNUP_LENGTH = 24
local PAD_SIZE = 6
local PAD_THICKNESS = 2

local function range(first, last, step)
	local values = {}
	local value = first
	while value <= last + 1e-6 do
		table.insert(values, value)
		value += step
	end
	return values
end

-- The lanes to build: { kind, rise, gaps }.
JumpLab.Spec = {
	{ kind = "flat", rise = 0, gaps = range(6, 14, 0.5) },
	{ kind = "up", rise = 2, gaps = range(5, 10, 0.5) },
	{ kind = "up", rise = 4, gaps = range(4, 9, 0.5) },
	{ kind = "up", rise = 5, gaps = range(3, 9, 0.5) },
	{ kind = "up", rise = 6, gaps = range(0, 8, 0.5) },
	{ kind = "up", rise = 7, gaps = range(0, 6, 0.5) },
	{ kind = "down", rise = -5, gaps = range(7, 15, 0.5) },
	{ kind = "down", rise = -10, gaps = range(8, 15, 0.5) },
	{ kind = "grace", rise = 0, gaps = { 0 } },
}

local function makePart(name, size, position, color, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function JumpLab.destroy()
	local existing = Workspace:FindFirstChild("JumpLab")
	if existing then
		existing:Destroy()
	end
end

-- Builds the lab and returns the folder. Safe to call twice: it rebuilds from scratch.
function JumpLab.build()
	JumpLab.destroy()

	local folder = Instance.new("Folder")
	folder.Name = "JumpLab"

	local edgeX = ORIGIN_X + RUNUP_LENGTH
	local laneCount = 0
	for _, group in JumpLab.Spec do
		laneCount += #group.gaps
	end
	local z = -(laneCount - 1) * LANE_SPACING / 2

	for _, group in JumpLab.Spec do
		for _, gap in group.gaps do
			local lane = Instance.new("Model")
			lane.Name = string.format("%s_%+d_%.1f", group.kind, group.rise, gap)

			makePart(
				"RunUp",
				Vector3.new(RUNUP_LENGTH, PAD_THICKNESS, PAD_SIZE),
				Vector3.new(ORIGIN_X + RUNUP_LENGTH / 2, TOP_Y - PAD_THICKNESS / 2, z),
				Color3.fromRGB(163, 162, 165),
				lane
			)

			if group.kind ~= "grace" then
				local landTop = TOP_Y + group.rise
				local landing = makePart(
					"Landing",
					Vector3.new(PAD_SIZE, PAD_THICKNESS, PAD_SIZE),
					Vector3.new(edgeX + gap + PAD_SIZE / 2, landTop - PAD_THICKNESS / 2, z),
					Color3.fromRGB(120, 200, 120),
					lane
				)
				landing:SetAttribute("Top", landTop)
			end

			lane:SetAttribute("Kind", group.kind)
			lane:SetAttribute("Gap", gap)
			lane:SetAttribute("Rise", group.rise)
			lane:SetAttribute("EdgeX", edgeX)
			lane:SetAttribute("RunUpTop", TOP_Y)
			lane:SetAttribute("Z", z)
			lane.Parent = folder

			z += LANE_SPACING
		end
	end

	folder.Parent = Workspace
	return folder
end

return JumpLab
