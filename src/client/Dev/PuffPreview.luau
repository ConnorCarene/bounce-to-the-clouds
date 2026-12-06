--[[
	PuffPreview (Studio only): if Workspace has the PuffSizePreview lineup, spread the Puffs out
	and tag them "Critter" so CritterMotion makes them wander and bob. Delete the
	PuffSizePreview folder to turn this off.
]]

local PuffPreview = {}

local ORDER = { "Tiny", "Small", "Big", "Huge", "Giant" }
local SPACING = 10 -- studs between homes, so their wander areas don't overlap much

function PuffPreview.start()
	local folder = workspace:WaitForChild("PuffSizePreview", 5)
	if not folder then
		return
	end
	local big = folder:WaitForChild("Puff_Big", 5)
	local origin = big and big:GetPivot() or CFrame.new()
	for i, name in ORDER do
		local model = folder:WaitForChild("Puff_" .. name, 5)
		if model and model:IsA("Model") then
			local x = origin.X - (i - 3) * SPACING
			model:PivotTo(origin.Rotation + Vector3.new(x, origin.Y, origin.Z))
			model:AddTag("Critter")
		end
	end
end

return PuffPreview
