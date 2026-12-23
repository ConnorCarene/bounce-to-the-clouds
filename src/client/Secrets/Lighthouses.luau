--[[
	Lighthouses: lights the lamps (tag Lighthouse) this player has climbed to, on their own device: a
	glowing lamp and two slow beams that show from across the floor. The others stay dark.
	Also says so when a secret of any kind is found (Remotes.SecretFound).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local Toast = require(script.Parent.Parent.Ui.Toast)
local UiKit = require(script.Parent.Parent.Ui.UiKit)
local Chime = require(script.Parent.Chime)
local Found = require(script.Parent.Found)

local Lighthouses = {}

local GLOW = Color3.fromRGB(255, 226, 130)
local BEAM_LENGTH = 90
local RANGE = 1200
local SPIN = 0.35 -- radians a second

local beams: { [BasePart]: Model } = {}

local function light(lamp: BasePart)
	lamp.Material = Enum.Material.Neon
	lamp.Color = GLOW
	if beams[lamp] then
		return
	end
	local glow = Instance.new("PointLight")
	glow.Color = GLOW
	glow.Range = 40
	glow.Brightness = 1.5
	glow.Parent = lamp
	local model = Instance.new("Model")
	model.Name = "LighthouseBeams"
	for _, side in { -1, 1 } do
		-- Three overlapping lengths, so it fades with distance.
		for i = 1, 3 do
			local length = BEAM_LENGTH * i / 3
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = GLOW
			p.Transparency = 0.86
			p.Size = Vector3.new(1.2 + i * 0.7, 1.2 + i * 0.7, length)
			p.CFrame = CFrame.new(0, 0, side * (length / 2 + 1.6))
			p.Parent = model
		end
	end
	model.WorldPivot = CFrame.identity
	model:PivotTo(CFrame.new(lamp.Position))
	model.Parent = Workspace
	beams[lamp] = model
end

local function refresh(lamp: Instance)
	local id = lamp:GetAttribute("SecretId")
	if lamp:IsA("BasePart") and type(id) == "string" and Found.has(id) then
		light(lamp)
	end
end

local function announce(id: string, found: number, total: number, feathers: number)
	Chime.fanfare()
	local layer, kind = string.match(id, "^L(%d+)_(%a+)$")
	local floor = SecretsConfig.floor(tonumber(layer) or 0)
	local what = "Secret found"
	if kind == "Light" and floor then
		what = floor.light.title .. " is lit"
	elseif kind == "Song" then
		what = "You played the stones' song"
	end
	if found == total then
		what = "Every secret found"
	end
	Toast.show(string.format("%s! %d of %d secrets, +%d Feathers", what, found, total, feathers))
end

function Lighthouses.start()
	Found.watch("Lighthouse", refresh)
	CollectionService:GetInstanceRemovedSignal("Lighthouse"):Connect(function(lamp)
		local model = beams[lamp :: any]
		if model then
			model:Destroy()
			beams[lamp :: any] = nil
		end
	end)
	Found.onChange(function()
		for _, lamp in CollectionService:GetTagged("Lighthouse") do
			refresh(lamp)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		-- With reduced motion the beams stand still.
		local angle = if UiKit.reducedMotion() then 0 else os.clock() * SPIN
		for lamp, model in beams do
			if (lamp.Position - camera.CFrame.Position).Magnitude < RANGE then
				model:PivotTo(CFrame.new(lamp.Position) * CFrame.Angles(0, angle, 0))
			end
		end
	end)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SecretFound") :: RemoteEvent
	remote.OnClientEvent:Connect(announce)
end

return Lighthouses
