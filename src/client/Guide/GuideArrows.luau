--[[
	GuideArrows: shows a new player where to go next (docs/new-player-guide.md). Client only.

	It follows the Climb Log (QuestHud.onState). While the current step is in one of
	GuideConfig.Chapters it works out the player's next stop from the step and where they stand, and
	shows it three ways:
	- Trail: yellow arrows running along the ground towards it, round walls and fences
	  (PathfindingService, or straight ahead when there's no path).
	- Pointer: a yellow disc bobbing over it, with its name and distance. When it's off screen the
	  disc sits at the screen's edge and points that way.
	- Glow: a ring round the Plot or Spawn button, when that's the quick way.
	The step's giver also says what to do (NpcDialogue), and some stops have a line of their own.

	On the hunt it leads to the ground a critter and its decoys share, never to the critter's own
	cloud, and goes away once you're close: finding it is the game.

	Everything hides while you train, fly or watch a catch reveal, and with the "Guide arrows"
	setting off. It only reads the game's state; the server doesn't know about it.

	Studio: set the LocalPlayer attribute GuidePreview to a Chapter 1 step id ("c1_perfect") to see
	that step's guide whatever your save says; clear it to go back.

	The LocalPlayer attribute GuideStop (this device only) is the current stop's name. QuestHud reads
	it: on a phone the quest card would cover the next stone, so it hides during the climb.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GuideConfig = require(ReplicatedStorage.Shared.GuideConfig)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local QuestConfig = require(ReplicatedStorage.Shared.QuestConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)
local NpcDialogue = require(script.Parent.Parent.Ui.NpcDialogue)
local Toast = require(script.Parent.Parent.Ui.Toast)
local QuestHud = require(script.Parent.Parent.Ui.QuestHud)
local UiKit = require(script.Parent.Parent.Ui.UiKit)

local GuideArrows = {}

-- Where to go: `name` is a GuideConfig.Stops key, `at` a point on the ground (nil = nothing to
-- point at), `near` how close hides the pointer, `trail` false for the stones (no ground between
-- them) and `button` the HUD button that should glow.
type Stop = { name: string, at: Vector3?, near: number, trail: boolean, button: string? }

local CLIMB = Layouts.Layer1.climb
local FIRST_PAD = CLIMB[1]
local THINK_EVERY = 0.2
-- Off the stones, anyone higher than this is up on an island, not on the hub's ground, studs.
local ISLAND_Y = Config.World.Layers[1].baseY + 40
-- Higher than this is another floor, where the guide has nothing to say.
local FLOOR_TOP = Config.World.Layers[2].baseY - Config.SpawnTeleport.FloorMargin
-- The Plot button is worth suggesting from this far, studs.
local PLOT_FAR = 70
-- Jumping off a stone, or landing on its rim, can look like standing beside it for a moment: it's only
-- forgotten after this long off it, seconds.
local STONE_FORGET = 0.5
-- The critters and their decoys are in sight from here: time to say how to tell them apart, studs.
local HUNT_TALK = 45
-- Another critter has to be this much closer before the arrows leave the one they picked, studs.
local HUNT_SWITCH = 40
local GLOW_SPEED = 5

local player = Players.LocalPlayer
local main: any = nil
local stop: Stop? = nil
local padIndex: number? = nil -- the Loop stone the player last stood on, until they stand elsewhere
local offStoneSince: number? = nil
local plotFrame: CFrame? = nil
local plotIndex: number? = nil
local sawStep: string? = nil
local saidStops: { [string]: boolean } = {}

---------------------------------------------------------------------------------------------
-- Which stop comes next
---------------------------------------------------------------------------------------------

local function body(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

-- The step to guide, or nil when there's nothing to do.
local function guidedStep(): string?
	if RunService:IsStudio() then
		local preview = player:GetAttribute("GuidePreview")
		if type(preview) == "string" and QuestConfig.find(preview) then
			return preview
		end
	end
	if main and not main.finished and GuideConfig.isGuided(main.chapter) then
		return main.id
	end
	return nil
end

local function trackPad(position: Vector3, humanoid: Humanoid)
	for i, pad in CLIMB do
		local rise = position.Y - pad.top
		if
			math.abs(position.X - pad.x) <= pad.sx / 2 + 1
			and math.abs(position.Z - pad.z) <= pad.sz / 2 + 1
			and rise > 0
			and rise < 5
		then
			padIndex = i
			offStoneSince = nil
			return
		end
	end
	-- Mid-jump keeps the last stone; standing anywhere else forgets it.
	if humanoid.FloorMaterial == Enum.Material.Air then
		offStoneSince = nil
		return
	end
	local since = offStoneSince or os.clock()
	offStoneSince = since
	if os.clock() - since > STONE_FORGET then
		padIndex = nil
	end
end

local function plot(): CFrame?
	local index = player:GetAttribute("PlotIndex")
	if plotFrame and plotIndex == index then
		return plotFrame
	end
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	local nests = hub and hub:FindFirstChild("NestPlots")
	for _, part in if nests then nests:GetChildren() else {} do
		if part:IsA("BasePart") and part:GetAttribute("PlotIndex") == index then
			plotFrame, plotIndex = part.CFrame, index
			return plotFrame
		end
	end
	return nil
end

local function nearest(points: { Vector3 }, from: Vector3): Vector3?
	local best, bestDistance = nil, math.huge
	for _, point in points do
		local distance = (point - from).Magnitude
		if distance < bestDistance then
			best, bestDistance = point, distance
		end
	end
	return best
end

-- Near the ground a waiting critter shares with its decoys, on layer 1. The critter is often the one
-- closest to that ground's middle, so the point is nudged HUNT_NUDGE studs to one side: always the
-- same side for a spot, so the arrows hold still.
local HUNT_NUDGE = 6
local function nudged(home: Vector3): Vector3
	local angle = (home.X * 12.99 + home.Z * 78.23) % (2 * math.pi)
	return home + Vector3.new(math.cos(angle), 0, math.sin(angle)) * HUNT_NUDGE
end

local huntAt: Vector3? = nil
local function huntGround(from: Vector3): Vector3?
	local points = {}
	local picked: Vector3? = nil
	for _, spawn in CollectionService:GetTagged("CritterSpawn") do
		local home = spawn:GetAttribute("HomePosition")
		if
			typeof(home) == "Vector3"
			and spawn:GetAttribute("Layer") == 1
			and spawn:GetAttribute("Zone") == "Loop"
			and spawn:GetAttribute("Available") ~= false
			and not spawn:GetAttribute("Stray")
			and not spawn:GetAttribute("Shower")
		then
			if huntAt and (home - huntAt).Magnitude < 1 then
				picked = home
			end
			table.insert(points, home)
		end
	end
	local home = nearest(points, from)
	-- Stay with the one we picked while it's there, so the arrows don't flip between two, unless a
	-- much closer one has turned up (the one just caught comes back after a moment).
	if picked and home and (picked - from).Magnitude - (home - from).Magnitude < HUNT_SWITCH then
		home = picked
	end
	huntAt = home
	return home and nudged(home)
end

local function mailbox(from: Vector3): Vector3?
	local points = {}
	for _, box in CollectionService:GetTagged("DepositBox") do
		if box:IsA("BasePart") and box:GetAttribute("Layer") == 1 then
			local base = box:GetAttribute("BaseY") or (box.Position.Y - 5)
			table.insert(points, Vector3.new(box.Position.X, base, box.Position.Z))
		end
	end
	return nearest(points, from)
end

-- On the hub's ground: not on a stone (the start pad counts as ground) and not up on an island.
local function onGround(position: Vector3): boolean
	if padIndex then
		return padIndex == 1
	end
	return position.Y < ISLAND_Y
end

-- Something down at the hub. From up high the Spawn button is the way down; far from home, Plot is
-- the way back to it.
local function atHub(position: Vector3, name: string, at: Vector3?, near: number, isPlot: boolean): Stop
	if not onGround(position) then
		return { name = "useSpawn", at = nil, near = 0, trail = false, button = "Spawn" }
	end
	if isPlot and at and (at - position).Magnitude > PLOT_FAR and player:GetAttribute("PlotReady") == true then
		return { name = "usePlot", at = at, near = near, trail = true, button = "Plot" }
	end
	return { name = name, at = at, near = near, trail = true, button = nil }
end

local function goHunt(position: Vector3): Stop
	local index = padIndex
	if index and index < #CLIMB then
		local pad = CLIMB[index + 1]
		return { name = "climb", at = Vector3.new(pad.x, pad.top, pad.z), near = 0, trail = false, button = nil }
	end
	if onGround(position) then
		local at = Vector3.new(FIRST_PAD.x, FIRST_PAD.top, FIRST_PAD.z)
		return { name = "start", at = at, near = 6, trail = true, button = nil }
	end
	return { name = "hunt", at = huntGround(position), near = 16, trail = true, button = nil }
end

local function goHome(position: Vector3): Stop
	local home = plot()
	if onGround(position) or (padIndex and padIndex < #CLIMB) then
		-- A critter can't take the Spawn button, so from the stones it's back down on foot.
		local far = home and (home.Position - position).Magnitude > PLOT_FAR
		local quick = far and player:GetAttribute("PlotReady") == true
		return {
			name = if quick then "usePlot" else "plot",
			at = home and home.Position,
			near = 8,
			trail = onGround(position),
			button = if quick then "Plot" else nil,
		}
	end
	return { name = "mailbox", at = mailbox(position), near = 5, trail = true, button = nil }
end

local function goBoard(position: Vector3): Stop
	local home = plot()
	local offset = TrainingConfig.Placement.Offset
	local at = home and home * Vector3.new(offset.X, 0.2, offset.Z)
	return atHub(position, "board", at, 6, true)
end

local function goPad(position: Vector3, layer: number): Stop
	local at: Vector3? = nil
	for _, pad in CollectionService:GetTagged("SkySpring") do
		if pad:IsA("BasePart") and pad:GetAttribute("TargetLayer") == layer then
			at = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
		end
	end
	return atHub(position, "pad", at, 5, false)
end

local function nextStop(id: string, position: Vector3): Stop?
	local c, s = QuestConfig.find(id)
	local step = QuestConfig.Chapters[c :: number].steps[s :: number]
	-- Whatever the step is, a critter in your arms goes home first.
	if player:GetAttribute("Carrying") ~= nil then
		return goHome(position)
	end
	local kind = step.kind
	if kind == "catch" or kind == "deliver" or kind == "pen" then
		return goHunt(position)
	elseif kind == "perfect" then
		return goBoard(position)
	elseif kind == "board" then
		local cost = TrainingConfig.board(step.tier).Cost
		if (player:GetAttribute("Coins") or 0) < cost then
			return { name = "saving", at = nil, near = 0, trail = false, button = nil }
		end
		return goBoard(position)
	elseif kind == "launchTry" then
		return goPad(position, step.layer or 2)
	elseif kind == "reach" then
		local layer = step.layer or 2
		if (player:GetAttribute("Bounce") or 0) < Config.World.Layers[layer].bounce then
			return goBoard(position)
		end
		return goPad(position, layer)
	end
	return nil
end

---------------------------------------------------------------------------------------------
-- What the NPCs say
---------------------------------------------------------------------------------------------

local function sayStep(id: string)
	local lines = GuideConfig.Steps[id]
	local c, s = QuestConfig.find(id)
	if not lines or not c or not s then
		return
	end
	local giver = QuestConfig.Chapters[c].steps[s].giver
	-- Whatever was being said belongs to the step that just ended.
	NpcDialogue.clear()
	-- The quest card and pop-ups are hidden while you train, so say that there's news.
	if player:GetAttribute("Training") == true then
		Toast.show("Step done! Press Stop when you're ready")
	end
	task.delay(GuideConfig.StepDelay, function()
		if sawStep == id then
			NpcDialogue.say(giver, lines, { clear = true })
		end
	end)
end

local function sayStop(name: string)
	local info = GuideConfig.Stops[name]
	if saidStops[name] or not info or not info.lines or NpcDialogue.busy() then
		return
	end
	saidStops[name] = true
	NpcDialogue.say(info.speaker, info.lines)
end

-- "Tap the glowing Spawn button" is old news once it's been tapped.
local function dropStop(name: string)
	local info = GuideConfig.Stops[name]
	if (name == "useSpawn" or name == "usePlot") and info.lines then
		NpcDialogue.drop(info.lines)
	end
end

-- Enough Bounce for the launch, reached in the middle of training: the step isn't done until they
-- launch, so nothing else would tell them.
local saidReady = false
local function sayReady(id: string)
	local c, s = QuestConfig.find(id)
	local step = QuestConfig.Chapters[c :: number].steps[s :: number]
	if step.kind ~= "reach" or player:GetAttribute("Training") ~= true then
		saidReady = false
		return
	end
	local need = Config.World.Layers[step.layer or 2].bounce
	if not saidReady and (player:GetAttribute("Bounce") or 0) >= need then
		saidReady = true
		Toast.show("You can reach " .. Config.World.Layers[step.layer or 2].name .. "! Press Stop and go launch")
	end
end

---------------------------------------------------------------------------------------------
-- The trail on the ground
---------------------------------------------------------------------------------------------

local trailFolder: Folder
local chevrons: { { BasePart } } = {}
local bars: { BasePart } = {}
local barFrames: { CFrame } = {}
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local HIDDEN = CFrame.new(0, -5000, 0)
-- A chevron's two bars, pointing forward (-Z).
local BAR_SIZE = Vector3.new(0.5, 0.12, 1.9)
local LEFT = CFrame.new(-0.55, 0, 0.3) * CFrame.Angles(0, math.rad(-45), 0)
local RIGHT = CFrame.new(0.55, 0, 0.3) * CFrame.Angles(0, math.rad(45), 0)

local route: { Vector3 } = {}
local routeTo: Vector3? = nil
local routeAt = 0
local routing = false

local function buildTrail()
	trailFolder = Instance.new("Folder")
	trailFolder.Name = "GuideTrail"
	trailFolder.Parent = Workspace
	for _ = 1, GuideConfig.Trail.Count do
		local pair = {}
		for _ = 1, 2 do
			local bar = Instance.new("Part")
			bar.Anchored = true
			bar.CanCollide = false
			bar.CanTouch = false
			bar.CanQuery = false
			bar.CastShadow = false
			bar.Material = Enum.Material.Neon
			bar.Color = GuideConfig.Trail.Color
			bar.Size = BAR_SIZE
			bar.CFrame = HIDDEN
			bar.Parent = trailFolder
			table.insert(pair, bar)
			table.insert(bars, bar)
			table.insert(barFrames, HIDDEN)
		end
		table.insert(chevrons, pair)
	end
end

local function hideTrail()
	for i in barFrames do
		barFrames[i] = HIDDEN
	end
	Workspace:BulkMoveTo(bars, barFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The closest point of the route to `position`: distance along it, and distance from it.
local function project(position: Vector3): (number, number)
	local best, bestGap, along = 0, math.huge, 0
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local span = b - a
		local length = span.Magnitude
		if length > 0.01 then
			local t = math.clamp((position - a):Dot(span) / (length * length), 0, 1)
			local gap = ((a + span * t - position) * Vector3.new(1, 0, 1)).Magnitude
			if gap < bestGap then
				best, bestGap = along + t * length, gap
			end
			along += length
		end
	end
	return best, bestGap
end

local function pointAt(distance: number): (Vector3?, Vector3)
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local length = (b - a).Magnitude
		if length > 0.01 then
			if distance <= length then
				return a + (b - a) * (distance / length), (b - a).Unit
			end
			distance -= length
		end
	end
	return nil, Vector3.zAxis
end

local function routeLength(): number
	local length = 0
	for i = 1, #route - 1 do
		length += (route[i + 1] - route[i]).Magnitude
	end
	return length
end

-- The launchpads fire whoever steps on them, so the route goes round every pad but the one it leads
-- to. Each gets an unseen block, a little bigger than it, that PathfindingService counts as very
-- expensive ground. (It only sees blocks with CanQuery on; nothing can touch or stand on these.)
local PAD_MARGIN, PAD_COST = 3, 200
local padAreas: { [string]: BasePart } = {}

local function avoidPad(pad: Instance)
	if not pad:IsA("BasePart") then
		return
	end
	local label = "Launchpad" .. tostring(pad:GetAttribute("TargetLayer"))
	if padAreas[label] then
		return -- streamed out and back in: the block is still there
	end
	local area = Instance.new("Part")
	area.Name = label
	area.Anchored = true
	area.CanCollide = false
	area.CanTouch = false
	area.CastShadow = false
	area.Transparency = 1
	area.Size = Vector3.new(pad.Size.X + PAD_MARGIN, 6, pad.Size.Z + PAD_MARGIN)
	area.CFrame = pad.CFrame * CFrame.new(0, 2, 0)
	local modifier = Instance.new("PathfindingModifier")
	modifier.Label = label
	modifier.Parent = area
	area.Parent = trailFolder
	padAreas[label] = area
end

local function padCosts(to: Vector3): { [string]: number }
	local costs = {}
	for label, area in padAreas do
		local offset = area.CFrame:PointToObjectSpace(to)
		local wanted = math.abs(offset.X) < area.Size.X / 2 and math.abs(offset.Z) < area.Size.Z / 2
		costs[label] = if wanted then 1 else PAD_COST
	end
	return costs
end

-- Finds a new route when the target moved, the player wandered off it, or it's old.
local function refreshRoute(from: Vector3, to: Vector3)
	if routing then
		return
	end
	local moved = routeTo == nil or (routeTo - to).Magnitude > 3
	local age = os.clock() - routeAt
	local _, gap = project(from)
	if not moved and (age < 1.5 or gap < 12) and age < 12 then
		return
	end
	routing = true
	if moved then
		route = {} -- don't keep pointing at the old place
	end
	task.spawn(function()
		local costs = padCosts(to)
		-- Up on an island, well back from the edges and never over a gap: a route along the rim walks
		-- players off it. The hub has gates and steps to get through, so there it hugs and jumps.
		local ways = { { radius = 2, jump = true } }
		if from.Y > ISLAND_Y then
			table.insert(ways, 1, { radius = 5, jump = false })
		end
		local points = { from }
		for _, way in ways do
			local path = PathfindingService:CreatePath({
				AgentRadius = way.radius,
				AgentHeight = 5,
				AgentCanJump = way.jump,
				Costs = costs,
			})
			local ok = pcall(path.ComputeAsync, path, from, to)
			if ok and path.Status == Enum.PathStatus.Success then
				points = {}
				for _, waypoint in path:GetWaypoints() do
					table.insert(points, waypoint.Position)
				end
				break
			end
		end
		table.insert(points, to)
		route, routeTo, routeAt = points, to, os.clock()
		routing = false
	end)
end

local function drawTrail(character: Model, position: Vector3, now: number)
	local look = GuideConfig.Trail
	local along = project(position)
	local last = routeLength() - look.StopShort
	-- Fixed to the route, not to the player, so walking doesn't drag the arrows along.
	local first = along + look.Start
	local phase = (now * look.Speed) % look.Spacing
	local distance = math.floor(first / look.Spacing) * look.Spacing + phase
	if distance < first then
		distance += look.Spacing
	end
	groundParams.FilterDescendantsInstances = { character, trailFolder }
	for i = 1, #chevrons do
		local left, right = HIDDEN, HIDDEN
		local point, direction = nil, Vector3.zAxis
		if distance <= last then
			point, direction = pointAt(distance)
		end
		local hit = point and Workspace:Raycast(point + Vector3.new(0, 5, 0), Vector3.new(0, -16, 0), groundParams)
		if hit then
			local forward = direction - hit.Normal * direction:Dot(hit.Normal)
			if forward.Magnitude > 0.05 then
				-- Terrain grass stands about a stud tall: float over its tips.
				local grassy = hit.Instance:IsA("Terrain") and hit.Material == Enum.Material.Grass
				local at = hit.Position + hit.Normal * (if grassy then 1.3 else 0.15)
				local base = CFrame.lookAt(at, at + forward, hit.Normal)
				left, right = base * LEFT, base * RIGHT
			end
		end
		barFrames[i * 2 - 1], barFrames[i * 2] = left, right
		-- Fainter the farther ahead, by distance, so a running arrow doesn't flicker.
		local fade = math.clamp((distance - first) / (#chevrons * look.Spacing), 0, 1) * 0.7
		chevrons[i][1].Transparency = fade
		chevrons[i][2].Transparency = fade
		distance += look.Spacing
	end
	Workspace:BulkMoveTo(bars, barFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------------------------
-- The pointer and the button glow
---------------------------------------------------------------------------------------------

local DISC = 46
local pointer: Frame
local pointerScale: UIScale
local arrow: Frame
local tag: Frame
local tagText: TextLabel
local glow: Frame
local glowStroke: UIStroke
local buttonArrow: Frame

-- A yellow disc with an arrow on it that points down; turn the frame it returns second.
local function disc(name: string, parent: Instance): (Frame, Frame)
	local frame = UiKit.make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(DISC, DISC),
		BackgroundColor3 = UiKit.GOLD,
		Visible = false,
		Parent = parent,
	})
	UiKit.corner(frame)
	UiKit.stroke(frame, 3, UiKit.WHITE)
	local face = UiKit.icon("arrowDown", DISC - 8, UiKit.INK, nil, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = frame,
	})
	return frame, face
end

local function buildHud()
	-- Over the HUD (but under the pop-up and menus) and over the whole screen, so world points land
	-- where they should. pointerBand keeps it off the quest card.
	local gui = UiKit.screen("GuidePointer", { DisplayOrder = 3, IgnoreGuiInset = true })
	pointer, arrow = disc("Pointer", gui)
	pointerScale = UiKit.make("UIScale", { Parent = pointer })
	tag = UiKit.make("Frame", {
		Name = "Tag",
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = UiKit.CREAM,
		Parent = pointer,
	})
	UiKit.corner(tag)
	UiKit.stroke(tag, 2, UiKit.WHITE)
	UiKit.make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = tag })
	tagText = UiKit.text({
		Name = "Text",
		TextSize = 15,
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = tag,
	})
	UiKit.onViewport(function(view: Vector2)
		pointerScale.Scale = UiKit.hudScale(view)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- The glow uses the same inset as the button row, so their positions match.
	local glowGui = UiKit.screen("GuideGlow", { DisplayOrder = 3 })
	glow =
		UiKit.make("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = glowGui })
	UiKit.corner(glow)
	glowStroke = UiKit.stroke(glow, 5, UiKit.GOLD)
	local face
	buttonArrow, face = disc("ButtonArrow", glowGui)
	face.Name = "Face"
	glowGui.Parent = player.PlayerGui
end

local tagOnLeft = false

-- The top and bottom of the screen's free middle, for the disc's centre: under the quest card (or the
-- button row without it), over the pop-up when it's showing. `from` and `reach` are how far left and
-- right it and its label go.
local function pointerBand(view: Vector2, half: number, from: number, reach: number): (number, number)
	local inset = GuiService:GetGuiInset().Y
	local playerGui = player.PlayerGui
	local low = inset + 70
	local tracker = playerGui:FindFirstChild("QuestTracker")
	local card = tracker and tracker:FindFirstChild("Holder")
	if
		card
		and card:IsA("GuiObject")
		and card.Visible
		and (tracker :: ScreenGui).Enabled
		and from < card.AbsolutePosition.X + card.AbsoluteSize.X + 8
		and reach > card.AbsolutePosition.X - 8
	then
		low = math.max(low, card.AbsolutePosition.Y + inset + card.AbsoluteSize.Y + 6)
	end
	if UiKit.isPhone(view) then
		-- The menu tiles, which can sit on a second line under the buttons.
		local menu = playerGui:FindFirstChild("MenuDock")
		local dock = menu and menu:FindFirstChild("Dock")
		if dock and dock:IsA("GuiObject") and dock.Visible and reach > dock.AbsolutePosition.X - 8 then
			low = math.max(low, dock.AbsolutePosition.Y + inset + dock.AbsoluteSize.Y + 6)
		end
	end
	low += half + 9
	local high = view.Y - half - 30
	local talk = playerGui:FindFirstChild("NpcDialogue")
	local popup = talk and talk:FindFirstChild("Card")
	if popup and popup:IsA("GuiObject") and popup.Visible then
		high = popup.AbsolutePosition.Y + inset - half - 9
	end
	return low, math.max(low, high)
end

-- The right edge for the disc's centre: left of the Run key on a touch screen.
local function pointerRight(view: Vector2, half: number): number
	local right = view.X - 60
	local hud = player.PlayerGui:FindFirstChild("SprintHud")
	local run = hud and hud:FindFirstChild("Run")
	if run and run:IsA("GuiObject") and run.Visible then
		right = math.min(right, run.AbsolutePosition.X - half - 12)
	end
	return right
end

local function drawPointer(root: BasePart, now: number)
	local camera = Workspace.CurrentCamera
	local target = stop
	if not camera or not target or not target.at then
		pointer.Visible = false
		return
	end
	local distance = (target.at - root.Position).Magnitude
	if distance < target.near then
		pointer.Visible = false
		return
	end
	local bob = if UiKit.reducedMotion() then 0 else math.sin(now * 5) * 4
	local view = camera.ViewportSize
	local half = DISC / 2 * pointerScale.Scale
	local lift = Vector3.new(0, if target.name == "climb" then 1.5 else 5, 0)
	local seen = camera:WorldToViewportPoint(target.at + lift)
	-- 125: past the menu tiles down the left side.
	local leftEdge, rightEdge = 125, pointerRight(view, half)
	local x = if seen.Z > 0 then math.clamp(seen.X, leftEdge, rightEdge) else rightEdge
	local label = tag.AbsoluteSize.X + 8
	local low, high = pointerBand(
		view,
		half,
		x - half - (if tagOnLeft then label else 0),
		x + half + (if tagOnLeft then 0 else label)
	)
	local lowest, highest = Vector2.new(leftEdge, low), Vector2.new(rightEdge, high)

	local place: Vector2
	local way = Vector2.new(0, 1) -- the way the arrow points; y is down
	if seen.Z > 0 then
		-- Just over the target, or as near to that as the HUD leaves room for.
		local spot = Vector2.new(seen.X, seen.Y - half - 4)
		place = Vector2.new(math.clamp(spot.X, lowest.X, highest.X), math.clamp(spot.Y, lowest.Y, highest.Y))
		local toTarget = Vector2.new(seen.X, seen.Y) - place
		if (place - spot).Magnitude > half * 0.6 and toTarget.Magnitude > 1 then
			way = toTarget.Unit
		end
	else
		-- Behind the camera: at the side to turn to.
		local side = camera.CFrame:PointToObjectSpace(target.at)
		local toRight = side.X >= 0
		place = Vector2.new(if toRight then highest.X else lowest.X, (low + high) / 2)
		way = Vector2.new(if toRight then 1 else -1, 0)
	end
	pointer.Visible = true
	pointer.Position = UDim2.fromOffset(place.X + way.X * bob, place.Y + way.Y * bob)
	-- The icon points down at rotation 0.
	arrow.Rotation = math.deg(math.atan2(way.Y, way.X)) - 90
	-- The label sits beside the disc, on the side with more room. It changes sides only well past the
	-- middle, where the disc spends most of its time.
	local past = place.X - view.X / 2
	if math.abs(past) > view.X * 0.12 then
		tagOnLeft = past > 0
	end
	local onLeft = tagOnLeft
	tag.AnchorPoint = Vector2.new(if onLeft then 1 else 0, 0.5)
	tag.Position = UDim2.new(if onLeft then 0 else 1, if onLeft then -8 else 8, 0.5, 0)
	local words = GuideConfig.Stops[target.name].label
	tag.Visible = words ~= ""
	tagText.Text = if target.name == "climb" then words else string.format("%s · %dm", words, math.ceil(distance / 3))
end

local function drawGlow(now: number)
	local target = stop
	local row = player.PlayerGui:FindFirstChild("TeleportHud")
	row = row and row:FindFirstChild("Row")
	local button = target and target.button and row and row:FindFirstChild(target.button)
	if not button or not button:IsA("GuiObject") or not (row :: Frame).Visible then
		glow.Visible = false
		buttonArrow.Visible = false
		return
	end
	local wave = if UiKit.reducedMotion() then 0.5 else (math.sin(now * GLOW_SPEED) + 1) / 2
	local position, size = button.AbsolutePosition, button.AbsoluteSize
	local middle = position + size / 2
	glow.Visible = true
	glow.Position = UDim2.fromOffset(middle.X, middle.Y)
	glow.Size = UDim2.fromOffset(size.X + 6 + wave * 8, size.Y + 6 + wave * 8)
	glowStroke.Transparency = wave * 0.5
	-- An arrow beside the row: left of Plot, right of Spawn, where the screen is wide enough.
	local camera = Workspace.CurrentCamera
	buttonArrow.Visible = camera ~= nil and camera.ViewportSize.X >= 800
	local onLeft = target.button == "Plot"
	local gap = DISC / 2 + 10 + wave * 6
	buttonArrow.Position = UDim2.fromOffset(if onLeft then position.X - gap else position.X + size.X + gap, middle.Y);
	(buttonArrow:FindFirstChild("Face") :: Frame).Rotation = if onLeft then -90 else 90
end

---------------------------------------------------------------------------------------------
-- Running it
---------------------------------------------------------------------------------------------

-- Works out the stop. `quiet` when something else has the screen.
local function think()
	local _, root, humanoid = body()
	local id = guidedStep()
	if not id or not root or not humanoid or not SettingsConfig.isOn(player, "GuideArrows") then
		stop = nil
		if sawStep and not id then
			sawStep = nil
		end
		return
	end
	if id ~= sawStep then
		sawStep = id
		sayStep(id)
	end
	trackPad(root.Position, humanoid)
	sayReady(id)
	local camera = Workspace.CurrentCamera
	if
		player:GetAttribute("Training") == true
		or player:GetAttribute("InFlight") ~= nil
		or root.Position.Y > FLOOR_TOP
		or (camera and camera.CameraType == Enum.CameraType.Scriptable)
	then
		stop = nil
		return
	end
	stop = nextStop(id, root.Position)
end

function GuideArrows.start()
	QuestHud.onState(function(state)
		main = state.main
	end)
	buildTrail()
	buildHud()
	CollectionService:GetInstanceAddedSignal("SkySpring"):Connect(avoidPad)
	for _, pad in CollectionService:GetTagged("SkySpring") do
		avoidPad(pad)
	end

	local sinceThink = 0
	local stopSince = 0
	local lastName: string? = nil
	local trailShown = false
	RunService.RenderStepped:Connect(function(dt)
		sinceThink += dt
		if sinceThink >= THINK_EVERY then
			sinceThink = 0
			think()
			local name = if stop then stop.name else nil
			if name ~= lastName then
				if lastName then
					dropStop(lastName)
				end
				lastName = name
				stopSince = os.clock()
				player:SetAttribute("GuideStop", name)
			end
			-- Said once the player has settled there, and after the step's own lines.
			if name and os.clock() - stopSince > GuideConfig.StepDelay + 0.5 then
				local _, here = body()
				local at = stop and stop.at
				local far = name == "hunt" and at and here and (at - here.Position).Magnitude > HUNT_TALK
				if not far then
					sayStop(name)
				end
			end
		end

		local character, root = body()
		local target = stop
		local now = os.clock()
		if not character or not root or not target then
			pointer.Visible = false
			drawGlow(now)
			if trailShown then
				trailShown = false
				hideTrail()
			end
			return
		end
		drawPointer(root, now)
		drawGlow(now)
		local at = target.at
		if at and target.trail and (at - root.Position).Magnitude > target.near then
			trailShown = true
			refreshRoute(root.Position, at)
			drawTrail(character, root.Position, now)
		elseif trailShown then
			trailShown = false
			hideTrail()
		end
	end)
end

return GuideArrows
