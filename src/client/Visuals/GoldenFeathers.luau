--[[
	GoldenFeathers: draws the hidden golden feathers (parts tagged GoldenFeather) on this player's
	device. Ones the player has found (attribute GoldenFeathers) are hidden, the rest turn and bob near
	the camera. Finding one (Remotes.GoldenFeatherFound, FeatherService) plays FeatherCutscene.

	Studio: set the player attribute DevFeatherPreview on your own player in the client view to play it
	without finding one: "5" (the fifth of 12) or "set" (the last one). Jump first for the short version.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local FeatherCutscene = require(script.Parent.FeatherCutscene)

local GoldenFeathers = {}

local ANIMATE_RANGE = 250
local SPIN = 1.6 -- radians a second
local BOB = 0.5 -- studs

function GoldenFeathers.start()
	local player = Players.LocalPlayer
	local shown: { [Model]: { base: CFrame, hidden: boolean } } = {}
	local found: { [string]: boolean } = {}

	local function setHidden(model: Model, hidden: boolean)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and not CollectionService:HasTag(d, "GoldenFeather") then
				d.LocalTransparencyModifier = if hidden then 1 else 0
			elseif d:IsA("ParticleEmitter") then
				d.Enabled = not hidden
			end
		end
	end
	local function refresh(model: Model)
		local entry = shown[model]
		local core = model.PrimaryPart
		if entry and core then
			entry.hidden = found[core:GetAttribute("FeatherId")] == true
			setHidden(model, entry.hidden)
		end
	end
	local function add(core: Instance)
		local model = core.Parent
		if model and model:IsA("Model") then
			shown[model] = { base = model:GetPivot(), hidden = false }
			refresh(model)
		end
	end
	local function readFound()
		table.clear(found)
		for _, id in string.split(player:GetAttribute("GoldenFeathers") or "", ",") do
			found[id] = true
		end
		for model in shown do
			refresh(model)
		end
	end

	readFound()
	player:GetAttributeChangedSignal("GoldenFeathers"):Connect(readFound)
	for _, core in CollectionService:GetTagged("GoldenFeather") do
		add(core)
	end
	CollectionService:GetInstanceAddedSignal("GoldenFeather"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("GoldenFeather"):Connect(function()
		for model in shown do
			if not model:IsDescendantOf(Workspace) then
				shown[model] = nil
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye, now = camera.CFrame.Position, os.clock()
		for model, entry in shown do
			if not entry.hidden and (entry.base.Position - eye).Magnitude < ANIMATE_RANGE then
				local bob = Vector3.new(0, math.sin(now * 2 + entry.base.X) * BOB, 0)
				model:PivotTo((entry.base + bob) * CFrame.Angles(0, now * SPIN, 0))
			end
		end
	end)

	local function modelOf(id: string): Model?
		for model in shown do
			if model.PrimaryPart and model.PrimaryPart:GetAttribute("FeatherId") == id then
				return model
			end
		end
		return nil
	end
	task.spawn(FeatherCutscene.preload)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GoldenFeatherFound") :: RemoteEvent
	remote.OnClientEvent:Connect(function(id: string, floor: string, count: number, total: number, bonus: number)
		FeatherCutscene.play({ model = modelOf(id), floor = floor, count = count, total = total, bonus = bonus })
	end)

	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DevFeatherPreview"):Connect(function()
			local text = player:GetAttribute("DevFeatherPreview")
			if type(text) ~= "string" or text == "" then
				return
			end
			player:SetAttribute("DevFeatherPreview", nil)
			local set = text == "set"
			FeatherCutscene.play({
				model = (next(shown)),
				floor = "Meadow Hills",
				count = if set then 12 else math.clamp(tonumber(text) or 5, 1, 12),
				total = 12,
				bonus = if set then Config.GoldenFeathers.SetReward else 0,
				preview = true,
			})
		end)
	end
end

return GoldenFeathers
