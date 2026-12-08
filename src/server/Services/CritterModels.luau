--[[
	CritterModels: puts a copy of every species' model in ReplicatedStorage.CritterModels, so
	clients can draw them (the index's pictures and silhouettes, the catch reveal).

	Where a species' model comes from, first found wins:
	  1. ReplicatedStorage.CritterModels.<name> already there (HuntService shares Puff itself)
	  2. ServerStorage.CritterModels.<name>
	  3. Workspace.CritterShowcase.<name> (the plaza showcase row, where the imported models live)
	The copy is made inert (no tags, so CritterMotion leaves it alone; no collisions, no scripts)
	and stripped of attributes. A species with no model anywhere falls back to Puff on the client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Species = require(ReplicatedStorage.Shared.Species)

local CritterModels = {}

local function findSource(name: string): Model?
	for _, folder in { ServerStorage:FindFirstChild("CritterModels"), workspace:FindFirstChild("CritterShowcase") } do
		local model = folder and folder:FindFirstChild(name)
		if model and model:IsA("Model") then
			return model
		end
	end
	return nil
end

function CritterModels.share()
	local folder = ReplicatedStorage:FindFirstChild("CritterModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CritterModels"
		folder.Parent = ReplicatedStorage
	end
	local shared, missing = {}, {}
	for _, floor in Species.FLOORS do
		for _, info in floor.species do
			if folder:FindFirstChild(info.name) then
				continue
			end
			local source = findSource(info.name)
			if not source then
				table.insert(missing, info.name)
				continue
			end
			local copy = source:Clone()
			CritterRoll.makeInert(copy)
			for key in copy:GetAttributes() do
				copy:SetAttribute(key, nil)
			end
			for _, d in copy:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			-- keep its facing (the imports face -Z), move it out of the way
			copy:PivotTo(CFrame.new(0, -500, 0) * copy:GetPivot().Rotation)
			copy.Parent = folder
			table.insert(shared, info.name)
		end
	end
	if #missing > 0 then
		warn("[CritterModels] no model for " .. table.concat(missing, ", ") .. ": the index shows Puff instead")
	end
	if #shared > 0 then
		print("[CritterModels] shared " .. table.concat(shared, ", "))
	end
end

return CritterModels
