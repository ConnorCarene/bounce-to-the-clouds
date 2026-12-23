--[[
	HuntService: critters hide as clouds (or in flowers, hay bales, kites...), and burst to reveal what they are when caught.
	CarryService owns the carry itself; this module owns what sits at a spawn and what a catch is.

	- Dress: while a CritterSpawn marker is available, its critter waits near it disguised as a
	  cloud: a lump on the ground or a floating wisp. An island spawn (attribute HideGroup) first
	  hops to a random free hiding spot on its island whenever it rolls a new critter. Decoy clouds are
	  scattered around it, as many as its zone gets (Config.Hunt.Zones). The marker itself is invisible and moves onto the critter's cloud, so its
	  "Poke" prompt is the critter's. Every decoy has the same prompt.
	  An island's spot can suit other things to hide in (its Kinds attribute, src/shared/HidingSpots).
	  Then the critter and its decoys may all be that kind instead, each with its own peek for a tell.
	- Hints: the critter's cloud is sized by its bucket (small / medium / large, Config.Hunt.Buckets)
	  and shows one tell (Config.Hunt.Tells): a twitching nub, feet poking out, or floating z's. A
	  mutated critter's cloud glints now and then. Decoys get a random bucket size and no tell.
	  The tells are animated on each player's device (src/client/Critters/CloudDisguise).
	- Roll: the critter is rolled when it first appears: its species from the layer's list, by the
	  zone's rarity odds (CritterRoll.pickSpecies), then its size and mutation (CritterRoll.roll).
	  The roll stays on the server, so nobody can read it off the cloud. A dropped critter comes
	  back with the same roll; a delivered one is forgotten, and its spawn rolls a new one.
	- Poke a decoy: it puffs away ("Just a cloud..."), the player can't poke again for
	  Config.Hunt.WrongPokeCooldown, and it reforms somewhere else later.
	- Catch: every cloud at the spawn puffs away, and Remotes.CatchReveal tells every client what
	  was caught, where (src/client/Critters/CatchReveal plays it). The carried critter is a copy of
	  its species' model (Puff's if it has none) at its size and mutation colours.

	The Puff model is read from ServerStorage.Puff and copied to ReplicatedStorage.CritterModels
	so clients can show it. Without it, the carry falls back to CarryService's placeholder ball.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local HidingSpots = require(ReplicatedStorage.Shared.HidingSpots)
local Species = require(ReplicatedStorage.Shared.Species)

type Roll = CritterRoll.Roll

local HuntService = {}

local CLOUD_COLOR = Color3.fromHex("F4F7FC")
local FEET_COLOR = Color3.fromHex("7E9DDA")
local WISP_HEIGHT = 2.6 -- studs above the ground at scale 1
local FOOTPRINT = 1.5 -- a cloud's radius on the ground at scale 1, studs

-- Ball layouts, { offset from the cloud's ground point (or wisp centre), diameter } at scale 1.
-- The first ball is "Main".
local LUMP = {
	{ Vector3.new(0, 1.05, 0), 2.3 },
	{ Vector3.new(-1.0, 0.75, 0.15), 1.6 },
	{ Vector3.new(1.05, 0.7, -0.1), 1.5 },
	{ Vector3.new(0.35, 1.75, 0.1), 1.4 },
	{ Vector3.new(-0.4, 0.55, -0.7), 1.1 },
}
local WISP = {
	{ Vector3.new(0, 0, 0), 1.5 },
	{ Vector3.new(-0.95, -0.1, 0.1), 1.1 },
	{ Vector3.new(0.9, 0.05, -0.05), 1.2 },
	{ Vector3.new(0.2, 0.45, 0.2), 0.9 },
}
-- Where tells sit: nub on top; feet tucked inside, with the offset they poke out by.
local TELL_SPOTS = {
	Lump = {
		nub = Vector3.new(0.35, 2.35, 0.1),
		feet = { Vector3.new(-0.45, 0.3, -0.45), Vector3.new(0.45, 0.3, -0.45) },
		pokeOut = Vector3.new(0, -0.05, -0.75),
	},
	Wisp = {
		nub = Vector3.new(0.2, 0.85, 0.2),
		feet = { Vector3.new(-0.35, -0.1, 0), Vector3.new(0.35, -0.1, 0) },
		pokeOut = Vector3.new(0, -0.75, -0.1),
	},
}

type Dressing = { cloud: Model?, decoys: { Model } }

local rng = Random.new()
local rolls: { [BasePart]: Roll } = {}
-- What a spawn's next roll must have (HuntService.preset), kept here so clients can't read it.
local presets: { [BasePart]: { [string]: any } } = {}
local dressed: { [BasePart]: Dressing } = {}
local lastWrongPoke: { [Player]: number } = {}

local folder: Folder
local revealRemote: RemoteEvent
local poofRemote: RemoteEvent
local toastRemote: RemoteEvent
local template: Model? = nil

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function jitter(amount: number): number
	return rng:NextNumber(-amount, amount)
end

-- A cloud: lumpy balls with an optional tell. `ground` is the point on the floor under it.
local function buildCloud(
	kind: string,
	scale: number,
	ground: Vector3,
	tell: string?,
	shimmer: boolean,
	color: Color3
): Model
	local model = Instance.new("Model")
	model.Name = "Cloud"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local yaw = CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
	local base = CFrame.new(ground) * yaw
	if kind == "Wisp" then
		base *= CFrame.new(0, WISP_HEIGHT * scale, 0)
	end

	for i, ball in if kind == "Wisp" then WISP else LUMP do
		local offset = ball[1] + Vector3.new(jitter(0.12), jitter(0.08), jitter(0.12))
		local d = ball[2] * (1 + jitter(0.1)) * scale
		part({
			Name = if i == 1 then "Main" else "Puff" .. i,
			Size = Vector3.new(d, d, d),
			CFrame = base * CFrame.new(offset * scale),
			Color = color,
			CastShadow = kind ~= "Wisp",
			Parent = model,
		})
	end
	model.PrimaryPart = model:FindFirstChild("Main") :: BasePart

	local spots = TELL_SPOTS[kind]
	if tell == "Nub" then
		local d = 0.5 * scale
		part({
			Name = "Tell_Nub",
			Size = Vector3.new(d, d, d),
			CFrame = base * CFrame.new(spots.nub * scale),
			Color = color,
			Parent = model,
		})
	elseif tell == "Feet" then
		for i, spot in spots.feet do
			local d = 0.6 * scale
			local foot = part({
				Name = if i == 1 then "Tell_FootL" else "Tell_FootR",
				Size = Vector3.new(d, d, d),
				CFrame = base * CFrame.new(spot * scale),
				Color = FEET_COLOR,
				Parent = model,
			})
			foot:SetAttribute("PokeOut", spots.pokeOut * scale)
		end
	end

	model.WorldPivot = base
	model:SetAttribute("Kind", kind)
	model:SetAttribute("CloudScale", scale)
	model:SetAttribute("Tell", tell)
	model:SetAttribute("Shimmer", shimmer)
	model:AddTag("CloudDisguise")
	return model
end

-- The model for a hiding spot that isn't a cloud, or nil if the place has none for `kind`.
local function propTemplate(kind: string): Model?
	local models = ServerStorage:FindFirstChild("HidingSpots")
	local model = models and models:FindFirstChild(kind)
	return if model and model:IsA("Model") and model.PrimaryPart then model else nil
end

-- A hiding spot from its model. `tell` is nil for a decoy, which gets none of the critter's bits.
local function buildProp(kind: string, scale: number, ground: Vector3, tell: string?, shimmer: boolean): Model
	local model = (propTemplate(kind) :: Model):Clone()
	model.Name = "HidingSpot"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			if HidingSpots.isTell(d.Name) then
				if tell then
					d.Transparency = 1
				else
					d:Destroy()
				end
			end
		end
	end
	model:ScaleTo(model:GetScale() * scale * HidingSpots.KINDS[kind].scale)
	-- A floating kind sits on the water, however small it is.
	local float = HidingSpots.KINDS[kind].float
	local lift = if float then math.max(0, float.water - float.pad * model:GetScale()) else 0
	model:PivotTo(CFrame.new(ground + Vector3.new(0, lift, 0)) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0))
	model:SetAttribute("Kind", kind)
	model:SetAttribute("CloudScale", scale)
	model:SetAttribute("Tell", tell)
	model:SetAttribute("Shimmer", shimmer)
	model:AddTag("CloudDisguise")
	return model
end

-- The colour of a spawn's hiding clouds: white, or its layer's own (Config.Hunt.CloudColors).
local function cloudColor(spawn: BasePart): Color3
	return Config.Hunt.CloudColors[spawn:GetAttribute("Layer") or 1] or CLOUD_COLOR
end

-- On a layer where hiding spots crackle, how this one does ("Beat" or "Stray", CloudDisguise); else nil.
local function crackleOf(spawn: BasePart, how: string): string?
	return if Config.Hunt.Crackle.Layers[spawn:GetAttribute("Layer") or 1] then how else nil
end

-- What to hide in at a spawn: "Cloud", or a kind from src/shared/HidingSpots. moveToHideSpot picks
-- it, so a dropped critter goes back into the same thing.
local function kindOf(spawn: BasePart): string
	local kind = spawn:GetAttribute("HideKind")
	return if type(kind) == "string" and HidingSpots.KINDS[kind] and propTemplate(kind) then kind else "Cloud"
end

local function pickKind(spot: BasePart): string
	local kinds = {}
	for _, kind in string.split(spot:GetAttribute("Kinds") or "", ",") do
		if HidingSpots.KINDS[kind] and propTemplate(kind) then
			table.insert(kinds, kind)
		end
	end
	local clouds = Config.Hunt.CloudChance[spot:GetAttribute("Layer") or 1] or 1
	if #kinds == 0 or rng:NextNumber() < clouds then
		return "Cloud"
	end
	return kinds[rng:NextInteger(1, #kinds)]
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
-- Solid scenery (trunks, walls, rocks) near a spot, for hiding places that go past a spot's open floor.
local solidParams = OverlapParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Exclude
solidParams.RespectCanCollide = true

local function refreshGroundFilter()
	local ignore: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	table.insert(ignore, workspace.Terrain)
	solidParams.FilterDescendantsInstances = ignore
end

-- The floor height at `point`, if there's floor there within a stud and a half of `nearY`, and whether
-- it's water.
local function groundAt(point: Vector3, nearY: number): (number?, boolean)
	local hit = workspace:Raycast(Vector3.new(point.X, nearY + 3, point.Z), Vector3.new(0, -6, 0), groundParams)
	if hit and math.abs(hit.Position.Y - nearY) <= 1.5 then
		return hit.Position.Y, hit.Material == Enum.Material.Water
	end
	return nil, false
end

-- A random spot on the floor within `radius` of `center` for a cloud of `scale`: the floor must
-- reach out under the cloud's whole footprint, and it must stay clear of every other cloud
-- (spawns that share a ledge share its room). With `openGround`, also out of the
-- water and clear of trees, rocks and walls.
local function pickSpot(center: Vector3, groundY: number, radius: number, scale: number, openGround: boolean?): Vector3?
	local footprint = FOOTPRINT * scale
	for _ = 1, 30 do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local dist = math.sqrt(rng:NextNumber()) * radius
		local p = center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		local y, water = groundAt(p, groundY)
		local onFloor = y ~= nil and not (openGround and water)
		for i = 0, 3 do
			if not onFloor then
				break
			end
			local a = i * math.pi / 2 + math.pi / 4
			-- big clouds may hang over the edge, but their middle must be on the floor
			local edge = p + Vector3.new(math.cos(a), 0, math.sin(a)) * math.min(footprint * 0.85, 2.5)
			onFloor = groundAt(edge, groundY) ~= nil
		end
		if onFloor then
			local spot = Vector3.new(p.X, y :: number, p.Z)
			local clear = true
			for _, other in folder:GetChildren() do
				if other:IsA("Model") then
					local gap = ((other:GetPivot().Position - spot) * Vector3.new(1, 0, 1)).Magnitude
					local otherFootprint = FOOTPRINT * (other:GetAttribute("CloudScale") or 1)
					if gap < footprint + otherFootprint + Config.Hunt.MinSpacing then
						clear = false
						break
					end
				end
			end
			if clear and openGround then
				-- The ball sits just over the ground, so the floor itself (a rooftop, a slab) doesn't count.
				local reach = math.max(footprint, 1.5)
				local middle = spot + Vector3.new(0, reach + 0.3, 0)
				clear = #workspace:GetPartBoundsInRadius(middle, reach, solidParams) == 0
			end
			if clear then
				return spot
			end
		end
	end
	return nil
end

local function cloudScale(bucket: string): number
	return Config.Hunt.Buckets[bucket].scale * (1 + jitter(Config.Hunt.CloudJitter))
end

local function randomBucket(): string
	local order = Config.Hunt.BucketOrder
	return order[rng:NextInteger(1, #order)]
end

local function randomKind(): string
	return if rng:NextNumber() < Config.Hunt.WispChance then "Wisp" else "Lump"
end

-- Reads a Studio test string such as "Giant Rainbow Nimbee", "Big surprise" or "Tiny none" into the
-- `force` table CritterRoll.roll takes. Also used by PenService's PenGive.
function HuntService.parseForce(text: string): { [string]: any }
	local force: { [string]: any } = {}
	for word in string.gmatch(string.lower(text), "%a+") do
		for i, size in CritterRoll.SIZES do
			if string.lower(size.name) == word then
				force.size = i
			end
		end
		for _, floor in Species.FLOORS do
			for _, info in floor.species do
				if string.lower(info.name) == word then
					force.species = info.name
				end
			end
		end
		for name in CritterRoll.MUTATIONS do
			if string.lower(name) == word then
				force.mutation = name
			end
		end
		if word == "none" then
			force.mutation = ""
		elseif word == "surprise" then
			force.surprise = true
		end
	end
	return force
end

-- Studio only: the Workspace attribute HuntForce, e.g. "Giant Rainbow Nimbee" or "Big surprise".
local function forcedRoll(): { [string]: any }?
	if not RunService:IsStudio() then
		return nil
	end
	local text = workspace:GetAttribute("HuntForce")
	if type(text) ~= "string" or text == "" then
		return nil
	end
	return HuntService.parseForce(text)
end

local function rollFor(spawn: BasePart): Roll
	local roll = rolls[spawn]
	if not roll then
		-- Zoned spawns roll their zone's odds (RollZone: a stray rolls one zone up); LuckBoost
		-- multiplies the mutation luck on top. Every built marker has a zone; one without rolls the Loop's.
		local zone = spawn:GetAttribute("RollZone") or spawn:GetAttribute("Zone")
		-- Any of the layer's species, by rarity; the marker's Species is only a fallback.
		local force = forcedRoll() or presets[spawn]
		local species = (force and force.species)
			or CritterRoll.pickSpecies(rng, spawn:GetAttribute("Layer") or 1, zone)
			or spawn:GetAttribute("Species")
			or "Puff"
		roll = CritterRoll.rollZone(rng, species, zone or "Loop", force, spawn:GetAttribute("LuckBoost"))
		rolls[spawn] = roll
	end
	return roll
end

local function homeOf(spawn: BasePart): (Vector3, number)
	local home = spawn:GetAttribute("HomePosition")
	if typeof(home) ~= "Vector3" then
		home = spawn.Position
		spawn:SetAttribute("HomePosition", home)
	end
	local groundY = spawn:GetAttribute("HomeGroundY")
	if type(groundY) ~= "number" then
		local hit = workspace:Raycast(home, Vector3.new(0, -10, 0), groundParams)
		groundY = if hit then hit.Position.Y else home.Y - 1.5
		spawn:SetAttribute("HomeGroundY", groundY)
	end
	return home, groundY
end

-- Bursts a hiding spot where everyone can see (CatchBurst). `caught` marks the one a critter was in.
local function puffAway(model: Model, caught: boolean?)
	if model.Parent then
		local kind = model:GetAttribute("Kind")
		local info = HidingSpots.KINDS[kind]
		local main = model.PrimaryPart
		poofRemote:FireAllClients(
			model:GetBoundingBox().Position,
			model:GetAttribute("CloudScale") or 1,
			kind,
			-- a Sky Shower star's cloud is gold
			if info then info.puff elseif main then main.Color else CLOUD_COLOR,
			caught == true
		)
		model:Destroy()
	end
end

local addDecoy: (spawn: BasePart, d: Dressing) -> ()

local function pokeDecoy(player: Player, spawn: BasePart, d: Dressing, decoy: Model)
	if not decoy.Parent or not HuntService.canPoke(player) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local main = decoy.PrimaryPart
	if not root or not main or (root.Position - main.Position).Magnitude > Config.Hunt.PokeRange + 2 then
		return
	end
	lastWrongPoke[player] = os.clock()
	local index = table.find(d.decoys, decoy)
	if index then
		table.remove(d.decoys, index)
	end
	puffAway(decoy)
	toastRemote:FireClient(player, string.format("Just a %s...", HidingSpots.noun(kindOf(spawn))))
	print(string.format("[Hunt] %s poked a decoy (%s)", player.Name, decoy.Name))
	task.delay(Config.Hunt.DecoyReformSeconds, function()
		if dressed[spawn] == d then
			addDecoy(spawn, d)
		end
	end)
end

addDecoy = function(spawn: BasePart, d: Dressing)
	refreshGroundFilter()
	local home, groundY = homeOf(spawn)
	local scale = cloudScale(randomBucket())
	-- Close in if there's room, then further out (a large critter fills the middle by itself), and as
	-- a last resort a small one, so a critter isn't left standing on its own.
	local far = Config.Hunt.DecoyFarRadius
	local spot = pickSpot(home, groundY, Config.Hunt.DecoyRadius, scale) or pickSpot(home, groundY, far, scale, true)
	if not spot then
		scale = cloudScale("small")
		spot = pickSpot(home, groundY, far, scale, true)
	end
	if not spot then
		return
	end
	local kind = kindOf(spawn)
	local decoy = if kind == "Cloud"
		then buildCloud(randomKind(), scale, spot, nil, false, cloudColor(spawn))
		else buildProp(kind, scale, spot, nil, false)
	decoy.Name = HuntService.cloudName(spawn, "Decoy")
	decoy:SetAttribute("Crackle", crackleOf(spawn, "Stray"))
	local main = decoy.PrimaryPart :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Poke"
	prompt.ObjectText = HidingSpots.label(kind)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.Hunt.PokeRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = main
	prompt.Triggered:Connect(function(player)
		pokeDecoy(player, spawn, d, decoy)
	end)
	decoy.Parent = folder
	table.insert(d.decoys, decoy)
end

-- Cloud names in Workspace.CritterHunt: "L1_CritterSpawn2_Critter", "L1_CritterSpawn2_Decoy".
function HuntService.cloudName(spawn: BasePart, role: string): string
	return string.format("L%d_%s_%s", spawn:GetAttribute("Layer") or 1, spawn.Name, role)
end

-- Island spawns (attribute HideGroup) hop to a random free hiding spot (tag HideSpot, same
-- HideGroup) each time they roll a new critter, so the critters aren't always in the same places.
-- A spot is free when no other spawn's home is on it. A dropped critter keeps its roll, and so its
-- spot.
local function moveToHideSpot(spawn: BasePart)
	local group = spawn:GetAttribute("HideGroup")
	if not group then
		return
	end
	local taken = {}
	for _, other in CollectionService:GetTagged("CritterSpawn") do
		local home = other:GetAttribute("HomePosition")
		-- Every spawn counts, not just this group's: a Sky Shower star can be sitting on a spot.
		if other ~= spawn and typeof(home) == "Vector3" then
			table.insert(taken, home)
		end
	end
	local free = {}
	for _, spot in CollectionService:GetTagged("HideSpot") do
		if spot:IsA("BasePart") and spot:GetAttribute("HideGroup") == group then
			local used = false
			for _, home in taken do
				if (home - spot.Position).Magnitude < 1 then
					used = true
					break
				end
			end
			if not used then
				table.insert(free, spot)
			end
		end
	end
	if #free == 0 then
		return
	end
	local spot = free[rng:NextInteger(1, #free)]
	spawn.CFrame = CFrame.new(spot.Position)
	spawn:SetAttribute("HomePosition", spot.Position)
	spawn:SetAttribute("HomeGroundY", nil)
	spawn:SetAttribute("HideSpot", spot.Name)
	spawn:SetAttribute("HideKind", pickKind(spot))
end

-- Puts the spawn's critter (rolling it if it's new) and its decoys out.
function HuntService.dress(spawn: BasePart)
	HuntService.clear(spawn, false)
	refreshGroundFilter()
	if rolls[spawn] == nil then
		moveToHideSpot(spawn)
	end
	local roll = rollFor(spawn)
	local home, groundY = homeOf(spawn)
	local d: Dressing = { cloud = nil, decoys = {} }

	local scale = cloudScale(roll.bucket)
	-- A stray stays near the middle of its nook (a rest pad can be as small as 6x6).
	local radius = if spawn:GetAttribute("Stray") then 1.5 else Config.Hunt.CritterRadius
	local spot = pickSpot(home, groundY, radius, scale) or Vector3.new(home.X, groundY, home.Z)
	local shimmer = Config.Hunt.MutationShimmer and roll.mutation ~= nil
	local kind = kindOf(spawn)
	local cloud
	if kind == "Cloud" then
		local tells = Config.Hunt.Tells
		local tell = tells[rng:NextInteger(1, #tells)]
		-- A stray always sits on the ground: on a course, a floating wisp could pass for a platform.
		local shape = if spawn:GetAttribute("Stray") then "Lump" else randomKind()
		cloud = buildCloud(shape, scale, spot, tell, shimmer, cloudColor(spawn))
	else
		cloud = buildProp(kind, scale, spot, "Peek", shimmer)
	end
	-- the critter's prompt reads like its decoys'
	local prompt = spawn:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ObjectText = HidingSpots.label(kind)
	end
	-- A Sky Shower star hides in a golden cloud.
	if spawn:GetAttribute("Shower") then
		for _, ball in cloud:GetChildren() do
			if ball:IsA("BasePart") and ball.Color == cloudColor(spawn) then
				ball.Color = Config.SkyShower.CloudColor
			end
		end
	end
	cloud.Name = HuntService.cloudName(spawn, "Critter")
	cloud:SetAttribute("Crackle", crackleOf(spawn, "Beat"))
	cloud.Parent = folder
	d.cloud = cloud
	-- the marker (and its prompt) sits in the critter's cloud
	spawn.CFrame = CFrame.new((cloud.PrimaryPart :: BasePart).Position)

	dressed[spawn] = d
	for _ = 1, HuntService.decoysFor(spawn) do
		addDecoy(spawn, d)
	end
end

-- How many decoy clouds a spawn gets: its zone's count (Config.Hunt.Zones), none for a stray.
function HuntService.decoysFor(spawn: BasePart): number
	if spawn:GetAttribute("Stray") then
		return 0
	end
	return CritterRoll.zoneOdds(spawn:GetAttribute("Zone") or "Loop").Decoys
end

-- Removes the spawn's clouds. With `poof`, they puff away where everyone can see. `caught`: because
-- its critter was caught, so that one gets the full burst.
function HuntService.clear(spawn: BasePart, poof: boolean, caught: boolean?)
	local d = dressed[spawn]
	if not d then
		return
	end
	dressed[spawn] = nil
	for _, model in if d.cloud then { d.cloud, table.unpack(d.decoys) } else d.decoys do
		if poof then
			puffAway(model, caught and model == d.cloud)
		else
			model:Destroy()
		end
	end
end

-- After a decoy poke, a player has to wait a moment before poking again.
function HuntService.canPoke(player: Player): boolean
	local last = lastWrongPoke[player]
	return last == nil or os.clock() - last >= Config.Hunt.WrongPokeCooldown
end

-- The spawn's critter is caught: puff its clouds away and play the reveal. Returns the roll.
function HuntService.catch(player: Player, spawn: BasePart): Roll
	local roll = rollFor(spawn)
	local d = dressed[spawn]
	local cloud = d and d.cloud
	local position = if cloud and cloud.PrimaryPart then cloud.PrimaryPart.Position else spawn.Position
	local scale = if cloud then cloud:GetAttribute("CloudScale") else 1
	HuntService.clear(spawn, true, true)
	revealRemote:FireAllClients({
		catcher = player,
		position = position,
		cloudScale = scale,
		species = roll.species,
		size = roll.size,
		mutation = roll.mutation,
		bucket = roll.bucket,
		surprise = roll.surprise,
		label = CritterRoll.describe(roll),
		rare = CritterRoll.isRare(roll),
	})
	print(
		string.format(
			"[Hunt] %s caught a %s (cloud %s%s)",
			player.Name,
			CritterRoll.describe(roll),
			roll.bucket,
			if roll.surprise then ", surprise" else ""
		)
	)
	return roll
end

-- The critter was delivered: its spawn rolls a new one next time.
function HuntService.forget(spawn: BasePart)
	rolls[spawn] = nil
	presets[spawn] = nil
end

-- Fixes part of what `spawn` rolls ({ mutation = "Sunny" }; see CritterRoll.roll's `force`). Call it
-- before the marker is tagged CritterSpawn.
function HuntService.preset(spawn: BasePart, force: { [string]: any })
	presets[spawn] = force
end

-- A species' model (ReplicatedStorage.CritterModels, shared by CritterModels), Puff's when it has
-- none or no species is given, or nil if the place has neither.
function HuntService.template(species: string?): Model?
	local models = ReplicatedStorage:FindFirstChild("CritterModels")
	local own = species and models and models:FindFirstChild(species)
	return if own and own:IsA("Model") then own else template
end

-- The carried critter: its species' model at its size and colours, welded above the player's head and
-- facing back toward the camera. nil if there's no Puff model in the place.
function HuntService.makeCarriedVisual(player: Player, roll: Roll, root: BasePart): Model?
	local source = HuntService.template(roll.species)
	if not source then
		return nil
	end
	local model = source:Clone()
	model.Name = "CarriedCritter"
	local carried = math.min(CritterRoll.SIZES[roll.size].scale, Config.Hunt.CarryMaxScale or math.huge)
	model:ScaleTo(source:GetScale() * carried * Config.Hunt.CarryScale)
	CritterRoll.applyMutation(model, roll.mutation)
	model:PivotTo(
		root.CFrame
			* CFrame.new(0, root.Size.Y / 2 + 2.4, 0)
			* CFrame.Angles(0, math.pi, 0)
			* source:GetPivot().Rotation
	)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = d
			weld.Parent = d
		end
	end

	local _, size = model:GetBoundingBox()
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 30)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, size.Y + 0.8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = CritterRoll.describe(roll)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = if roll.mutation
		then Color3.fromHex(CritterRoll.MUTATIONS[roll.mutation].callout)
		else Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard
	billboard.Adornee = root
	billboard.Parent = model

	model.Parent = player.Character
	return model
end

function HuntService.start(remotes: Folder, toast: RemoteEvent)
	toastRemote = toast
	folder = Instance.new("Folder")
	folder.Name = "CritterHunt"
	folder.Parent = workspace

	revealRemote = Instance.new("RemoteEvent")
	revealRemote.Name = "CatchReveal"
	revealRemote.Parent = remotes
	poofRemote = Instance.new("RemoteEvent")
	poofRemote.Name = "CloudPoof"
	poofRemote.Parent = remotes

	-- Share the Puff model with clients for the reveal.
	local models = ReplicatedStorage:FindFirstChild("CritterModels")
	if not models then
		models = Instance.new("Folder")
		models.Name = "CritterModels"
		models.Parent = ReplicatedStorage
	end
	local existing = models:FindFirstChild("Puff")
	local source = ServerStorage:FindFirstChild("Puff")
	if existing and existing:IsA("Model") then
		template = existing
	elseif source and source:IsA("Model") then
		local copy = source:Clone()
		CritterRoll.makeInert(copy)
		copy.Parent = models
		template = copy
	else
		warn("[Hunt] no ServerStorage.Puff model: carried critters stay placeholder balls")
	end

	Players.PlayerRemoving:Connect(function(player)
		lastWrongPoke[player] = nil
	end)

	-- Studio: changing HuntForce re-rolls every critter that's out, so a forced roll applies at once.
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("HuntForce"):Connect(function()
			local spawns = {}
			for spawn in dressed do
				table.insert(spawns, spawn)
			end
			for _, spawn in spawns do
				HuntService.forget(spawn)
				HuntService.dress(spawn)
			end
		end)
	end
end

return HuntService
