--[[
	PenService: the showcase pen beside each nest plot, where a player shows off a few of the
	critters they own (Config.Pen).

	- The pen: a fenced yard just off the plot's right-hand edge (as you face the plaza), with a
	  sign at its front. Its size, look and slot count come from the owner's pen tier
	  (Config.Pen.Tiers, saved as data.penTier; an empty plot shows Config.Pen.BaseTier). The
	  graybox pen is built here, and rebuilt when the plot's owner (or their tier) changes; it
	  carries the attribute PenTier. If the plot already has a Model named CritterPen with a
	  PenFloor part and no PenTier attribute (the art pass), that one is used as it is, whatever
	  the tier. The sign shows the owner's name. The owner picks the pen's critters in the
	  Critters menu (CritterMenu, the "Critters" button on screen), from anywhere.
	- Slots: the tier's Slots. Each holds a critter id from the owner's collection
	  (CritterInventory) or 0. The slots are saved (PlayerData: data.pen), so the pen is back as
	  it was when the owner rejoins. With Config.Pen.AutoFill, a newly delivered critter takes an
	  empty slot by itself. The owner adds and removes critters through Remotes.CritterPen; the
	  server checks they own the critter and that a slot is free.
	- The critters: a copy of the species' own model (ReplicatedStorage.CritterModels, shared by
	  CritterModels; Puff if it has none) at the critter's size (capped at
	  Config.Pen.DisplayScale) and mutation colours, tagged "Critter" so CritterMotion makes it
	  wander, nap and react to petting on every player's device. Each slot is a cell of the yard;
	  the critter's WanderRadius keeps it inside its cell, so critters stay apart and inside the
	  fence. The room it needs is measured for any heading and for lying down (Ribboneel). A
	  critter too big to walk at least MIN_WANDER studs in its cell is shrunk until it can.
	- The pen's critters are taken away when its owner leaves (their choice stays in the save).

	Remotes.CritterPen (RemoteFunction), from the owner's device (the Critters menu):
	  ("list")         -> state
	  ("toggle", id)   -> state, after putting the critter in the pen or taking it out
	  ("swap", inId, outId) -> state, after putting inId in outId's slot (pen full)
	  ("best")         -> state, after filling the pen with the critters that earn the most
	  ("sell", id, n)  -> state, after selling n spare critters of that kind (TradeService)
	  ("combine", id)  -> state, after trying to combine that kind; state.combined says how it went
	                     (TradeService.CombineResult), nil if it couldn't be tried
	  state = { loading = true } until the save has loaded, then
	          { slots = n, pen = { id or 0, ... }, owned = n, max = n,
	            critters = { { id, species, name, size, mutation, zone, stray, income }, ... }, message = string? }
	Remotes.CritterPenChanged (RemoteEvent) tells the owner's device to refresh an open menu.

	Studio: set the Workspace attribute PenGive (e.g. "Giant Galaxy", "Tiny none Ribboneel") to give
	every player that critter, as if delivered (Puff unless a species is named). PenTier (a number)
	sets every player's pen tier, saved. Both clear themselves.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Income = require(ReplicatedStorage.Shared.Income)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Species = require(ReplicatedStorage.Shared.Species)
local CritterInventory = require(script.Parent.CritterInventory)
local HuntService = require(script.Parent.HuntService)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.PlotService)
local TradeService = require(script.Parent.TradeService)

local PenService = {}

local PEN_NAME = "CritterPen"
local RAIL_THICKNESS = 0.3
local POST_WIDTH = 0.5
local EDGE_MARGIN = 0.4 -- studs kept between a critter and the fence or the next cell
local MIN_WANDER = 1.5 -- a big critter is shrunk until it has at least this far to walk, studs

type PenState = {
	models: { [number]: Model }, -- slot -> model
	lastChange: number,
}

local pens: { [Player]: PenState } = {}
-- The plot whose sign shows each player's name (PlotService forgets it as they leave).
local signPlots: { [Player]: BasePart } = {}
local changedRemote: RemoteEvent

local function getPen(player: Player): PenState
	local pen = pens[player]
	if not pen then
		pen = { models = {}, lastChange = 0 }
		pens[player] = pen
	end
	return pen
end

