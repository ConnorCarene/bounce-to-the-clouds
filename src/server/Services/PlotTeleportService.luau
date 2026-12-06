--[[
	PlotTeleportService: the Plot button. Sends a player home to their own nest plot, carried critter
	and all, so they skip the walk back from the plaza (and the rest of the Home Cloud ride).

	When it works ("safe ground", decided here on the server, never by the button):
	  - standing (or jumping) in a SafeZone that counts for the player (Zones.inSafeZone): the hub
	    ground, and a sky layer's landing ledge, bridge and Home deck. The hub zone only counts while
	    the last floor was the ground, so layer 1's raised pads don't; or
	  - riding a Home Cloud down (the ride is cancelled where it is).
	  Never during a Sky Spring launch, a return-cloud ride, or anywhere on a course.

	The player attribute PlotReady (true/false) is refreshed Config.PlotTeleport.CheckRate times a
	second for the button. A press (the PlotTeleport remote) is checked again on the spot.

	The carried critter is welded to the character, so it arrives with the player; standing on your
	own plot then delivers it (CarryService). The teleport is drop-immune.

	Player attributes (read by the UI and the Studio tests): PlotReady, PlotTeleportCount.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryService = require(script.Parent.CarryService)
local PlotService = require(script.Parent.PlotService)
local SkySpringService = require(script.Parent.SkySpringService)
local Zones = require(script.Parent.Zones)

local PlotTeleportService = {}

-- Height of the last floor each player stood on, for the hub SafeZone's MaxFloorY rule.
local lastFloorY: { [Player]: number } = {}
local cooldownUntil: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}

local toastRemote: RemoteEvent?

local function toast(player: Player, text: string)
	if toastRemote then
		toastRemote:FireClient(player, text)
	end
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function trackFloor(player: Player, root: BasePart)
	local floorY = Zones.floorBelow(player.Character :: Model, root)
	if floorY then
		lastFloorY[player] = floorY
	end
end

-- True if the player may use the Plot button right now.
function PlotTeleportService.canUse(player: Player): boolean
	local root = getRoot(player)
	if not root or not PlotService.getPlot(player) or busy[player] then
		return false
	end
	local kind = SkySpringService.flightKind(player)
	if kind == "ride" then
		return true
	elseif kind ~= nil and kind ~= "preparing" then
		return false
	end
	return Zones.inSafeZone(root.Position, lastFloorY[player])
end

local function teleport(player: Player)
	if busy[player] or (cooldownUntil[player] and os.clock() < cooldownUntil[player]) then
		return
	end
	local root = getRoot(player)
	if root then
		trackFloor(player, root)
	end
	if not PlotTeleportService.canUse(player) then
		toast(player, "Get to safe ground first")
		return
	end
	local plot = PlotService.getPlot(player) :: BasePart
	local target = PlotService.standCFrame(plot)
	busy[player] = true
	cooldownUntil[player] = os.clock() + Config.PlotTeleport.Cooldown

	-- Stop a Home Cloud ride (or a launch still waiting to start) before moving the character, so
	-- the client stops playing it. The drop rule is off from here until after the arrival.
	SkySpringService.cancelFlight(player)
	CarryService.setDropImmune(player, Config.PlotTeleport.DropImmuneSeconds + Config.SkySpring.StreamTimeout)
	if Workspace.StreamingEnabled then
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(target.Position, Config.SkySpring.StreamTimeout)
		end)
		if not ok then
			warn("[PlotTeleport] stream request failed: " .. tostring(err))
		end
	end

	local character = player.Character
	if getRoot(player) and character and PlotService.getPlot(player) == plot then
		CarryService.setDropImmune(player, Config.PlotTeleport.DropImmuneSeconds)
		local current = getRoot(player) :: BasePart
		current.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(target)
		lastFloorY[player] = nil
		player:SetAttribute("PlotTeleportCount", (player:GetAttribute("PlotTeleportCount") or 0) + 1)
		print(
			string.format(
				"[PlotTeleport] %s teleported to plot %s",
				player.Name,
				tostring(plot:GetAttribute("PlotIndex"))
			)
		)
	end
	busy[player] = nil
	player:SetAttribute("PlotReady", PlotTeleportService.canUse(player))
end

function PlotTeleportService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?
	local remote = Instance.new("RemoteEvent")
	remote.Name = "PlotTeleport"
	remote.Parent = remotes
	-- The client only asks; whether it's allowed is checked here, from the character's position.
	remote.OnServerEvent:Connect(function(player)
		task.spawn(teleport, player)
	end)

	for _, player in Players:GetPlayers() do
		player:SetAttribute("PlotTeleportCount", 0)
	end
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("PlotTeleportCount", 0)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastFloorY[player] = nil
		cooldownUntil[player] = nil
		busy[player] = nil
	end)

	local interval = 1 / Config.PlotTeleport.CheckRate
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < interval then
			return
		end
		accumulated = 0
		for _, player in Players:GetPlayers() do
			local root = getRoot(player)
			if root then
				trackFloor(player, root)
			end
			local ready = PlotTeleportService.canUse(player)
			if player:GetAttribute("PlotReady") ~= ready then
				player:SetAttribute("PlotReady", ready)
			end
		end
	end)
end

return PlotTeleportService
