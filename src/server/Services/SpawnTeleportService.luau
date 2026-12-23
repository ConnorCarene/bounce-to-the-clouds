--[[
	SpawnTeleportService: the Spawn button. Sends a player back to the start of the floor they're
	on: layer 1's start pad (Climb00_Start, by the hub) or a sky layer's landing ledge (where the
	Sky Spring sets you down). A retreat for when a course isn't going well.

	When it works (decided here on the server, never by the button):
	  - anywhere on a floor, mid-course and mid-jump included. The floor comes from the character's
	    height: the highest layer whose base, less Config.SpawnTeleport.FloorMargin, is below it. The
	    hub ground counts as layer 1. A layer the player's Bounce hasn't unlocked never counts, so the
	    fall-short cloud under layer 2 can't be used as a shortcut up;
	  - not during a Sky Spring launch, a Home Cloud ride or a return-cloud ride;
	  - not while carrying a critter (so it can't skip the climb's risk). The Drop button
	    (CarryService's DropCritter remote) lets go of a critter on purpose.

	Using it clears the player's course checkpoint (CheckpointService).

	Player attributes (read by the UI and the Studio tests): SpawnReady, SpawnBlocked ("carrying",
	"flight" or nil, so the button can say why), SpawnTeleportCount, SpawnLayer (the floor last sent to).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local CarryService = require(script.Parent.CarryService)
local CheckpointService = require(script.Parent.CheckpointService)
local SkySpringService = require(script.Parent.SkySpringService)
local TeleportHelper = require(script.Parent.TeleportHelper)

local SpawnTeleportService = {}

-- Layer index -> its layout, for the start part's name and folder.
local LAYOUTS = { Layouts.Layer1, Layouts.Layer2, Layouts.Layer3, Layouts.Layer4 }

local cooldownUntil: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
local startCache: { [number]: BasePart } = {}

local toastRemote: RemoteEvent?

local function toast(player: Player, text: string)
	if toastRemote then
		toastRemote:FireClient(player, text)
	end
end

-- The floor (layer index) at height `y`: the highest layer whose base less FloorMargin is below it.
function SpawnTeleportService.floorAt(y: number): number
	local floor = 1
	for index, layer in Config.World.Layers do
		if y >= layer.baseY - Config.SpawnTeleport.FloorMargin then
			floor = math.max(floor, index)
		end
	end
	return floor
end

-- The start part of a layer: layer 1's first climb pad, a sky layer's landing ledge.
function SpawnTeleportService.startPart(layerIndex: number): BasePart?
	local cached = startCache[layerIndex]
	if cached and cached.Parent then
		return cached
	end
	local layout = LAYOUTS[layerIndex]
	local graybox = Workspace:FindFirstChild("Graybox")
	local folder = graybox and layout and graybox:FindFirstChild(layout.folder)
	if not folder then
		return nil
	end
	local name = if layout.landing then layout.landing.name else layout.climb[1].name
	local part = folder:FindFirstChild(name, true)
	if part and part:IsA("BasePart") then
		startCache[layerIndex] = part
		return part
	end
	return nil
end

-- Where a player arrives: the middle of the start part, on top, facing into the course (north).
local function standCFrame(part: BasePart): CFrame
	local top = part.Position.Y + part.Size.Y / 2
	local position = Vector3.new(part.Position.X, top + 3.5, part.Position.Z)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

-- Why the player can't use the button right now, or nil if they can (with the floor to go to).
function SpawnTeleportService.check(player: Player): (string?, number?)
	local root = TeleportHelper.getRoot(player)
	if not root or busy[player] then
		return "busy", nil
	end
	if SkySpringService.flightKind(player) ~= nil then
		return "flight", nil
	end
	if CarryService.isCarrying(player) then
		return "carrying", nil
	end
	local floor = SpawnTeleportService.floorAt(root.Position.Y)
	if floor > SkySpringService.highestLayer(player) then
		return "locked", nil
	end
	if not SpawnTeleportService.startPart(floor) then
		return "missing", nil
	end
	return nil, floor
end

function SpawnTeleportService.canUse(player: Player): boolean
	local reason = SpawnTeleportService.check(player)
	local blocked = if reason == "carrying" or reason == "flight" then reason else nil
	if player:GetAttribute("SpawnBlocked") ~= blocked then
		player:SetAttribute("SpawnBlocked", blocked)
	end
	return reason == nil
end

local REFUSALS = {
	carrying = "Deliver or drop your critter first",
	flight = "Wait until you land",
}

local function teleport(player: Player)
	if busy[player] or (cooldownUntil[player] and os.clock() < cooldownUntil[player]) then
		return
	end
	local reason, floor = SpawnTeleportService.check(player)
	if reason or not floor then
		toast(player, REFUSALS[reason :: string] or "Can't do that right now")
		return
	end
	local part = SpawnTeleportService.startPart(floor) :: BasePart
	busy[player] = true
	cooldownUntil[player] = os.clock() + Config.SpawnTeleport.Cooldown

	local moved = TeleportHelper.moveTo(
		player,
		standCFrame(part),
		Config.SpawnTeleport.DropImmuneSeconds,
		"SpawnTeleport",
		function()
			-- A critter grabbed during the stream wait would ride along: refuse instead.
			return part.Parent ~= nil and not CarryService.isCarrying(player)
		end
	)
	if moved then
		CheckpointService.clear(player)
		player:SetAttribute("SpawnLayer", floor)
		player:SetAttribute("SpawnTeleportCount", (player:GetAttribute("SpawnTeleportCount") or 0) + 1)
		print(string.format("[SpawnTeleport] %s back to the start of layer %d", player.Name, floor))
	end
	busy[player] = nil
	player:SetAttribute("SpawnReady", SpawnTeleportService.canUse(player))
end

function SpawnTeleportService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?
	local remote = Instance.new("RemoteEvent")
	remote.Name = "SpawnTeleport"
	remote.Parent = remotes
	-- The client only asks; whether it's allowed is checked here, from the character's position.
	remote.OnServerEvent:Connect(function(player)
		task.spawn(teleport, player)
	end)

	for _, player in Players:GetPlayers() do
		player:SetAttribute("SpawnTeleportCount", 0)
	end
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("SpawnTeleportCount", 0)
	end)
	Players.PlayerRemoving:Connect(function(player)
		cooldownUntil[player] = nil
		busy[player] = nil
	end)

	TeleportHelper.runCheckLoop("SpawnReady", Config.SpawnTeleport.CheckRate, SpawnTeleportService.canUse)
end

return SpawnTeleportService
