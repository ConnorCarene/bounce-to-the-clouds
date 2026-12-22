--[[
	CheckpointService: course checkpoints (design-plan.md §4 Zones).

	- Standing on a part tagged Checkpoint (a spawn ledge or rest pad; GrayboxBuilder tags them)
	  makes it your checkpoint. The player attribute Checkpoint names it. On a sky island the floor
	  is terrain and props, so a CheckpointVolume over the island stands in: standing anywhere
	  inside one makes its Anchor (the island's landing terrace) your checkpoint.
	- A fall into the layer's catch cloud (the same "fell into it" rule as the drop rule: your last
	  floor was higher than the cloud's top minus Config.Carry.CatchGroundClearance) puts you back on
	  your checkpoint, if it's on that layer. A carried critter still drops first, as the drop rule
	  says; then you're back up on your checkpoint to try again.
	- A checkpoint part with the attribute Sticky (layer 2's Summit rest pad) isn't replaced by an
	  earlier one (attribute Progress) reached by landing on a lower tier, or by the one just before
	  it; layer 2's lift cloud then carries you back up to it (SkySpringService).
	- Your checkpoint clears when you leave the course: standing on the hub ground (a SafeZone that
	  counts for you), dying, or leaving the game. So a walk home, the fast drop's exit, the Plot
	  button and a respawn all clear it.

	Server-side only, checked Config.Checkpoints.CheckRate times a second with the same floor raycast
	CarryService uses.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryService = require(script.Parent.CarryService)
local Zones = require(script.Parent.Zones)

local CheckpointService = {}

local checkpoints: { [Player]: BasePart } = {}
local lastFloorY: { [Player]: number } = {}
local returning: { [Player]: boolean } = {}

local toastRemote: RemoteEvent? = nil

local function toast(player: Player, text: string)
	if toastRemote then
		toastRemote:FireClient(player, text)
	end
end

local function set(player: Player, part: BasePart?)
	checkpoints[player] = part
	player:SetAttribute("Checkpoint", part and part.Name or nil)
end

function CheckpointService.get(player: Player): BasePart?
	return checkpoints[player]
end

function CheckpointService.clear(player: Player)
	set(player, nil)
end

-- Where a player stands on a checkpoint: its middle, on top.
local function standCFrame(part: BasePart, root: BasePart, humanoid: Humanoid): CFrame
	local top = part.Position.Y + part.Size.Y / 2
	local standHeight = humanoid.HipHeight + root.Size.Y / 2
	local position = Vector3.new(part.Position.X, top + standHeight + 0.1, part.Position.Z)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(position, position + look.Unit)
end

local function returnToCheckpoint(player: Player, checkpoint: BasePart)
	returning[player] = true
	if CarryService.isCarrying(player) then
		CarryService.dropCritter(player, "catchcloud")
	end
	task.delay(Config.Checkpoints.ReturnDelay, function()
		returning[player] = nil
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 or not checkpoint.Parent then
			return
		end
		CarryService.setDropImmune(player, Config.Checkpoints.ReturnImmuneSeconds)
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(standCFrame(checkpoint, root, humanoid))
		lastFloorY[player] = checkpoint.Position.Y + checkpoint.Size.Y / 2
		player:SetAttribute("CheckpointReturns", (player:GetAttribute("CheckpointReturns") or 0) + 1)
		print(string.format("[Checkpoint] %s back on %s", player.Name, checkpoint.Name))
		toast(player, "Back to your checkpoint")
	end)
end

-- A Sticky checkpoint (layer 2's Summit rest pad) is kept against an earlier one on its layer
-- (by the part attribute Progress) reached through a checkpoint volume, i.e. by landing on a lower
-- tier after a fall, or against the checkpoint just before it (the Summit's foot, where a fall can
-- land on the spawn ledge itself). Standing on any other earlier checkpoint pad, the hub, the Home
-- deck, dying or leaving still replaces or clears it.
local function outranks(current: BasePart?, new: BasePart, viaVolume: boolean): boolean
	if not current or not current.Parent or current:GetAttribute("Sticky") ~= true then
		return false
	end
	if new:GetAttribute("Layer") ~= current:GetAttribute("Layer") then
		return false
	end
	local have, offered = current:GetAttribute("Progress"), new:GetAttribute("Progress")
	if typeof(have) ~= "number" or typeof(offered) ~= "number" or offered >= have then
		return false
	end
	return viaVolume or offered >= have - 1
end

local function checkPlayer(player: Player)
	if returning[player] then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return
	end
	local position = root.Position
	local previousFloorY = lastFloorY[player]
	local hit = Zones.floorHit(character, root)
	if hit then
		lastFloorY[player] = hit.Position.Y
	end
	-- A Home Cloud ride (or any SkySpringService flight) crosses the layer's catch cloud on its way
	-- down. That isn't a fall: don't drop the critter or put the rider back.
	if player:GetAttribute("InFlight") then
		return
	end

	local checkpoint = checkpoints[player]
	-- Fell into a catch cloud from above (not walking on the ground under it)?
	local catch = Zones.taggedAt("CatchCloud", position)
	if catch and checkpoint then
		local fell = previousFloorY == nil
			or previousFloorY > catch.Position.Y + catch.Size.Y / 2 - Config.Carry.CatchGroundClearance
		if fell and catch:GetAttribute("Layer") == checkpoint:GetAttribute("Layer") then
			returnToCheckpoint(player, checkpoint)
			return
		end
	end

	if hit then
		local part = hit.Instance
		local volume = if CollectionService:HasTag(part, "Checkpoint")
			then nil
			else Zones.taggedAt("CheckpointVolume", position)
		local anchor = volume and volume:FindFirstChild("Anchor") :: ObjectValue?
		if anchor and anchor.Value and anchor.Value:IsA("BasePart") then
			part = anchor.Value
		end
		if CollectionService:HasTag(part, "Checkpoint") then
			if part ~= checkpoint and not outranks(checkpoint, part :: BasePart, volume ~= nil) then
				set(player, part :: BasePart)
			end
		elseif checkpoint and Zones.inSafeZone(position, hit.Position.Y) then
			-- Back on safe ground (the hub, a landing ledge or Home deck): off the course.
			set(player, nil)
		end
	end
end

function CheckpointService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			set(player, nil)
			lastFloorY[player] = nil
			returning[player] = nil
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checkpoints[player] = nil
		lastFloorY[player] = nil
		returning[player] = nil
	end)

	local interval = 1 / Config.Checkpoints.CheckRate
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < interval then
			return
		end
		accumulated = 0
		for _, player in Players:GetPlayers() do
			checkPlayer(player)
		end
	end)
end

return CheckpointService
