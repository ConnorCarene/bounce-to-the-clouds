--[[
	GoldenFeathers: draws the hidden golden feathers (parts tagged GoldenFeather) on this player's
	device. Ones the player has found (attribute GoldenFeathers) are hidden, the rest turn and bob near
	the camera. Finding one (Remotes.GoldenFeatherFound, FeatherService) plays a chime and says how
	many of the floor's are left.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)
local Toast = require(script.Parent.Parent.Ui.Toast)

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

	local chime = Instance.new("Sound")
	chime.Name = "GoldenFeather"
	chime.SoundId = TrainingConfig.Sounds.Perfect.Id
	chime.Volume = TrainingConfig.Sounds.Perfect.Volume
	chime.Parent = SoundService
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GoldenFeatherFound") :: RemoteEvent
	remote.OnClientEvent:Connect(function(floor: string, count: number, total: number, bonus: number)
		chime:Play()
		if bonus > 0 then
			Toast.show(string.format("All %d golden feathers on %s! +%d Feathers", total, floor, bonus))
		else
			Toast.show(string.format("Golden feather! %d of %d on %s", count, total, floor))
		end
	end)
end

return GoldenFeathers
