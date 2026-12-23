--[[
	StormGlow: the storm clouds round layer 4 (models tagged StormCloud) light up softly from inside now
	and then, on each player's own device. Slow and faint on purpose (Config.StormGlow): bright flashes
	aren't safe for everyone, and players who asked their device for less motion get none.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cfg = require(ReplicatedStorage.Shared.Config).StormGlow

local StormGlow = {}

local WITHIN = 700 -- studs from the camera

type Cloud = { parts: { BasePart }, colors: { Color3 }, wait: number, glowing: number }

local clouds: { [Model]: Cloud } = {}
local rng = Random.new()

local function add(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local cloud: Cloud = {
		parts = {},
		colors = {},
		wait = rng:NextNumber(0, Cfg.Every.Max),
		glowing = -1,
	}
	local function take(part: Instance)
		if part:IsA("BasePart") then
			table.insert(cloud.parts, part)
			table.insert(cloud.colors, part.Color)
		end
	end
	for _, part in instance:GetChildren() do
		take(part)
	end
	instance.ChildAdded:Connect(take)
	clouds[instance] = cloud
end

function StormGlow.start()
	for _, model in CollectionService:GetTagged("StormCloud") do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal("StormCloud"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("StormCloud"):Connect(function(model)
		clouds[model :: Model] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		if next(clouds) == nil then
			return
		end
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for _, cloud in clouds do
			if cloud.glowing >= 0 then
				cloud.glowing += dt
				local t = math.min(cloud.glowing / Cfg.Takes, 1)
				local glow = Cfg.Strength * math.sin(math.pi * t) ^ 2
				for i, part in cloud.parts do
					part.Color = cloud.colors[i]:Lerp(Cfg.Color, glow)
				end
				if t >= 1 then
					cloud.glowing = -1
				end
				continue
			end
			cloud.wait -= dt
			if cloud.wait <= 0 then
				cloud.wait = rng:NextNumber(Cfg.Every.Min, Cfg.Every.Max)
				local first = cloud.parts[1]
				if first and not GuiService.ReducedMotionEnabled and (first.Position - eye).Magnitude < WITHIN then
					cloud.glowing = 0
				end
			end
		end
	end)
end

return StormGlow
