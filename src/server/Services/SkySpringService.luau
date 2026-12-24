--[[
	SkySpringService: Bounce, Sky Spring launches and Home Cloud rides (design-plan.md §4 "How the gate
	works" and "Ways down", v0.4).

	- Bounce: a per-player number (attribute Bounce, leaderstat Bounce), saved as data.bounce
	  (PlayerData), along with the highest layer landed on (data.highestLayerReached, attribute
	  HighestLayerReached). No training yet. In Studio, the DevSetBounce remote sets it (for tests
	  and trying things out).
	- Launch: standing on a SkySpring pad starts one. The server decides the outcome:
	    Bounce >= the layer's threshold -> "landed": the flight ends exactly on the layer's landing
	      ledge. Capped: more Bounce never goes higher or farther.
	    below it -> "short": the flight peaks short of the ledge by an amount set by Bounce/threshold
	      (Config.SkySpring.Shortfall*), then settles onto the fall-short cloud below, which rides
	      you home.
	  You can't launch while carrying a critter (a choice for the developer; design-plan.md doesn't
	  say). The pad shows "Drop off your critter first".
	- Flight: the server streams the destination in for the player, then sends the flight (start,
	  peak, target, duration) to the client, which plays it as a scripted arc (SkyFlight). The
	  player's own device moves their character, so the server can't move it smoothly itself.
	- Checks: during a flight the server checks the character never goes above the flight's peak.
	  At the end (when the client reports, or ArrivalGrace after the flight should have ended) it
	  checks the character is within ArrivalTolerance of the target. Otherwise the flight is
	  "rejected" and the player goes back to the plaza. Outside flights and rides, a player more than
	  HeightCeiling above their highest unlocked layer is sent back too (the anti-exploit height
	  ceiling, design-plan.md §8). Flights and rides are whitelisted from that check.
	- Home Cloud: standing on one plays a ride down to the plaza (HomeRideSeconds). A carried critter
	  stays carried: the ride is drop-immune.

	Player attributes (read by the UI and the Studio tests): Bounce, InFlight, LaunchCount,
	LaunchOutcome ("landed" / "short" / "rejected"), RideCount, LastRejectReason, LastFlightTarget.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryService = require(script.Parent.CarryService)
local CheckpointService = require(script.Parent.CheckpointService)
local PlayerData = require(script.Parent.PlayerData)
local QuestEvents = require(script.Parent.QuestEvents)

local SkySpringService = {}

type Flight = {
	kind: string, -- "launch" or "ride"
	outcome: string?, -- "landed" / "short" for launches
	layer: number?, -- for launches: the layer of the pad
	start: Vector3,
	peak: number,
	target: Vector3,
	duration: number,
	startedAt: number,
	maxY: number,
	cloud: BasePart?, -- for "short": the fall-short cloud it lands on
	reportedAt: number?, -- when the client said the flight ended
	column: Vector3?, -- for "launch": the column of open sky it leans into (x and z)
	approach: Vector3?, -- for "return": the point beside the landing ledge it rises past
}

local flights: { [Player]: Flight | boolean } = {} -- true while a launch is being prepared
local cooldownUntil: { [Player]: number } = {}
local carryWarnedAt: { [Player]: number } = {}

local remote: RemoteEvent
local toastRemote: RemoteEvent?

local function getRoot(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function standHeight(player: Player): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = getRoot(player)
	if humanoid and root then
		return humanoid.HipHeight + root.Size.Y / 2
	end
	return 3
end

local function toast(player: Player, text: string)
	if toastRemote then
		toastRemote:FireClient(player, text)
	end
end

local function leaderstats(player: Player): Folder
	local folder = player:FindFirstChild("leaderstats") :: Folder?
	if not folder then
		local created = Instance.new("Folder")
		created.Name = "leaderstats"
		created.Parent = player
		folder = created
	end
	return folder :: Folder
end

function SkySpringService.getBounce(player: Player): number
	return player:GetAttribute("Bounce") or 0
end

function SkySpringService.setBounce(player: Player, value: number)
	value = math.max(0, math.floor(value))
	player:SetAttribute("Bounce", value)
	local data = PlayerData.get(player)
	if data then
		data.bounce = value
	end
	local stat = leaderstats(player):FindFirstChild("Bounce") :: IntValue?
	if stat then
		stat.Value = value
	end
end

-- The highest layer this player's Bounce unlocks.
function SkySpringService.highestLayer(player: Player): number
	local bounce = SkySpringService.getBounce(player)
	local highest = 1
	for index, layer in Config.World.Layers do
		if bounce >= (layer.bounce or 0) then
			highest = math.max(highest, index)
		end
	end
	return highest
end

-- How far short of the ledge a launch peaks (studs, at the feet), or 0 if it makes it.
function SkySpringService.shortfall(bounce: number, threshold: number): number
	if bounce >= threshold then
		return 0
	end
	local settings = Config.SkySpring
	local ratio = math.clamp(math.log10(1 + bounce) / math.log10(1 + threshold), 0, 1)
	return settings.ShortfallMin + (settings.ShortfallMax - settings.ShortfallMin) * (1 - ratio)
end

local function findTagged(tag: string, layerIndex: number, predicate: ((BasePart) -> boolean)?): BasePart?
	for _, instance in CollectionService:GetTagged(tag) do
		if
			instance:IsA("BasePart")
			and instance:GetAttribute("Layer") == layerIndex
			and (predicate == nil or predicate(instance))
		then
			return instance
		end
	end
	return nil
end

local function topOf(part: BasePart): number
	return part.Position.Y + part.Size.Y / 2
end

-- True if the root is standing on (or just above) the top of `part`, inside its footprint.
local function standingOn(part: BasePart, position: Vector3): boolean
	local localPoint = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	local above = localPoint.Y - half.Y
	return math.abs(localPoint.X) <= half.X
		and math.abs(localPoint.Z) <= half.Z
		and above >= 0
		and above <= Config.SkySpring.PadHeight
end

local function plazaArrival(player: Player): Vector3
	return Config.SkySpring.HomeArrival + Vector3.new(0, Config.World.Layers[1].baseY + standHeight(player), 0)
end

local function endFlight(player: Player)
	flights[player] = nil
	cooldownUntil[player] = os.clock() + Config.SkySpring.Cooldown
	player:SetAttribute("InFlight", nil)
end

-- Sends the player back to the plaza: a rejected flight, or the height ceiling.
local function reject(player: Player, reason: string)
	local flight = flights[player]
	local wasLaunch = typeof(flight) == "table" and flight.kind == "launch"
	endFlight(player)
	player:SetAttribute("LastRejectReason", reason)
	player:SetAttribute("RejectCount", (player:GetAttribute("RejectCount") or 0) + 1)
	if wasLaunch then
		player:SetAttribute("LaunchOutcome", "rejected")
		player:SetAttribute("LaunchCount", (player:GetAttribute("LaunchCount") or 0) + 1)
	end
	warn(string.format("[SkySpring] %s rejected (%s)", player.Name, reason))
	remote:FireClient(player, "cancel")
	CarryService.setDropImmune(player, 1)
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(plazaArrival(player)))
	end
end

-- The kind of flight the player is in: "launch", "ride" or "return", "preparing" while a launch or
-- ride waits for streaming, or nil.
function SkySpringService.flightKind(player: Player): string?
	local flight = flights[player]
	if flight == true then
		return "preparing"
	end
	return flight and flight.kind or nil
end

-- Ends the player's flight where it is (the Plot button, mid-ride). The caller moves them.
function SkySpringService.cancelFlight(player: Player)
	if flights[player] then
		endFlight(player)
		remote:FireClient(player, "cancel")
	end
end

-- Tells the player's device to put its character at `target` too. The character is physically
-- owned by the device, and after a cancelled ride its own copy can carry on falling where it was,
-- so a server-side PivotTo alone isn't enough (TeleportHelper calls this with every teleport).
function SkySpringService.placeClient(player: Player, target: CFrame)
	remote:FireClient(player, "place", { target = target })
end

local function startFlight(player: Player, flight: Flight)
	flights[player] = flight
	player:SetAttribute("InFlight", flight.kind)
	player:SetAttribute("LastFlightTarget", flight.target)
	CarryService.setDropImmune(player, flight.duration + Config.SkySpring.ArrivalGrace + 1)
	remote:FireClient(player, "fly", {
		kind = flight.kind,
		start = flight.start,
		peak = flight.peak,
		target = flight.target,
		duration = flight.duration,
		approach = flight.approach,
		column = flight.column,
	})
end

local function streamAround(player: Player, points: { Vector3 })
	if not Workspace.StreamingEnabled then
		return
	end
	for _, point in points do
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(point, Config.SkySpring.StreamTimeout)
		end)
		if not ok then
			warn("[SkySpring] stream request failed: " .. tostring(err))
		end
	end
end

local function startRide(player: Player, from: Vector3)
	local target = plazaArrival(player)
	flights[player] = true -- debounce while the plaza streams in
	streamAround(player, { target })
	if flights[player] ~= true then
		return
	end
	startFlight(player, {
		kind = "ride",
		start = from,
		peak = from.Y,
		target = target,
		duration = Config.SkySpring.HomeRideSeconds,
		startedAt = os.clock(),
		maxY = from.Y + 5,
	})
end

-- A fall off a sky layer lands on its ReturnCloud, which carries you back up to the layer's landing
-- ledge: a glide under the layer to beside the ledge, a rise past its edge, then onto it.
local function startReturn(player: Player, from: Vector3, cloud: BasePart)
	local returnTo = cloud:GetAttribute("ReturnTo")
	if typeof(returnTo) ~= "Vector3" then
		return
	end
	local target = returnTo + Vector3.new(0, standHeight(player), 0)
	local peak = target.Y + Config.SkySpring.ReturnPeakAbove
	flights[player] = true
	streamAround(player, { target })
	if flights[player] ~= true then
		return
	end
	startFlight(player, {
		kind = "return",
		start = from,
		peak = peak,
		target = target,
		duration = Config.SkySpring.ReturnRideSeconds,
		startedAt = os.clock(),
		maxY = peak + 5,
		approach = target + Vector3.new(0, 0, Config.SkySpring.ReturnApproachOffset),
	})
end

-- The lift clouds: back up to a climb's rest pad, for a player whose checkpoint it is
-- (they reached it and fell). Server-checked: the checkpoint must be one of the cloud's LiftTo parts (comma-separated), on the
-- same layer, and they mustn't be carrying a critter. Same path as a return ride (under, up past
-- the pad's south edge, onto it).
local liftWarnedAt: { [Player]: number } = {}
local function startLift(player: Player, from: Vector3, cloud: BasePart, now: number)
	local checkpoint = CheckpointService.get(player)
	local wanted = cloud:GetAttribute("LiftTo")
	local function warnOnce(text: string)
		if not liftWarnedAt[player] or now - liftWarnedAt[player] > 3 then
			liftWarnedAt[player] = now
			toast(player, text)
		end
	end
	if
		not checkpoint
		or not checkpoint.Parent
		or not table.find(string.split(wanted or "", ","), checkpoint.Name)
		or checkpoint:GetAttribute("Layer") ~= cloud:GetAttribute("Layer")
	then
		warnOnce("The lift only goes to a rest pad once you've reached it")
		return
	end
	if CarryService.isCarrying(player) then
		warnOnce("Drop your critter to ride the lift")
		return
	end
	local target = Vector3.new(checkpoint.Position.X, topOf(checkpoint) + standHeight(player), checkpoint.Position.Z)
	local peak = target.Y + Config.SkySpring.ReturnPeakAbove
	-- It rises beside the pad on its open side (LiftApproach, on the pad or the cloud), clear of the rock.
	local side = checkpoint:GetAttribute("LiftApproach") or cloud:GetAttribute("LiftApproach")
	if typeof(side) ~= "Vector3" or side.Magnitude < 0.01 then
		side = Vector3.new(0, 0, 1)
	end
	flights[player] = true
	streamAround(player, { target })
	if flights[player] ~= true then
		return
	end
	startFlight(player, {
		kind = "lift",
		start = from,
		peak = peak,
		target = target,
		duration = Config.SkySpring.ReturnRideSeconds,
		startedAt = os.clock(),
		maxY = peak + 5,
		approach = target + side.Unit * Config.SkySpring.ReturnApproachOffset,
	})
end

-- 22000 -> "22,000"
local function commas(n: number): string
	local out = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function finishFlight(player: Player)
	local flight = flights[player]
	if typeof(flight) ~= "table" then
		return
	end
	local root = getRoot(player)
	if not root then
		endFlight(player)
		return
	end
	if flight.arriving then
		return
	end
	flight.arriving = true
	-- The message can overtake the character's last moves: give its position a moment to catch up.
	local distance = (root.Position - flight.target).Magnitude
	local waited = 0
	while distance > Config.SkySpring.ArrivalTolerance and waited < Config.SkySpring.ArrivalCatchUp do
		waited += task.wait()
		if flights[player] ~= flight or not root.Parent then
			return
		end
		distance = (root.Position - flight.target).Magnitude
	end
	if distance > Config.SkySpring.ArrivalTolerance then
		reject(player, string.format("arrival %.0f studs from the target", distance))
		return
	end
	if flight.kind == "ride" then
		endFlight(player)
		player:SetAttribute("RideCount", (player:GetAttribute("RideCount") or 0) + 1)
		print(string.format("[SkySpring] %s rode home", player.Name))
		return
	elseif flight.kind == "return" then
		endFlight(player)
		player:SetAttribute("ReturnCount", (player:GetAttribute("ReturnCount") or 0) + 1)
		print(string.format("[SkySpring] %s returned to the landing ledge", player.Name))
		return
	elseif flight.kind == "lift" then
		endFlight(player)
		player:SetAttribute("LiftCount", (player:GetAttribute("LiftCount") or 0) + 1)
		print(string.format("[SkySpring] %s lifted to the rest pad", player.Name))
		return
	end
	player:SetAttribute("LaunchOutcome", flight.outcome)
	player:SetAttribute("LaunchCount", (player:GetAttribute("LaunchCount") or 0) + 1)
	print(string.format("[SkySpring] %s launch %s", player.Name, flight.outcome or "?"))
	QuestEvents.fire(player, "launchTry", { layer = flight.layer })
	if flight.outcome == "short" then
		local layer = Config.World.Layers[flight.layer]
		toast(
			player,
			string.format(
				"%s needs %s Bounce\nYou have %s",
				layer.name,
				commas(layer.bounce),
				commas(SkySpringService.getBounce(player))
			)
		)
		-- Fell short onto the cloud: it rides you home straight away (no gap for the height ceiling).
		flights[player] = nil
		task.spawn(startRide, player, root.Position)
	else
		endFlight(player)
		-- Landed on the layer: remember the highest one reached (saved).
		local data = PlayerData.get(player)
		if data and flight.layer and flight.layer > data.highestLayerReached then
			data.highestLayerReached = flight.layer
			player:SetAttribute("HighestLayerReached", flight.layer)
		end
	end
end

local function launch(player: Player, pad: BasePart)
	local layerIndex = pad:GetAttribute("TargetLayer")
	local layer = Config.World.Layers[layerIndex]
	local ledge = findTagged("LandingLedge", layerIndex)
	local cloud = findTagged("HomeCloud", layerIndex, function(part)
		return part:GetAttribute("Shortfall") == true
	end)
	local root = getRoot(player)
	if not layer or not ledge or not cloud or not root then
		warn("[SkySpring] pad for layer " .. tostring(layerIndex) .. " has no landing ledge or cloud")
		return
	end
	flights[player] = true -- debounce while preparing
	cooldownUntil[player] = os.clock() + Config.SkySpring.Cooldown

	local threshold = pad:GetAttribute("BounceThreshold") or layer.bounce or 0
	local bounce = SkySpringService.getBounce(player)
	local stand = standHeight(player)
	local ledgeTop = topOf(ledge)
	local gap = SkySpringService.shortfall(bounce, threshold)
	local outcome, peak, target
	if gap == 0 then
		outcome = "landed"
		target = Vector3.new(ledge.Position.X, ledgeTop + stand, ledge.Position.Z)
		peak = ledgeTop + stand + Config.SkySpring.PeakAboveLedge
	else
		outcome = "short"
		target = Vector3.new(cloud.Position.X, topOf(cloud) + stand, cloud.Position.Z)
		peak = ledgeTop + stand - gap
	end

	-- Stream in the destination and the layer's landing area (a short flight peaks right beside
	-- it) before the flight. The client shows "Launching..." meanwhile. Without this, the place's
	-- PauseOutsideLoadedArea streaming mode pauses the player mid-flight.
	remote:FireClient(player, "prepare")
	streamAround(player, { target, Vector3.new(ledge.Position.X, ledgeTop, ledge.Position.Z) })
	root = getRoot(player)
	if flights[player] ~= true or not root then
		flights[player] = nil
		return
	end
	startFlight(player, {
		kind = "launch",
		outcome = outcome,
		layer = layerIndex,
		start = root.Position,
		peak = peak,
		target = target,
		duration = if outcome == "short" then Config.SkySpring.ShortFlightSeconds else Config.SkySpring.FlightSeconds,
		startedAt = os.clock(),
		maxY = peak + 5,
		cloud = if outcome == "short" then cloud else nil,
		column = Config.SkySpring.Columns[layerIndex] or Config.SkySpring.Column,
	})
	print(
		string.format(
			"[SkySpring] %s launch to layer %d: Bounce %d / %d -> %s (peak %.1f)",
			player.Name,
			layerIndex,
			bounce,
			threshold,
			outcome,
			peak
		)
	)
