--[[
	CarryService: grabbing a critter, carrying it home, and the drop rule (design-plan.md §4 "Carry
	and drop rules", obby-building.md §8.3). Everything here is decided on the server.

	- Hunt: the critter at each spawn hides as a cloud among decoys, and bursts to reveal its size
	  and mutation when caught. That's all in HuntService; this module asks it to dress a spawn when
	  it becomes available and to play the catch.
	- Grab: a "Poke" ProximityPrompt on each CritterSpawn marker (which sits in the critter's
	  cloud). The server checks the player is within Config.Carry.GrabRange and not already
	  carrying. One critter at a time. Its clouds are gone until the critter respawns there.
	- Carry: the critter's model at the caught size and colours rides above the player's head (a
	  placeholder ball if the place has no Puff model).
	- Deposit (layout B): a cloud mailbox by each zone's landing terrace (tag DepositBox, built by
	  GrayboxBuilder). Standing at one (Config.Carry.DepositRange) or using its prompt while carrying
	  banks the critter exactly like a nest delivery, checked here on the server, and the player stays
	  where they are and keeps hunting.
	- Deliver: standing on your OWN nest plot while carrying stores the critter in the player's
	  collection (CritterInventory, kept in the player's save), where the showcase pen
	  (PenService) can show it. A catch is refused while the save is still loading or the
	  collection is full (CritterInventory.canAdd), so a carried critter always has room.
	- Drop rule: checked at Config.Carry.CheckRate per second from the HumanoidRootPart position
	  against the tagged zones (see Zones). No Touched events, which miss fast falls. The critter drops
	  if the player is
	    (a) inside a CatchCloud, having fallen into it from above
	        (the last floor they stood on was above the ground
	        under it; see Config.Carry.CatchGroundClearance)       -> reason "catchcloud"
	    (b) outside every RouteZone and SafeZone for
	        Config.Carry.OffRouteGrace seconds or more, or landing
	        from high up on safe ground that has a MaxFallIn      -> reason "offroute"
	    (c) more than Config.Carry.FallBelowFloor below the layer -> reason "fell"
	  Dying ("died") and leaving ("left") drop it too. A drop-immunity window (setDropImmune) skips
	  the checks during launches and teleports.
	- A dropped critter goes straight back to its spawn ledge.

	Player attributes (read by the UI and the Studio tests): Carrying (species or nil), CarryingSize,
	CarryingMutation, Delivered
	(critters ever delivered, saved as data.delivered), DropCount, LastDropReason.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local CritterInventory = require(script.Parent.CritterInventory)
local HuntService = require(script.Parent.HuntService)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.PlotService)
local QuestEvents = require(script.Parent.QuestEvents)
local Zones = require(script.Parent.Zones)

local CarryService = {}

type CarryState = {
	spawn: BasePart,
	species: string,
	roll: CritterRoll.Roll,
	visual: Instance,
	-- Height of the last floor the player stood on (raycast), nil until known.
	lastFloorY: number?,
}

local carrying: { [Player]: CarryState } = {}
local offRouteSince: { [Player]: number } = {}
local immuneUntil: { [Player]: number } = {}

local toastRemote: RemoteEvent

local function toast(player: Player, text: string)
	toastRemote:FireClient(player, text)
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The base height of the layer a spawn marker (or any tagged part) belongs to.
local function layerBaseY(part: Instance): number
	local layer = Config.World.Layers[part:GetAttribute("Layer") or 1]
	return layer and layer.baseY or 0
end

-- The top of the floor right under the player, or nil if they're in the air.
local function floorBelow(player: Player, root: BasePart): number?
	local character = player.Character
	return character and Zones.floorBelow(character, root)
end

local inSafeZone = Zones.inSafeZone

-- An available spawn has its critter out, hiding as a cloud among decoys (HuntService). The marker
-- itself stays invisible; it sits inside the critter's cloud and carries its prompt.
local function setSpawnAvailable(spawn: BasePart, available: boolean)
	spawn:SetAttribute("Available", available)
	spawn.Transparency = 1
	local prompt = spawn:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = available
	end
	if available then
		HuntService.dress(spawn)
	end
end

local function makeCarriedVisual(player: Player, species: string, root: BasePart): BasePart
	local ball = Instance.new("Part")
	ball.Name = "CarriedCritter"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(1.6, 1.6, 1.6)
	ball.Color = Color3.fromRGB(255, 230, 90)
	ball.Material = Enum.Material.SmoothPlastic
	ball.CanCollide = false
	ball.CanTouch = false
	ball.CanQuery = false
	ball.Massless = true
	ball.CFrame = root.CFrame * CFrame.new(0, 4.5, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ball
	weld.Parent = ball

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(120, 30)
	billboard.StudsOffset = Vector3.new(0, 1.6, 0)
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = species
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard
	billboard.Parent = ball

	ball.Parent = player.Character
	return ball
end

local function endCarry(player: Player): CarryState?
	local state = carrying[player]
	if not state then
		return nil
	end
	carrying[player] = nil
	offRouteSince[player] = nil
	if state.visual then
		state.visual:Destroy()
	end
	player:SetAttribute("Carrying", nil)
	player:SetAttribute("CarryingSize", nil)
	player:SetAttribute("CarryingMutation", nil)
	return state
end

-- The one way a critter is dropped. Logs the reason; the critter returns to its spawn at once.
function CarryService.dropCritter(player: Player, reason: string)
	local state = endCarry(player)
	if not state then
		return
	end
	setSpawnAvailable(state.spawn, true)
	player:SetAttribute("DropCount", (player:GetAttribute("DropCount") or 0) + 1)
	player:SetAttribute("LastDropReason", reason)
	print(string.format("[Carry] %s dropped %s (%s)", player.Name, state.species, reason))
	toast(player, "Dropped!")
end

-- The Delivered attribute and the Critters leaderstat.
local function showDelivered(player: Player, count: number)
	player:SetAttribute("Delivered", count)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild("Critters") :: IntValue?
	if stat then
		stat.Value = count
	end
end

local function deliver(player: Player, via: string?)
	local state = endCarry(player)
	if not state then
		return
	end
	local record =
		CritterInventory.add(player, state.roll, state.spawn:GetAttribute("Zone"), state.spawn:GetAttribute("Stray"))
	local name = CritterRoll.describe(state.roll)
	if record then
		local data = PlayerData.get(player) :: PlayerData.Data
		data.delivered += 1
		showDelivered(player, data.delivered)
		print(
			string.format("[Carry] %s delivered %s via %s (total %d)", player.Name, name, via or "nest", data.delivered)
		)
		player:SetAttribute("LastDeliveredVia", via or "nest")
		toast(player, "+1 " .. name)
	else
		-- Only if the collection filled up while carrying (canAdd is checked at the grab).
		local _, reason = CritterInventory.canAdd(player)
		warn(string.format("[Carry] %s couldn't keep %s: %s", player.Name, name, tostring(reason)))
		toast(player, reason or "Couldn't keep that critter")
	end
	HuntService.forget(state.spawn)
	if state.spawn:GetAttribute("Stray") then
		-- A delivered stray is gone for good (StrayService cleans up its nook).
		state.spawn:Destroy()
	else
		task.delay(Config.Carry.RespawnAfterDeliverSeconds, setSpawnAvailable, state.spawn, true)
	end
end

local function grab(player: Player, spawn: BasePart)
	if carrying[player] or spawn:GetAttribute("Available") == false then
		return
	end
	local root = getRoot(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	if (root.Position - spawn.Position).Magnitude > Config.Carry.GrabRange or not HuntService.canPoke(player) then
		return
	end
	local canAdd, reason = CritterInventory.canAdd(player)
	if not canAdd then
		toast(player, reason or "You can't carry more critters")
		return
	end
	-- Anyone else close enough to have poked it too: tell them where it went. (Their own poke never
	-- arrives, because catching it turns the prompt off.) A star critter has its own banner.
	for _, other in if spawn:GetAttribute("Shower") then {} else Players:GetPlayers() do
		local otherRoot = other ~= player and not carrying[other] and getRoot(other)
		if otherRoot and (otherRoot.Position - spawn.Position).Magnitude <= Config.Hunt.PokeRange then
			toast(other, player.DisplayName .. " caught this one!")
		end
	end
	setSpawnAvailable(spawn, false)
	local roll = HuntService.catch(player, spawn)
	local species = roll.species
	carrying[player] = {
		spawn = spawn,
		species = species,
		roll = roll,
		visual = HuntService.makeCarriedVisual(player, roll, root) or makeCarriedVisual(player, species, root),
		lastFloorY = floorBelow(player, root),
	}
	offRouteSince[player] = nil
	player:SetAttribute("CarryingSize", CritterRoll.SIZES[roll.size].name)
	player:SetAttribute("CarryingMutation", roll.mutation)
	player:SetAttribute("Carrying", species)
	print(string.format("[Carry] %s grabbed %s", player.Name, CritterRoll.describe(roll)))
	QuestEvents.fire(player, "catch", {
		layer = spawn:GetAttribute("Layer"),
		zone = spawn:GetAttribute("Zone"),
		stray = spawn:GetAttribute("Stray") == true and not spawn:GetAttribute("Shower"),
		shower = spawn:GetAttribute("Shower"),
	})
end

-- Skip the drop checks for `seconds` (default Config.Carry.DropImmuneSeconds). Call it before
-- launching or teleporting a player.
function CarryService.setDropImmune(player: Player, seconds: number?)
	immuneUntil[player] = os.clock() + (seconds or Config.Carry.DropImmuneSeconds)
	offRouteSince[player] = nil
end

function CarryService.isCarrying(player: Player): boolean
	return carrying[player] ~= nil
end

-- True if `position` (a root) is at deposit box `box`: within DepositRange of its middle across the
-- ground, and between its base and DepositHeight over it.
local function atDepositBox(box: BasePart, position: Vector3): boolean
	local flat = Vector3.new(position.X - box.Position.X, 0, position.Z - box.Position.Z).Magnitude
	local base = box:GetAttribute("BaseY") or (box.Position.Y - 5.3)
	return flat <= Config.Carry.DepositRange
		and position.Y >= base - 1
		and position.Y <= base + Config.Carry.DepositHeight
end

local function depositBoxAt(position: Vector3): BasePart?
	for _, box in CollectionService:GetTagged("DepositBox") do
		if box:IsA("BasePart") and atDepositBox(box, position) then
			return box
		end
	end
	return nil
end

local function checkPlayer(player: Player, state: CarryState, now: number)
	local root = getRoot(player)
	if not root then
		return
	end
	local position = root.Position

	local plot = PlotService.getPlot(player)
	if plot and PlotService.isOnPlot(plot, position) then
		deliver(player)
		return
	end
	local box = depositBoxAt(position)
	if box then
		deliver(player, "deposit:" .. tostring(box:GetAttribute("Zone")))
		return
	end

	-- The floor the player stood on before this check is what tells a fall into a catch cloud from
	-- a walk across the ground under it: the landing sample itself already stands on the ground.
	-- Tracked during drop immunity too, so a ride down doesn't leave a stale floor from the layer.
	local previousFloorY = state.lastFloorY
	local floorY = floorBelow(player, root)
	if floorY then
		state.lastFloorY = floorY
	end

	if immuneUntil[player] and now < immuneUntil[player] then
		return
	end
	local catch = Zones.taggedAt("CatchCloud", position)
	local fellIntoCatch = catch ~= nil
		and (
			previousFloorY == nil
			or previousFloorY > catch.Position.Y + catch.Size.Y / 2 - Config.Carry.CatchGroundClearance
		)

	-- The hub ground (and landing areas) is checked before "fell", so a critter from a higher layer
	-- that rode the Home Cloud down to the plaza isn't treated as having fallen off its layer.
	local onSafeGround = inSafeZone(position, state.lastFloorY)
	if fellIntoCatch then
		CarryService.dropCritter(player, "catchcloud")
	elseif Zones.fellIntoSafeZone(position, previousFloorY, floorY) then
		CarryService.dropCritter(player, "offroute")
	elseif not onSafeGround and position.Y < layerBaseY(state.spawn) - Config.Carry.FallBelowFloor then
		CarryService.dropCritter(player, "fell")
	elseif onSafeGround or Zones.inTagged("RouteZone", position) then
		offRouteSince[player] = nil
	else
		offRouteSince[player] = offRouteSince[player] or now
		local offFor = now - offRouteSince[player]
		-- Falling straight into a catch cloud: let the catch-cloud check name the drop, unless it
		-- takes much longer than the grace (then it's off-route after all).
		local fallingIntoCatch = root.AssemblyLinearVelocity.Y < -5 and Zones.aboveTagged("CatchCloud", position)
		if
			offFor >= Config.Carry.OffRouteGrace and not (fallingIntoCatch and offFor < 2 * Config.Carry.OffRouteGrace)
		then
			CarryService.dropCritter(player, "offroute")
		end
	end
end

local function setupSpawn(spawn: Instance)
	if not spawn:IsA("BasePart") or spawn:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	-- Same prompt as every decoy cloud (HuntService), so it gives nothing away.
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Poke"
	prompt.ObjectText = "Cloud"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.Hunt.PokeRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = spawn
	prompt.Triggered:Connect(function(player)
		grab(player, spawn)
	end)
	setSpawnAvailable(spawn, true)
end

-- A deposit box's prompt: the same check as walking up to it, on the server.
local function setupDepositBox(box: Instance)
	if not box:IsA("BasePart") or box:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Deposit critter"
	prompt.ObjectText = "Cloud Mailbox"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.Carry.DepositRange + 4
	prompt.RequiresLineOfSight = false
	prompt.Parent = box
	prompt.Triggered:Connect(function(player)
		if not carrying[player] then
			toast(player, "Catch a critter first, then drop it in here")
			return
		end
		local root = getRoot(player)
		-- The prompt reaches a little farther than standing at the box does; allow that much.
		if root and (root.Position - box.Position).Magnitude <= Config.Carry.DepositRange + 8 then
			deliver(player, "deposit:" .. tostring(box:GetAttribute("Zone")))
		end
	end)
end

local function setupPlayer(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
	end
	local critters = Instance.new("IntValue")
	critters.Name = "Critters"
	critters.Parent = leaderstats
	leaderstats.Parent = player
	local data = PlayerData.get(player)
	showDelivered(player, if data then data.delivered else 0)
	player:SetAttribute("DropCount", 0)

	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				CarryService.dropCritter(player, "died")
			end)
		end
	end)
end

function CarryService.start()
	Players.RespawnTime = Config.Players.RespawnTime

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	toastRemote = Instance.new("RemoteEvent")
	toastRemote.Name = "Toast"
	toastRemote.Parent = remotes
	HuntService.start(remotes, toastRemote)
	-- The Drop button: let go of the critter you carry on purpose (it returns to its spawn).
	local dropRemote = Instance.new("RemoteEvent")
	dropRemote.Name = "DropCritter"
	dropRemote.Parent = remotes
	dropRemote.OnServerEvent:Connect(function(player)
		CarryService.dropCritter(player, "manual")
	end)

	for _, spawn in CollectionService:GetTagged("CritterSpawn") do
		setupSpawn(spawn)
	end
	CollectionService:GetInstanceAddedSignal("CritterSpawn"):Connect(setupSpawn)
	for _, box in CollectionService:GetTagged("DepositBox") do
		setupDepositBox(box)
	end
	CollectionService:GetInstanceAddedSignal("DepositBox"):Connect(setupDepositBox)

	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		CarryService.dropCritter(player, "left")
		immuneUntil[player] = nil
	end)
	PlayerData.onLoaded(function(player, data)
		showDelivered(player, data.delivered)
	end)

	local interval = 1 / Config.Carry.CheckRate
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < interval then
			return
		end
		accumulated = 0
		local now = os.clock()
		for player, state in carrying do
			checkPlayer(player, state, now)
		end
	end)
end

return CarryService
