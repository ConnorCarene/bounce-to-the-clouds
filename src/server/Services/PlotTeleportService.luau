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

local Config = require(ReplicatedStorage.Shared.Config)
local PlotService = require(script.Parent.PlotService)
local SkySpringService = require(script.Parent.SkySpringService)
local TeleportHelper = require(script.Parent.TeleportHelper)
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

local getRoot = TeleportHelper.getRoot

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

	local moved = TeleportHelper.moveTo(
		player,
		target,
		Config.PlotTeleport.DropImmuneSeconds,
		"PlotTeleport",
		function()
			return PlotService.getPlot(player) == plot
		end
	)
	if moved then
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

	TeleportHelper.runCheckLoop("PlotReady", Config.PlotTeleport.CheckRate, PlotTeleportService.canUse, trackFloor)
end

return PlotTeleportService