-- The saved slots (data.pen), or nil until the player's save has loaded.
local function slotsOf(player: Player): { number }?
	local data = PlayerData.get(player)
	return if data and CritterInventory.ready(player) then data.pen else nil
end

-- The player's pen tier number (a valid index into Config.Pen.Tiers).
local function tierIndexOf(player: Player): number
	local data = PlayerData.get(player)
	local tier = data and tonumber(data.penTier) or Config.Pen.BaseTier
	return math.clamp(math.floor(tier), 1, #Config.Pen.Tiers)
end

-- Makes a loaded pen fit the tier's slot count and hold only critters the player still owns, once each.
local function sanitize(player: Player, data: PlayerData.Data)
	data.penTier = tierIndexOf(player)
	local slots = {}
	local seen = {}
	for i = 1, Config.penSlots(data.penTier, data.penExtra) do
		local id = data.pen[i]
		if type(id) == "number" and id ~= 0 and not seen[id] and CritterInventory.get(player, id) then
			slots[i] = id
			seen[id] = true
		else
			slots[i] = 0
		end
	end
	data.pen = slots
end

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

-- A straight run of fence from `a` to `b` (points on the floor's top), with posts and two rails.
local function fenceRun(parent: Instance, a: Vector3, b: Vector3, height: number, look)
	local length = (b - a).Magnitude
	local along = CFrame.lookAt(a, b)
	local posts = math.max(1, math.ceil(length / look.PostSpacing))
	for i = 0, posts do
		local at = along * CFrame.new(0, height / 2, -length * i / posts)
		part({
			Name = "Post",
			Size = Vector3.new(POST_WIDTH, height, POST_WIDTH),
			CFrame = at,
			Color = look.Fence,
			Parent = parent,
		})
	end
	for _, y in { height * 0.4, height * 0.85 } do
		part({
			Name = "Rail",
			Size = Vector3.new(RAIL_THICKNESS, RAIL_THICKNESS, length),
			CFrame = along * CFrame.new(0, y, -length / 2),
			Color = look.Fence,
			Parent = parent,
		})
	end
end

-- The graybox pen for pen tier `tierIndex`: floor, fence on four sides, and a sign at the front
-- (toward the plaza).
local function buildPen(plot: BasePart, tierIndex: number): Model
	local cfg = Config.penTier(tierIndex)
	local look = cfg.Look
	local pen = Instance.new("Model")
	pen.Name = PEN_NAME
	pen.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	pen:SetAttribute("PenTier", tierIndex)

	local width, depth = cfg.Size.X, cfg.Size.Y
	local centerX = plot.Size.X / 2 + Config.Pen.Gap + width / 2
	local floorCf = plot.CFrame * CFrame.new(centerX, 0, Config.Pen.BackShift)
	local floor = part({
		Name = "PenFloor",
		Size = Vector3.new(width, plot.Size.Y, depth),
		CFrame = floorCf,
		Color = look.Floor,
		Material = look.FloorMaterial,
		Parent = pen,
	})

	local fence = Instance.new("Folder")
	fence.Name = "Fence"
	fence.Parent = pen
	local top = floorCf * CFrame.new(0, floor.Size.Y / 2, 0)
	local hw, hd = width / 2, depth / 2
	local corners = {
		top * Vector3.new(-hw, 0, -hd),
		top * Vector3.new(hw, 0, -hd),
		top * Vector3.new(hw, 0, hd),
		top * Vector3.new(-hw, 0, hd),
	}
	for i = 1, 4 do
		fenceRun(fence, corners[i], corners[i % 4 + 1], cfg.FenceHeight, look)
	end

	-- Sign on two legs, just outside the front fence, facing the plaza.
	local signCf = top * CFrame.new(0, cfg.FenceHeight + 1.6, -hd - 0.8)
	local sign = part({
		Name = "PenSign",
		Size = Vector3.new(6, 2.2, 0.3),
		CFrame = signCf,
		Color = look.Sign,
		Parent = pen,
	})
	for _, x in { -2.4, 2.4 } do
		local legHeight = cfg.FenceHeight + 1.6
		part({
			Name = "SignLeg",
			Size = Vector3.new(0.3, legHeight, 0.3),
			CFrame = top * CFrame.new(x, legHeight / 2, -hd - 0.8),
			Color = look.Sign,
			Parent = pen,
		})
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front -- -Z: toward the plaza
	gui.PixelsPerStud = 40
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = "Showcase"
	label.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.12, 0)
	padding.PaddingBottom = UDim.new(0.12, 0)
	padding.Parent = gui
	gui.Parent = sign

	pen.Parent = plot
	return pen
end

local function penOf(plot: BasePart): Model?
	local pen = plot:FindFirstChild(PEN_NAME)
	return if pen and pen:IsA("Model") then pen else nil
end

-- Makes the plot's pen the one for `tierIndex`: an art-pass pen (no PenTier attribute) stays as it
-- is; a graybox pen of another tier is replaced. Returns the pen and whether it was (re)built, which
-- takes any critters in it away.
local function ensurePen(plot: BasePart, tierIndex: number): (Model, boolean)
	local pen = penOf(plot)
	local built = false
	local isArt = pen ~= nil and pen:FindFirstChild("PenFloor") ~= nil and pen:GetAttribute("PenTier") == nil
	if not isArt and not (pen and pen:GetAttribute("PenTier") == tierIndex and pen:FindFirstChild("PenFloor")) then
		if pen then
			pen:Destroy()
		end
		pen = buildPen(plot, tierIndex)
		built = true
	end
	local model = pen :: Model
	local critters = model:FindFirstChild("Critters") or Instance.new("Folder")
	critters.Name = "Critters"
	critters.Parent = model
	return model, built
end

local function setSignText(plot: BasePart, text: string)
	local pen = penOf(plot)
	local sign = pen and pen:FindFirstChild("PenSign")
	local gui = sign and sign:FindFirstChild("SignGui")
	local label = gui and gui:FindFirstChild("Title") :: TextLabel?
	if label then
		label.Text = text
	end
end

-- The yard cell for slot `i` of `n`: its centre on the floor's top, and its size.
local function cellFor(floor: BasePart, i: number, n: number): (CFrame, Vector2)
	local cols = math.ceil(math.sqrt(n))
	local rows = math.ceil(n / cols)
	local width, depth = floor.Size.X - 2 * EDGE_MARGIN, floor.Size.Z - 2 * EDGE_MARGIN
	local cw, cd = width / cols, depth / rows
	local col = (i - 1) % cols
	local row = (i - 1) // cols
	local top = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
	local center = top * CFrame.new(-width / 2 + cw * (col + 0.5), 0, -depth / 2 + cd * (row + 0.5))
	return center, Vector2.new(cw, cd)
end

-- The model a species is shown with: its own (shared by CritterModels), else Puff.
local function templateFor(species: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("CritterModels")
	local model = folder and folder:FindFirstChild(species)
	if model and model:IsA("Model") then
		return model
	end
	return HuntService.template()
end

-- The world-axis box around a model's visible parts (an invisible RootPart, half under the
-- ground, is left out).
local function worldBounds(model: Model): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local half = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = d.CFrame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
			end
		end
	end
	return lo, hi
end

-- How far a critter can reach from its pivot sideways, whichever way it faces, standing or lying
-- down (Ribboneel lies flat, so its height becomes length): the half-diagonal of its widest pose,
-- plus Config.Pen.PoseRoom for leaning gaits (Fluffkin's crawl) and outlines.
local function reachOf(size: Vector3): number
	local long = math.max(size.Y, size.Z)
	return math.sqrt(size.X * size.X + long * long) / 2 * Config.Pen.PoseRoom
end

-- Moves a model's pivot to `pivot` without moving its parts.
local function setPivot(model: Model, pivot: CFrame)
	if model.PrimaryPart then
		model.PrimaryPart.PivotOffset = model.PrimaryPart.CFrame:ToObjectSpace(pivot)
	else
		model.WorldPivot = pivot
	end
end

local function makeCritter(owner: Player, record: CritterInventory.Record, home: CFrame, cell: Vector2): Model?
	local template = templateFor(record.species)
	if not template then
		return nil
	end
	local model = template:Clone()
	model.Name = record.species .. "_" .. record.id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("BillboardGui") then
			d:Destroy() -- the showcase's species label: the pen adds its own nameplate
		end
	end

	-- Size: a share of the critter's true size (Config.Pen.DisplayScale). One that only just
	-- overflows its cell is shrunk a little to walk around it; one far too big for it (Massive and
	-- up) keeps its size and stands still in the middle, towering over the fence. Players walk
	-- through those, so a 90-stud Titanic doesn't wall off the plots.
	local scale = math.min(CritterRoll.SIZES[record.size].scale * Config.Pen.DisplayScale, Config.Pen.MaxDisplayScale)
	model:ScaleTo(template:GetScale() * scale)
	local cellMin = math.min(cell.X, cell.Y)
	local lo, hi = worldBounds(model)
	local reach = reachOf(hi - lo)
	local room = cellMin / 2 - EDGE_MARGIN - MIN_WANDER
	local oversized = false
	if reach > room and room > 0 then
		if reach <= room * Config.Pen.FitShrinkUpTo then
			model:ScaleTo(model:GetScale() * room / reach)
			lo, hi = worldBounds(model)
			reach = reachOf(hi - lo)
		else
			oversized = true
		end
	end
	if oversized then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
	end
	CritterRoll.applyMutation(model, record.mutation)

	-- Pivot on the ground under its centre, upright and facing world -Z, as CritterMotion expects;
	-- it picks its own heading from there.
	local rotation = model:GetPivot().Rotation
	model:PivotTo(CFrame.new(home.Position) * rotation)
	lo, hi = worldBounds(model)
	local ground = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	setPivot(model, CFrame.new(ground) * rotation)
	model:PivotTo(CFrame.new(home.Position) * rotation)
	local extents = hi - lo
	local radius = cellMin / 2 - reach - EDGE_MARGIN
	if radius >= 0.8 and not oversized then
		model:SetAttribute("WanderRadius", radius)
	else
		model:SetAttribute("Wander", false)
	end
	model:SetAttribute("CritterId", record.id)
	model:SetAttribute("CritterSize", record.size)
	-- Whose it is, so each player's Settings can hide their own or other players' critters.
	model:SetAttribute("OwnerUserId", owner.UserId)

	-- Nameplate over its head (on the body, so it moves with it).
	local body
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and string.find(d.Name, "Body") then
			body = d
			break
		end
	end
	if body then
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Nameplate"
		billboard.Size = UDim2.fromOffset(150, 26)
		billboard.StudsOffsetWorldSpace = Vector3.new(0, extents.Y * 0.6 + 0.6, 0)
		billboard.MaxDistance = math.max(45, extents.Y * 3)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = CritterInventory.describe(record)
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = if record.mutation
			then Color3.fromHex(CritterRoll.MUTATIONS[record.mutation].callout)
			else Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.3
		label.Parent = billboard
		billboard.Parent = body
	end

	model:AddTag("Critter")
	return model
end

-- Makes the pen's critters match its slots: only slots whose critter changed are rebuilt, so the
-- others keep wandering.
local function render(player: Player)
	local pen = getPen(player)
	local slots = slotsOf(player)
	local plot = PlotService.getPlot(player)
	if not plot then
		return
	end
	local model, rebuilt = ensurePen(plot, tierIndexOf(player))
	if rebuilt then
		-- the old pen took its critters with it
		pen.models = {}
		setSignText(plot, player.DisplayName .. "'s pen")
	end
	local floor = model:FindFirstChild("PenFloor") :: BasePart?
	local folder = model:FindFirstChild("Critters")
	if not (slots and floor and folder) then
		return
	end
	for i, critter in pen.models do
		if i > #slots then
			critter:Destroy()
			pen.models[i] = nil
		end
	end
	for i, id in slots do
		local current = pen.models[i]
		local record = id ~= 0 and CritterInventory.get(player, id)
		-- A critter keeps its id when a combine makes it bigger, so its size is checked too.
		if
			current
			and (
				current:GetAttribute("CritterId") ~= id
				or current.Parent ~= folder
				or not record
				or current:GetAttribute("CritterSize") ~= record.size
			)
		then
			current:Destroy()
			pen.models[i] = nil
			current = nil
		end
		if record and not current then
			local home, cell = cellFor(floor, i, #slots)
			local critter = makeCritter(player, record, home, cell)
			if critter then
				critter.Parent = folder
				pen.models[i] = critter
			end
		end
	end
end

local function clear(player: Player)
	local pen = pens[player]
	if pen then
		for _, model in pen.models do
			model:Destroy()
		end
		pen.models = {}
	end
end

local function stateFor(player: Player, message: string?)
	local slots = slotsOf(player)
	if not slots then
		return { loading = true }
	end
	local critters = {}
	for _, record in CritterInventory.list(player) do
		table.insert(critters, {
			id = record.id,
			species = record.species,
			name = CritterInventory.describe(record),
			size = record.size,
			mutation = record.mutation,
			zone = record.zone,
			stray = record.stray,
			income = Income.perSecond(record),
			bought = record.bought,
		})
	end
	return {
		slots = #slots,
		pen = table.clone(slots),
		owned = #critters,
		max = Config.Save.MaxCritters,
		critters = critters,
		message = message,
	}
end

local function toggle(player: Player, id: number): string?
	local slots = slotsOf(player)
	if not slots then
		return "Still loading your critters..."
	end
	local slot = table.find(slots, id)
	if slot then
		slots[slot] = 0
	else
		if not CritterInventory.get(player, id) then
			return "You don't have that critter"
		end
		local free = table.find(slots, 0)
		if not free then
			return "The pen is full"
		end
		slots[free] = id
	end
	render(player)
	return nil
end

-- Puts critter inId in the pen in place of critter outId (the pen is full). One step, so the
-- pen never shows a gap, and the menu's swap picker needs one call.
local function swap(player: Player, inId: number, outId: number): string?
	local slots = slotsOf(player)
	if not slots then
		return "Still loading your critters..."
	end
	if table.find(slots, inId) then
		return nil
	end
	local slot = table.find(slots, outId)
	if not slot then
		return "That critter isn't in your pen"
	end
	if not CritterInventory.get(player, inId) then
		return "You don't have that critter"
	end
	slots[slot] = inId
	render(player)
	return nil
end

-- Fills the pen with the owner's highest earners (Income.bestPen). One step, one render.
local function equipBest(player: Player): string?
	local slots = slotsOf(player)
	if not slots then
		return "Still loading your critters..."
	end
	local critters = CritterInventory.list(player)
	if #critters == 0 then
		return "Catch a critter first"
	end
	local best, changed = Income.bestPen(critters, slots)
	if not changed then
		return "Your best critters are already in the pen"
	end
	for i, id in best do
		slots[i] = id
	end
	render(player)
	return nil
end

local function isId(value: unknown): boolean
	return type(value) == "number" and value == value // 1
end

local function onInvoke(player: Player, action: unknown, id: unknown, outId: unknown)
	if action == "list" then
		return stateFor(player)
	elseif action == "toggle" then
		if type(id) ~= "number" or id ~= id // 1 then
			return stateFor(player, "Something went wrong")
		end
		local pen = getPen(player)
		local now = os.clock()
		if now - pen.lastChange < Config.Pen.ChangeCooldown then
			return stateFor(player)
		end
		pen.lastChange = now
		return stateFor(player, toggle(player, id))
	elseif action == "swap" then
		if not (isId(id) and isId(outId)) then
			return stateFor(player, "Something went wrong")
		end
		local pen = getPen(player)
		local now = os.clock()
		if now - pen.lastChange < Config.Pen.ChangeCooldown then
			return stateFor(player)
		end
		pen.lastChange = now
		return stateFor(player, swap(player, id :: number, outId :: number))
	elseif action == "best" then
		local pen = getPen(player)
		local now = os.clock()
		if now - pen.lastChange < Config.Pen.ChangeCooldown then
			return stateFor(player)
		end
		pen.lastChange = now
		return stateFor(player, equipBest(player))
	elseif action == "sell" or action == "combine" then
		if not isId(id) or (action == "sell" and not isId(outId)) then
			return stateFor(player, "Something went wrong")
		end
		if not slotsOf(player) then
			return stateFor(player)
		end
		local pen = getPen(player)
		local now = os.clock()
		if now - pen.lastChange < Config.Pen.ChangeCooldown then
			return stateFor(player)
		end
		pen.lastChange = now
		if action == "sell" then
			return stateFor(player, (TradeService.sell(player, id :: number, outId :: number)))
		end
		local combined, problem = TradeService.combine(player, id :: number)
		if combined then
			render(player)
		end
		local state: any = stateFor(player, problem)
		state.combined = combined
		return state
	end
	return nil
end

local function onAdded(player: Player, record: CritterInventory.Record)
	local slots = slotsOf(player)
	if slots and Config.Pen.AutoFill then
		local free = table.find(slots, 0)
		if free then
			slots[free] = record.id
			render(player)
		end
	end
	changedRemote:FireClient(player)
end

-- After a slot was bought: fits the pen to the new count and redraws it. The yard's cells change
-- size with the count, so every critter is placed again.
function PenService.refresh(player: Player)
	local data = PlayerData.get(player)
	if not data or not CritterInventory.ready(player) then
		return
	end
	sanitize(player, data)
	clear(player)
	render(player)
	changedRemote:FireClient(player)
end

local function plotsFolder(): Instance?
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	return hub and hub:FindFirstChild("NestPlots")
end

-- Studio only: Workspace attribute PenGive gives every player that critter.
local function watchPenGive()
	local rng = Random.new()
	workspace:GetAttributeChangedSignal("PenGive"):Connect(function()
		local text = workspace:GetAttribute("PenGive")
		if type(text) ~= "string" or text == "" then
			return
		end
		workspace:SetAttribute("PenGive", nil)
		local force = HuntService.parseForce(text)
		local species = "Puff"
		for word in string.gmatch(string.lower(text), "%a+") do
			for _, floor in Species.FLOORS do
				for _, info in floor.species do
					if string.lower(info.name) == word then
						species = info.name
					end
				end
			end
		end
		for _, player in Players:GetPlayers() do
			CritterInventory.add(player, CritterRoll.roll(rng, species, 1, force))
		end
	end)
end

-- Studio only: Workspace attribute PenTier sets every player's pen tier (saved) and rebuilds pens.
local function watchPenTier()
	workspace:GetAttributeChangedSignal("PenTier"):Connect(function()
		local tier = tonumber(workspace:GetAttribute("PenTier"))
		if not tier then
			return
		end
		workspace:SetAttribute("PenTier", nil)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data and CritterInventory.ready(player) then
				data.penTier = tier
				sanitize(player, data)
				render(player)
				changedRemote:FireClient(player)
				print(string.format("[PenService] %s pen tier %d", player.Name, data.penTier))
			end
		end
	end)
end

function PenService.start(remotes: Folder)
	local folder = plotsFolder()
	if folder then
		for _, plot in folder:GetChildren() do
			if plot:IsA("BasePart") and plot:GetAttribute("PlotIndex") then
				ensurePen(plot, Config.Pen.BaseTier)
			end
		end
	else
		warn("[PenService] no Workspace.Graybox.Hub.NestPlots: no critter pens")
	end

	local remote = Instance.new("RemoteFunction")
	remote.Name = "CritterPen"
	remote.OnServerInvoke = onInvoke
	remote.Parent = remotes
	changedRemote = Instance.new("RemoteEvent")
	changedRemote.Name = "CritterPenChanged"
	changedRemote.Parent = remotes

	CritterInventory.Added:Connect(onAdded)
	-- Registered after CritterInventory.start, so the player's critters are indexed by now.
	PlayerData.onLoaded(function(player, data)
		sanitize(player, data)
		render(player)
		changedRemote:FireClient(player)
	end)

	local function onPlayer(player: Player)
		local function refreshSign()
			local plot = PlotService.getPlot(player)
			if plot then
				signPlots[player] = plot
				setSignText(plot, player.DisplayName .. "'s pen")
			end
			render(player)
		end
		player:GetAttributeChangedSignal("PlotIndex"):Connect(refreshSign)
		refreshSign()
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local plot = signPlots[player]
		clear(player)
		pens[player] = nil
		signPlots[player] = nil
		if plot then
			ensurePen(plot, Config.Pen.BaseTier)
			setSignText(plot, "Showcase")
		end
	end)

	if RunService:IsStudio() then
		watchPenGive()
		watchPenTier()
	end
end

return PenService