end

local function checkPlayer(player: Player, now: number)
	local root = getRoot(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local position = root.Position
	local flight = flights[player]

	if flight == true then
		return -- preparing a launch
	elseif flight then
		if position.Y > flight.maxY then
			reject(player, string.format("above the flight's peak (%.0f > %.0f)", position.Y, flight.maxY))
		elseif flight.reportedAt then
			-- The client says it has arrived. The character's position reaches the server a little
			-- after that message, so wait for it to settle on the target (or SettleSeconds) first.
			local settled = (position - flight.target).Magnitude < 2
			if settled or now > flight.reportedAt + Config.SkySpring.SettleSeconds then
				task.spawn(finishFlight, player) -- it can wait for a laggy character
			end
		elseif now > flight.startedAt + flight.duration + Config.SkySpring.ArrivalGrace then
			task.spawn(finishFlight, player)
		end
		return
	end

	-- Height ceiling (anti-exploit), outside flights and rides.
	local highest = Config.World.Layers[SkySpringService.highestLayer(player)]
	if position.Y > highest.baseY + Config.SkySpring.HeightCeiling then
		reject(player, "height ceiling")
		return
	end

	if cooldownUntil[player] and now < cooldownUntil[player] then
		return
	end
	for _, pad in CollectionService:GetTagged("SkySpring") do
		if pad:IsA("BasePart") and standingOn(pad, position) then
			if CarryService.isCarrying(player) then
				if not carryWarnedAt[player] or now - carryWarnedAt[player] > 2 then
					carryWarnedAt[player] = now
					toast(player, "Drop off your critter first")
				end
				return
			end
			task.spawn(launch, player, pad)
			return
		end
	end
	for _, cloud in CollectionService:GetTagged("HomeCloud") do
		if cloud:IsA("BasePart") and standingOn(cloud, position) then
			task.spawn(startRide, player, position)
			return
		end
	end
	for _, cloud in CollectionService:GetTagged("LiftCloud") do
		if cloud:IsA("BasePart") and standingOn(cloud, position) then
			task.spawn(startLift, player, position, cloud, now)
			return
		end
	end
	for _, cloud in CollectionService:GetTagged("ReturnCloud") do
		if cloud:IsA("BasePart") and standingOn(cloud, position) then
			task.spawn(startReturn, player, position, cloud)
			return
		end
	end
end

local function setupPlayer(player: Player)
	local stat = Instance.new("IntValue")
	stat.Name = "Bounce"
	stat.Parent = leaderstats(player)
	local data = PlayerData.get(player)
	SkySpringService.setBounce(player, if data then data.bounce else player:GetAttribute("Bounce") or 0)
	player:SetAttribute("HighestLayerReached", if data then data.highestLayerReached else 1)
	player:SetAttribute("LaunchCount", 0)
	player:SetAttribute("RideCount", 0)
	player:SetAttribute("ReturnCount", 0)
	player.CharacterAdded:Connect(function()
		if flights[player] then
			endFlight(player)
		end
	end)
end

function SkySpringService.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?
	remote = Instance.new("RemoteEvent")
	remote.Name = "SkySpring"
	remote.Parent = remotes
	-- The client reports when it has finished playing a flight. The report only makes the server
	-- check sooner; the server always checks the character's real position, never the report.
	remote.OnServerEvent:Connect(function(player, message)
		local flight = flights[player]
		if message == "arrived" and typeof(flight) == "table" and not flight.reportedAt then
			flight.reportedAt = os.clock()
		end
	end)

	if RunService:IsStudio() then
		local dev = Instance.new("RemoteEvent")
		dev.Name = "DevSetBounce"
		dev.Parent = remotes
		dev.OnServerEvent:Connect(function(player, value)
			if typeof(value) == "number" then
				SkySpringService.setBounce(player, value)
				print(string.format("[SkySpring] dev: %s Bounce = %d", player.Name, SkySpringService.getBounce(player)))
			end
		end)
	end

	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	-- Saved Bounce and highest layer come back once the save loads.
	PlayerData.onLoaded(function(player, data)
		SkySpringService.setBounce(player, data.bounce)
		player:SetAttribute("HighestLayerReached", data.highestLayerReached)
	end)
	Players.PlayerRemoving:Connect(function(player)
		flights[player] = nil
		cooldownUntil[player] = nil
		carryWarnedAt[player] = nil
		liftWarnedAt[player] = nil
	end)

	local interval = 1 / Config.SkySpring.CheckRate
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

return SkySpringService
