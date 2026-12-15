--[[
	CloudEdgeService: the safety net for the cloud floor outside the hub's ground disc
	(Config.HubGround, built by src/server/Dev/HubGround).

	The invisible wall keeps walkers in, but a fall off an island can still land out on the clouds,
	past the wall. Anyone standing out there (outside the wall, near ground height) for
	RescueDelay seconds is sent back to the plaza. A fall into a catch cloud with a course checkpoint
	is CheckpointService's job and happens first (the move takes them out of reach of this check).
	A carried critter is dropped: landing out on the clouds is a fall.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryService = require(script.Parent.CarryService)
local CheckpointService = require(script.Parent.CheckpointService)
local TeleportHelper = require(script.Parent.TeleportHelper)
local Zones = require(script.Parent.Zones)

local CloudEdgeService = {}

local outsideSince: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
local toastRemote: RemoteEvent?

-- True if `position` is out on the clouds: past the wall, near ground height.
function CloudEdgeService.isOutside(position: Vector3): boolean
	local cfg = Config.HubGround
	local flat = Vector2.new(position.X, position.Z).Magnitude
	return flat > cfg.WallRadius + 1 and position.Y < cfg.RescueBelowY
end

-- Where a rescued player arrives: on the spawn, facing into the plaza (-Z).
local function plazaCFrame(): CFrame
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	local position = if spawn
		then spawn.Position + Vector3.new(0, spawn.Size.Y / 2 + 3.5, 0)
		else Vector3.new(0, 4.5, 0)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

local function rescue(player: Player)
	busy[player] = true
	if CarryService.isCarrying(player) then
		CarryService.dropCritter(player, "cloudedge")
	end
	local moved = TeleportHelper.moveTo(player, plazaCFrame(), 2, "CloudEdge")
	if moved then
		CheckpointService.clear(player)
		player:SetAttribute("CloudEdgeRescues", (player:GetAttribute("CloudEdgeRescues") or 0) + 1)
		print(string.format("[CloudEdge] %s back to the plaza", player.Name))
		if toastRemote then
			toastRemote:FireClient(player, "Back to the plaza")
		end
	end
	outsideSince[player] = nil
	busy[player] = nil
end

local function checkPlayer(player: Player, now: number)
	if busy[player] then
		return
	end
	local root = TeleportHelper.getRoot(player)
	local character = player.Character
	if not root or not character then
		outsideSince[player] = nil
		return
	end
	-- Standing (not mid-fall) out on the clouds? The lake's hop clouds and mound (tag LakePlay) are
	-- meant to be stood on, out past the wall.
	local hit = CloudEdgeService.isOutside(root.Position) and Zones.floorHit(character, root)
	if not hit or CollectionService:HasTag(hit.Instance, "LakePlay") then
		outsideSince[player] = nil
		return
	end
	local since = outsideSince[player]
	if not since then
		outsideSince[player] = now
	elseif now - since >= Config.HubGround.RescueDelay then
		task.spawn(rescue, player)
	end
end

function CloudEdgeService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?
	Players.PlayerRemoving:Connect(function(player)
		outsideSince[player] = nil
		busy[player] = nil
	end)

	local interval = 1 / Config.HubGround.CheckRate
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < interval then
			return
		end
		accumulated = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			checkPlayer(player, now)
		end
	end)
end

return CloudEdgeService
