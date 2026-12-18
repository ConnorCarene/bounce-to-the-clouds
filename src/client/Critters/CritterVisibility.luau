--[[
	CritterVisibility: the Settings switches "Hide others' critters" and "Hide my critters"
	(SettingsConfig HideOthersCritters, HideMyCritters).

	Hides, on this device only:
	  - pen critters (tagged "Critter", with the OwnerUserId attribute PenService sets), and
	  - carried critters (the "CarriedCritter" on a character), each by whose it is.

	A hidden critter's parts go fully transparent and stop colliding and blocking the camera; its
	nameplates, sparkles and Pet prompt switch off. Everything goes back as it was when the switch
	is turned off. The catch reveal (CatchReveal) builds its own critter, so your catch still
	plays even with "Hide my critters" on. Wild critters (still hiding as clouds) are never hidden.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local CritterFace = require(script.Parent.CritterFace)

local CritterVisibility = {}

local TAG = "Critter"
local CARRIED = "CarriedCritter"

local player = Players.LocalPlayer

type Saved = { [Instance]: { [string]: any } }

-- model -> what it looked like before it was hidden, and its DescendantAdded hook
local hidden: { [Instance]: { saved: Saved, added: RBXScriptConnection } } = {}

local function ownerOf(model: Instance): number?
	if model.Name == CARRIED then
		local owner = Players:GetPlayerFromCharacter(model.Parent)
		return owner and owner.UserId
	end
	local id = model:GetAttribute("OwnerUserId")
	return if typeof(id) == "number" then id else nil
end

local function shouldHide(model: Instance): boolean
	local owner = ownerOf(model)
	if owner == nil then
		return false
	end
	if owner == player.UserId then
		return SettingsConfig.isOn(player, "HideMyCritters")
	end
	return SettingsConfig.isOn(player, "HideOthersCritters")
end

local function hideOne(saved: Saved, d: Instance)
	if saved[d] then
		return
	end
	if d:IsA("BasePart") and CritterFace.isFacePart(d.Name) then
		-- CritterFace swaps these as the critter blinks and naps; it keeps them hidden while the
		-- model has HiddenBySettings, and show() puts its face back
		saved[d] = { CanCollide = d.CanCollide, CanQuery = d.CanQuery }
		d.Transparency = 1
		d.CanCollide = false
		d.CanQuery = false
	elseif d:IsA("BasePart") then
		saved[d] = { Transparency = d.Transparency, CanCollide = d.CanCollide, CanQuery = d.CanQuery }
		d.Transparency = 1
		d.CanCollide = false
		d.CanQuery = false
	elseif d:IsA("Decal") then
		saved[d] = { Transparency = d.Transparency }
		d.Transparency = 1
	elseif
		d:IsA("BillboardGui")
		or d:IsA("ProximityPrompt")
		or d:IsA("Sparkles")
		or d:IsA("ParticleEmitter")
		or d:IsA("Highlight")
		or d:IsA("Light")
	then
		saved[d] = { Enabled = (d :: any).Enabled }
		(d :: any).Enabled = false
	end
end

local function hide(model: Instance)
	if hidden[model] then
		return
	end
	local saved: Saved = {}
	model:SetAttribute("HiddenBySettings", true)
	hideOne(saved, model)
	for _, d in model:GetDescendants() do
		hideOne(saved, d)
	end
	-- parts that stream in later, and the Pet prompt CritterMotion adds
	local added = model.DescendantAdded:Connect(function(d)
		task.defer(hideOne, saved, d)
	end)
	hidden[model] = { saved = saved, added = added }
end

local function show(model: Instance)
	local entry = hidden[model]
	if not entry then
		return
	end
	hidden[model] = nil
	entry.added:Disconnect()
	for d, props in entry.saved do
		if d.Parent then
			for k, v in props do
				(d :: any)[k] = v
			end
		end
	end
	model:SetAttribute("HiddenBySettings", nil)
	if model:IsA("Model") then
		CritterFace.set(model, model:GetAttribute("Face") or "Happy")
	end
end

local function apply(model: Instance)
	if not model.Parent then
		return
	end
	if shouldHide(model) then
		hide(model)
	else
		show(model)
	end
end

-- Every critter this module looks after that's in the game now.
local function each(fn: (Instance) -> ())
	for _, model in CollectionService:GetTagged(TAG) do
		if model:GetAttribute("OwnerUserId") ~= nil then
			fn(model)
		end
	end
	for _, other in Players:GetPlayers() do
		local carried = other.Character and other.Character:FindFirstChild(CARRIED)
		if carried then
			fn(carried)
		end
	end
end

local function watchCharacter(character: Model)
	character.ChildAdded:Connect(function(child)
		if child.Name == CARRIED then
			-- let the server finish building it (parts, welds, nameplate) first
			task.defer(apply, child)
		end
	end)
	local carried = character:FindFirstChild(CARRIED)
	if carried then
		apply(carried)
	end
end

local function watchPlayer(other: Player)
	if other.Character then
		watchCharacter(other.Character)
	end
	other.CharacterAdded:Connect(watchCharacter)
end

-- Hides or shows this player's carried critter again from scratch (CatchReveal changes its look
-- for the reveal, then puts it back).
function CritterVisibility.refreshCarried()
	local carried = player.Character and player.Character:FindFirstChild(CARRIED)
	if carried then
		show(carried)
		apply(carried)
	end
end

function CritterVisibility.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
		task.defer(apply, model)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
		local entry = hidden[model]
		if entry then
			entry.added:Disconnect()
			hidden[model] = nil
		end
	end)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	for _, key in { "HideOthersCritters", "HideMyCritters" } do
		player:GetAttributeChangedSignal("Setting_" .. key):Connect(function()
			each(apply)
		end)
	end
	each(apply)

	-- forget models that left the game
	task.spawn(function()
		while true do
			task.wait(10)
			for model, entry in hidden do
				if not model:IsDescendantOf(game) then
					entry.added:Disconnect()
					hidden[model] = nil
				end
			end
		end
	end)
end

return CritterVisibility
