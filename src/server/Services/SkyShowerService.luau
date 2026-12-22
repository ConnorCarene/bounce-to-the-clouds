--[[
	SkyShowerService: every few minutes, shooting stars land on the hunt islands for the whole server
	(Config.SkyShower, docs/sky-playground.md). Each star is a mutated critter in a golden cloud on one
	of the hiding spots, and the first player to poke it gets it.

	- A star is an ordinary hunt spawn that behaves like a stray (attribute Stray: no decoys, gone for
	  good once delivered) with the attribute Shower naming it. HuntService.preset gives it its mutation.
	- The first star of a shower always lands on layer 1, so new players can join in. The second lands
	  on the layer a random player is on, so whoever is up high has one to chase. The rest land on any
	  layer someone in the server has reached. A zone whose climb isn't
	  built yet (its pads have no `from` in Layouts) gets none, because nobody could reach it.
	- What players see comes from ReplicatedStorage.SkyShower: its attribute StartsAt (server time) is
	  set when a shower is announced, and it holds one Configuration per star with Position, Layer,
	  Place, LandsAt and, while someone carries it, CaughtBy. src/client/Visuals/SkyShower draws them.

	Studio: set the Workspace attribute ShowerNow to true to start one now.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local HuntService = require(script.Parent.HuntService)
local PlayerData = require(script.Parent.PlayerData)
local QuestEvents = require(script.Parent.QuestEvents)

local SkyShowerService = {}

local rng = Random.new()
local folder: Folder
local running = false
local count = 0

local function pickWeighted(weights: { [string]: number }): string?
	local names, total = {}, 0
	for name, weight in weights do
		table.insert(names, name)
		total += weight
	end
	table.sort(names)
	local at = rng:NextNumber() * total
	for _, name in names do
		at -= weights[name]
		if at <= 0 then
			return name
		end
	end
	return names[#names]
end

-- The zones of `layer` players can climb to, as zone name -> title.
function SkyShowerService.openZones(layer: number): { [string]: string }
	local open = {}
	local layout = (Layouts :: any)["Layer" .. layer]
	for _, zone in if layout then layout.zones else {} do
		local built = zone.name == "Loop"
		for _, pad in zone.pads do
			built = built or pad.from ~= nil
		end
		if built then
			open[zone.name] = zone.title
		end
	end
	return open
end

-- A free hiding spot for a star on `layer`, and its zone's title.
local function pickSpot(layer: number): (BasePart?, string?)
	local open = SkyShowerService.openZones(layer)
	local free: { [string]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged("HideSpot") do
		local zone = spot:GetAttribute("Zone")
		if not spot:IsA("BasePart") or spot:GetAttribute("Layer") ~= layer or not open[zone] then
			continue
		end
		local used = false
		for _, spawn in CollectionService:GetTagged("CritterSpawn") do
			local home = spawn:GetAttribute("HomePosition")
			used = used or (typeof(home) == "Vector3" and (home - spot.Position).Magnitude < 1)
		end
		for _, star in folder:GetChildren() do
			used = used or (star:GetAttribute("Position") - spot.Position).Magnitude < 1
		end
		if not used then
			free[zone] = free[zone] or {}
			table.insert(free[zone], spot)
		end
	end
	local weights = {}
	for zone in free do
		weights[zone] = Config.SkyShower.ZoneWeights[zone] or 1
	end
	local zone = pickWeighted(weights)
	if not zone then
		return nil, nil
	end
	return free[zone][rng:NextInteger(1, #free[zone])], open[zone]
end

local function land(star: Configuration, spot: BasePart)
	local marker = Instance.new("Part")
	marker.Name = star.Name
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(2, 2, 2)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker.Transparency = 1
	marker.Position = spot.Position
	marker:SetAttribute("Layer", spot:GetAttribute("Layer"))
	marker:SetAttribute("Zone", spot:GetAttribute("Zone"))
	marker:SetAttribute("RollZone", Config.SkyShower.RollZone)
	marker:SetAttribute("Stray", true)
	marker:SetAttribute("Shower", star.Name)
	HuntService.preset(marker, { mutation = pickWeighted(Config.SkyShower.MutationWeights) })

	marker.Destroying:Once(function()
		HuntService.forget(marker)
		star:Destroy()
	end)
	marker.Parent = spot.Parent
	CollectionService:AddTag(marker, "CritterSpawn")
	-- Dropped: it's back in its cloud, so its beam comes back too.
	marker:GetAttributeChangedSignal("Available"):Connect(function()
		if marker:GetAttribute("Available") then
			star:SetAttribute("CaughtBy", nil)
		end
	end)

	-- It fades when its time is up. One that's being carried gets until it's delivered or dropped.
	task.delay(Config.SkyShower.StaySeconds, function()
		while marker.Parent and marker:GetAttribute("Available") == false do
			task.wait(1)
		end
		if marker.Parent then
			HuntService.clear(marker, true)
			marker:Destroy()
		end
	end)
end

-- Which layer a player is on, by height (each layer owns the slice from 100 under its base).
local function layerOf(player: Player): number
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local y = if root and root:IsA("BasePart") then root.Position.Y else 0
	local layer = 1
	for i, spec in Config.World.Layers do
		if y > spec.baseY - 100 then
			layer = i
		end
	end
	return layer
end

-- The layer star `i` of a shower lands on; `highest` is the top layer anyone here has reached.
local function layerForStar(i: number, highest: number): number
	local players = Players:GetPlayers()
	if i == 1 then
		return 1
	elseif i == 2 and #players > 0 then
		return math.min(layerOf(players[rng:NextInteger(1, #players)]), highest)
	end
	return rng:NextInteger(1, highest)
end

-- Announces a shower and drops its stars. Yields until the last one has landed.
function SkyShowerService.run()
	if running then
		return
	end
	running = true
	local cfg = Config.SkyShower
	folder:SetAttribute("StartsAt", Workspace:GetServerTimeNow() + cfg.WarnSeconds)
	task.wait(cfg.WarnSeconds)

	local highest = 1
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		highest = math.max(highest, if data then data.highestLayerReached else 1)
	end
	highest = math.min(highest, #Config.World.Layers)
	for i = 1, cfg.Stars do
		local layer = layerForStar(i, highest)
		local spot, place = pickSpot(layer)
		if spot then
			count += 1
			local star = Instance.new("Configuration")
			star.Name = "Star" .. count
			star:SetAttribute("Position", spot.Position)
			star:SetAttribute("Layer", layer)
			star:SetAttribute("Place", place)
			star:SetAttribute("LandsAt", Workspace:GetServerTimeNow() + cfg.FallSeconds)
			star.Parent = folder
			task.delay(cfg.FallSeconds, land, star, spot)
			print(string.format("[SkyShower] %s falling on %s (%s)", star.Name, tostring(place), spot.Name))
		end
		task.wait(cfg.StarGap)
	end
	task.wait(cfg.FallSeconds)
	running = false
end

function SkyShowerService.start()
	folder = Instance.new("Folder")
	folder.Name = "SkyShower"
	folder.Parent = ReplicatedStorage

	QuestEvents.Fired:Connect(function(player: Player, kind: string, info: { [string]: any })
		local star = kind == "catch" and info.shower and folder:FindFirstChild(info.shower)
		if star then
			star:SetAttribute("CaughtBy", player.DisplayName)
		end
	end)

	task.spawn(function()
		task.wait(Config.SkyShower.FirstDelay)
		while true do
			if #Players:GetPlayers() > 0 then
				SkyShowerService.run()
			end
			task.wait(Config.SkyShower.Interval)
		end
	end)

	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("ShowerNow"):Connect(function()
			if Workspace:GetAttribute("ShowerNow") then
				Workspace:SetAttribute("ShowerNow", nil)
				SkyShowerService.run()
			end
		end)
	end
end

return SkyShowerService
