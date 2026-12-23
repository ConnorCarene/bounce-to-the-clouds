--[[
	SurveyFixes: single things the survey of 2026-12-23 found in the wrong place, moved by hand.

	The floor builders scatter scenery with a fixed random seed, so steering one tree away inside them
	would move every tree after it. Each builder calls this for its floor at the end instead. Something
	is only moved while it still stands where the fault was, so a second run changes nothing:
		require(game.ServerScriptService.Server.Dev.SurveyFixes).run(4)
	Faults that follow a rule belong in MapTidy. Studio-only developer tool (Edit mode).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layouts = require(ReplicatedStorage.Shared.Layouts)

local SurveyFixes = {}

type Move = { name: string, from: Vector3, to: Vector3 }

local MOVES: { [number]: { Move } } = {
	[1] = {
		-- The Windmill orchard's corner tree stood where the third Farm tour cloud sets you down: now on
		-- the orchard's south side.
		{ name = "Tree", from = Vector3.new(345, 300, -1527), to = Vector3.new(399, 300, -1545) },
		-- A tree on the little island off Daisy stood in the way of its bounce cloud (fourth of the Floating
		-- islands): off the cloud's middle, you hit the trunk.
		{ name = "Tree", from = Vector3.new(-338.4, 143.9, -577), to = Vector3.new(-342.4, 142, -573.8) },
	},
	[3] = {
		-- An umbrella tree grew in the middle of the lake path: now beside it.
		{ name = "UmbrellaTree", from = Vector3.new(-82.5, 2048, -144.5), to = Vector3.new(-88.5, 2048, -136.5) },
	},
	[4] = {
		-- A bolt tree stood in the middle of the path round the kettle: now on its east side.
		{ name = "Boltwood", from = Vector3.new(-22.6, 3072, -91.8), to = Vector3.new(-11, 3072, -91) },
	},
}

-- Returns how many things it moved.
function SurveyFixes.run(layer: number): number
	local layout = (Layouts :: any)["Layer" .. layer]
	local floor = (Workspace :: any).SkyIslands[layout.folder]
	local moved = 0
	for _, move in MOVES[layer] or {} do
		for _, thing in floor:GetDescendants() do
			if thing:IsA("Model") and thing.Name == move.name then
				local pivot = thing:GetPivot()
				if (pivot.Position - move.from).Magnitude < 1 then
					thing:PivotTo(pivot + (move.to - move.from))
					moved += 1
					break
				end
			end
		end
	end
	return moved
end

return SurveyFixes
