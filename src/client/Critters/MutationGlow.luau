--!strict
--[[
	MutationGlow: pulses the Neon outline and light of glowing mutations (Galaxy), on every
	species. CritterRoll.applyMutation tags the model (CritterRoll.GLOW_TAG) and stores its
	colours in the GlowBright / GlowDim attributes; this runs one loop for all of them, each on
	its own phase so a pen full of Galaxies doesn't breathe in sync.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)

local MutationGlow = {}

local PERIOD = 2.6 -- seconds per glow breath

type Tracked = {
	outlines: { BasePart },
	lights: { PointLight },
	bright: Color3,
	dim: Color3,
	phase: number,
}

function MutationGlow.start()
	local tracked: { [Instance]: Tracked } = {}

	local function track(model: Instance)
		local bright = model:GetAttribute("GlowBright")
		local dim = model:GetAttribute("GlowDim")
		if typeof(bright) ~= "Color3" or typeof(dim) ~= "Color3" then
			return
		end
		local info: Tracked = { outlines = {}, lights = {}, bright = bright, dim = dim, phase = math.random() * PERIOD }
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon and string.find(d.Name, "Outline") then
				table.insert(info.outlines, d)
			elseif d:IsA("PointLight") and d.Name == "MutationGlow" then
				table.insert(info.lights, d)
			end
		end
		tracked[model] = info
	end

	for _, m in CollectionService:GetTagged(CritterRoll.GLOW_TAG) do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal(CritterRoll.GLOW_TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(CritterRoll.GLOW_TAG):Connect(function(m)
		tracked[m] = nil
	end)

	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for _, info in tracked do
			local a = 0.5 + 0.5 * math.sin((t + info.phase) * (2 * math.pi / PERIOD))
			local c = info.dim:Lerp(info.bright, a)
			for _, p in info.outlines do
				p.Color = c
			end
			for _, light in info.lights do
				light.Brightness = 0.3 + 0.9 * a
			end
		end
	end)
end

return MutationGlow
