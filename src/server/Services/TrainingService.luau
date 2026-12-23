--[[
	TrainingService: Springboard training (design-plan.md §4 "Springboard training").

	Every nest plot has a springboard on it (TrainingConfig.Placement). An empty plot shows the
	Wooden Board; a player's plot shows their own tier, saved as data.boardTier. The board's
	"Train" prompt starts the timing mini game for the plot's owner (src/client/Ui/TrainingGame);
	every hit gives Bounce through SkySpringService.setBounce. Buying the next tier spends Coins
	through EconomyService and rebuilds the board in its new look.

	Each tier's look is a mesh model in ServerStorage.Springboards, named by TrainingConfig's
	Model (docs/springboard-models.md). Its MeshParts carry a Group attribute (Base, Spring, Pad,
	Spin, Orbit, Glow, Needle) that src/client/Visuals/SpringboardMotion animates. If a model is
	missing, the board is built from parts instead (Look.Kind). Either way the board model gets an
	invisible "Deck" part to stand on and hold the Train prompt, and a DeckHeight attribute.

	The game state (TrainingConfig.State) runs on both sides from the same seed. The client plays
	it and reports each tap with the hand's angle; the server keeps its own copy, moved on by its
	own clock, and only believes a tap whose angle is within TrainingConfig.Game.Tolerance seconds
	of travel of where its copy says the hand is. The server owns the streak and the Bounce: a
	tap it doesn't believe is ignored and the client is put back in step.

	Remote: ReplicatedStorage.Remotes.Training (RemoteEvent), both ways.
	  client -> server  ("tap", angle) | ("pass", angle) | ("stop") | ("upgrade")
	  server -> client  ("start", snapshot) | ("result", snapshot) | ("stop", reason?)
	                    | ("board", info) | ("refused", text)

	Player attributes: Training (true while training), BoardTier.
	Studio: set the Workspace attribute BoardTier (a number) to set every player's board tier, and
	TrainStart (anything) to start everyone training. The client's TrainAutoplay plays for you.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Income = require(ReplicatedStorage.Shared.Income)
local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)
local EconomyService = require(script.Parent.EconomyService)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.PlotService)
local QuestEvents = require(script.Parent.QuestEvents)
local SkySpringService = require(script.Parent.SkySpringService)

local TrainingService = {}

local BOARD_NAME = "Springboard"

type Session = {
	state: TrainingConfig.State,
	clock: number, -- server time the state was last moved to
	lastHit: number,
	lockUntil: number,
	plot: BasePart,
	hits: number,
	perfects: number,
	gained: number,
	auto: boolean, -- Auto bounce on: taps are ignored and the server bounces for them
	autoNext: number,
	autoCarry: number, -- Bounce owed below 1 (auto hits can be worth half a point)
}

local sessions: { [Player]: Session } = {}
local boardPlots: { [Player]: BasePart } = {}
local remote: RemoteEvent
local toastRemote: RemoteEvent?

local function toast(player: Player, text: string)
	if toastRemote then
		toastRemote:FireClient(player, text)
	end
end

local function tierOf(player: Player): number
	local data = PlayerData.get(player)
	local _, n = TrainingConfig.board(data and data.boardTier or 1)
	return n
end

-- The 2x Training pass (ShopService sets the attribute).
local function boost(player: Player): number
	return tonumber(player:GetAttribute("TrainingMultiplier")) or 1
end

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	for key, value in props do
		if key ~= "Shape" and key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	p.Parent = props.Parent
	return p
end

--[[
	Builds a board model. `base` is the centre of the board's footprint at plot level, facing the
	plaza. Every look has a "Deck" part (the top you stand on) and a "Sign" part holding the label.
]]
local function boardTemplate(board): Model?
	local folder = ServerStorage:FindFirstChild("Springboards")
	local template = folder and board.Model and folder:FindFirstChild(board.Model)
	return if template and template:IsA("Model") then template else nil
end

local function buildBoard(base: CFrame, tierIndex: number): Model
	local board = TrainingConfig.board(tierIndex)
	local look = board.Look
	local place = TrainingConfig.Placement
	local template = boardTemplate(board)
	local w, d = place.Size.X, place.Size.Y
	local h = TrainingConfig.deckHeight(tierIndex, template ~= nil)

	local model = Instance.new("Model")
	model.Name = BOARD_NAME
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("BoardTier", tierIndex)
	model:SetAttribute("DeckHeight", h)

	local deckThickness = 0.5
	local deckCf = base * CFrame.new(0, h - deckThickness / 2, 0)
	local deck: BasePart

	if template then
		-- The Blender-made board. Its pivot is the ground point under its centre, facing -Z (the
		-- plaza). Meshes don't collide: an invisible deck and body do.
		local mesh = template:Clone()
		mesh.Name = "Look"
		mesh:PivotTo(base)
		for name, value in template:GetAttributes() do
			model:SetAttribute(name, value)
		end
		mesh.Parent = model
		deck = part({
			Name = "Deck",
			Size = Vector3.new(w - 1, 0.4, d - 1),
			CFrame = base * CFrame.new(0, h - 0.2, 0),
			Transparency = 1,
			Parent = model,
		})
		part({
			Name = "Body",
			Size = Vector3.new(4, h - 0.4, 4),
			CFrame = base * CFrame.new(0, (h - 0.4) / 2, 0),
			Transparency = 1,
			Parent = model,
		})
	elseif look.Kind == "Trampoline" then
		-- A round mat inside a ring frame, on short legs.
		deck = part({
			Name = "Deck",
			Shape = "Cylinder",
			Size = Vector3.new(0.3, w - 1, w - 1),
			CFrame = base * CFrame.new(0, h - 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = look.Deck,
			Material = look.DeckMaterial,
			Parent = model,
		})
		local segments = 16
		local radius = w / 2 - 0.4
		for i = 1, segments do
			local a = (i - 0.5) / segments * math.pi * 2
			local length = 2 * radius * math.sin(math.pi / segments) + 0.15
			part({
				Name = "Rim",
				Size = Vector3.new(length, 0.6, 0.7),
				CFrame = base * CFrame.Angles(0, -a, 0) * CFrame.new(0, h - 0.1, -radius),
				Color = look.Frame,
				Material = look.FrameMaterial,
				CanCollide = false,
				Parent = model,
			})
		end
		for i = 1, 4 do
			local a = (i - 0.5) / 4 * math.pi * 2
			part({
				Name = "Leg",
				Size = Vector3.new(0.5, h - 0.3, 0.5),
				CFrame = base * CFrame.Angles(0, a, 0) * CFrame.new(0, (h - 0.3) / 2, -radius),
				Color = look.Frame,
				Material = look.FrameMaterial,
				Parent = model,
			})
		end
	else
		deck = part({
			Name = "Deck",
			Size = Vector3.new(w, deckThickness, d),
			CFrame = deckCf,
			Color = look.Deck,
			Material = look.DeckMaterial,
			Parent = model,
		})
		-- A trim strip round the deck's edge.
		for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
			local alongX = side[1] == 0
			part({
				Name = "Trim",
				Size = if alongX then Vector3.new(w + 0.3, 0.3, 0.3) else Vector3.new(0.3, 0.3, d + 0.3),
				CFrame = deckCf * CFrame.new(side[1] * w / 2, deckThickness / 2, side[2] * d / 2),
				Color = look.Accent,
				Material = Enum.Material.Wood,
				CanCollide = false,
				Parent = model,
			})
		end
		local supportHeight = h - deckThickness
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local at = base * CFrame.new(sx * (w / 2 - 0.8), supportHeight / 2, sz * (d / 2 - 0.8))
				if look.Kind == "Coil" then
					-- A spring: stacked rings with a thin core.
					local rings = 4
					for r = 1, rings do
						part({
							Name = "Coil",
							Shape = "Cylinder",
							Size = Vector3.new(0.18, 1.1, 1.1),
							CFrame = base
								* CFrame.new(sx * (w / 2 - 0.8), supportHeight * (r - 0.5) / rings, sz * (d / 2 - 0.8))
								* CFrame.Angles(0, 0, math.rad(90)),
							Color = look.Frame,
							Material = look.FrameMaterial,
							Parent = model,
						})
					end
				else
					part({
						Name = "Post",
						Size = Vector3.new(0.6, supportHeight, 0.6),
						CFrame = at,
						Color = look.Frame,
						Material = look.FrameMaterial,
						Parent = model,
					})
				end
			end
		end
		if look.Kind == "Plank" then
			-- Cross braces under the deck, so it reads as a sturdy wooden stage.
			for sz = -1, 1, 2 do
				part({
					Name = "Brace",
					Size = Vector3.new(w - 1.2, 0.35, 0.35),
					CFrame = base * CFrame.new(0, supportHeight * 0.45, sz * (d / 2 - 0.8)),
					Color = look.Frame,
					Material = look.FrameMaterial,
					CanCollide = false,
					Parent = model,
				})
			end
		end
	end

	-- A sign on a post at the board's front corner (towards the plaza), painted in the board's own
	-- colours (TrainingConfig Boards[i].Sign), with the tier's name and multiplier on both faces.
	local sc = board.Sign or {}
	local plateColor = sc.Plate or look.Accent
	local trimColor = sc.Trim or look.Frame
	part({
		Name = "SignPost",
		Shape = "Cylinder",
		Size = Vector3.new(3, 0.4, 0.4),
		CFrame = base * CFrame.new(-w / 2 - 0.3, 1.5, -d / 2 - 0.3) * CFrame.Angles(0, 0, math.rad(90)),
		Color = sc.Post or look.Frame,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	local plateCf = base * CFrame.new(-w / 2 - 0.3, 3.9, -d / 2 - 0.3)
	part({
		Name = "SignTrim",
		Size = Vector3.new(4.1, 1.9, 0.22),
		CFrame = plateCf,
		Color = trimColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = model,
	})
	local sign = part({
		Name = "Sign",
		Size = Vector3.new(3.8, 1.6, 0.3),
		CFrame = plateCf,
		Color = plateColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = model,
	})
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Label" .. face.Name
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 0
		gui.MaxDistance = 80
		gui.Adornee = sign
		gui.Parent = sign
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "Name"
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromScale(0.05, 0.06)
		nameLabel.Size = UDim2.fromScale(0.9, 0.52)
		nameLabel.Font = Enum.Font.FredokaOne
		nameLabel.TextScaled = true
		nameLabel.TextColor3 = sc.Text or Color3.new(1, 1, 1)
		nameLabel.Text = board.Name
		nameLabel.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = trimColor
		stroke.Thickness = 4
		stroke.Parent = nameLabel
		local multLabel = nameLabel:Clone()
		multLabel.Name = "Multiplier"
		multLabel.Position = UDim2.fromScale(0.2, 0.6)
		multLabel.Size = UDim2.fromScale(0.6, 0.34)
		multLabel.Text = "x" .. Income.format(board.Multiplier) .. " Bounce"
		multLabel.Parent = gui
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TrainPrompt"
	prompt.ActionText = "Train"
	prompt.ObjectText = board.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = deck

	-- The pivot is the footprint's centre at plot level, facing the plaza (the client stands you
	-- on the deck from it).
	model.WorldPivot = base
	return model
end

local function boardBase(plot: BasePart): CFrame
	local place = TrainingConfig.Placement
	return plot.CFrame * CFrame.new(place.Offset.X, plot.Size.Y / 2, place.Offset.Z)
end

local function boardOf(plot: BasePart): Model?
	return plot:FindFirstChild(BOARD_NAME) :: Model?
end

-- The deck top's height above the plot for the board on `plot` now.
local function deckHeightOf(plot: BasePart): number
	local board = boardOf(plot)
	local h = board and board:GetAttribute("DeckHeight")
	return if type(h) == "number" then h else TrainingConfig.Placement.DeckHeight
end

local startTraining: (Player, BasePart) -> ()

-- Makes sure `plot` shows `tierIndex`'s board (rebuilds only when the tier changed).
-- `upgraded` marks a board just bought, so clients grow it in (SpringboardMotion).
local function ensureBoard(plot: BasePart, tierIndex: number, upgraded: boolean?)
	local old = boardOf(plot)
	if old and old:GetAttribute("BoardTier") == tierIndex then
		return
	end
	if old then
		old:Destroy()
	end
	local model = buildBoard(boardBase(plot), tierIndex)
	if upgraded then
		model:SetAttribute("UpgradedAt", Workspace:GetServerTimeNow())
	end
	local prompt = (model:FindFirstChild("Deck") :: BasePart):FindFirstChild("TrainPrompt") :: ProximityPrompt
	prompt.Triggered:Connect(function(player)
		startTraining(player, plot)
	end)
	model.Parent = plot
end

local function boardInfo(player: Player)
	local tier = tierOf(player)
	local board = TrainingConfig.board(tier)
	local nextBoard = TrainingConfig.Boards[tier + 1]
	return {
		tier = tier,
		name = board.Name,
		multiplier = board.Multiplier,
		nextName = nextBoard and nextBoard.Name,
		nextCost = nextBoard and nextBoard.Cost,
		nextMultiplier = nextBoard and nextBoard.Multiplier,
	}
end

local function render(player: Player, upgraded: boolean?)
	local plot = PlotService.getPlot(player)
	local tier = tierOf(player)
	player:SetAttribute("BoardTier", tier)
	if plot then
		boardPlots[player] = plot
		ensureBoard(plot, tier, upgraded)
	end
end

local function snapshot(player: Player, session: Session, extra: { [string]: any }?)
	local state = session.state
	local out = {
		seed = state.seed,
		draws = state.draws,
		angle = state.angle,
		dir = state.dir,
		speed = state.speed,
		streak = state.streak,
		zone = state.zone,
		bounce = SkySpringService.getBounce(player),
		board = boardInfo(player),
	}
	if extra then
		for k, v in extra do
			out[k] = v
		end
	end
	return out
end

local function stopTraining(player: Player, reason: string?)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	player:SetAttribute("Training", nil)
	remote:FireClient(player, "stop", reason)
	print(
		string.format(
			"[Training] %s stopped (%s): %d hits, %d perfect, +%s Bounce",
			player.Name,
			reason or "left",
			session.hits,
			session.perfects,
			Income.format(session.gained)
		)
	)
end

startTraining = function(player: Player, plot: BasePart)
	if sessions[player] then
		return
	end
	if plot:GetAttribute("OwnerUserId") ~= player.UserId then
		toast(player, "That's someone else's springboard. Yours is on your own plot!")
		return
	end
	if not PlayerData.get(player) then
		toast(player, "Still loading your save...")
		return
	end
	if player:GetAttribute("Carrying") then
		toast(player, "Take your critter home before you train.")
		return
	end
	if player:GetAttribute("InFlight") then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local session: Session = {
		state = TrainingConfig.newState(seed),
		clock = os.clock(),
		lastHit = 0,
		lockUntil = 0,
		plot = plot,
		hits = 0,
		perfects = 0,
		gained = 0,
		auto = false,
		autoNext = 0,
		autoCarry = 0,
	}
	sessions[player] = session
	player:SetAttribute("Training", true)

	-- Stand them on the deck, facing the plaza.
	character:PivotTo(boardBase(plot) * CFrame.new(0, deckHeightOf(plot) + humanoid.HipHeight + 1.6, 0))

	remote:FireClient(player, "start", snapshot(player, session))
	print(string.format("[Training] %s started on %s", player.Name, TrainingConfig.board(tierOf(player)).Name))
end

-- Moves the server's copy of the hand on to now.
local function catchUp(session: Session, now: number)
	local state = session.state
	local dt = now - session.clock
	session.clock = now
	if dt > 0 then
		TrainingConfig.advance(state, dt)
	end
end

local function onTap(player: Player, kind: string, angle: number, seq: number)
	local session = sessions[player]
	if not session then
		return
	end
	if session.auto then
		return
	end
	local g = TrainingConfig.Game
	local state = session.state
	local now = os.clock()

	-- Server's copy of the hand. It may sweep past the zone a little ahead of the client because
	-- of ping, so only call a sweep-past a miss when it's past by more than the tolerance.
	catchUp(session, now)
	local slack = state.speed * g.Tolerance
	local sweptPast = g.PassCountsAsMiss and state.travel > state.passAt + state.speed * g.InputLag + slack
	local off = math.abs(TrainingConfig.angleDiff(angle, state.angle))

	if off > slack + 2 then
		-- Too far from where the hand can be: put the client back in step, change nothing else.
		remote:FireClient(player, "result", snapshot(player, session, { result = "resync", seq = seq }))
		return
	end

	local result: string
	if kind == "pass" or sweptPast then
		result = "miss"
	elseif now < session.lockUntil - g.Tolerance / 2 then
		-- Still in the miss lockout: the client shouldn't send these. Ignore.
		remote:FireClient(player, "result", snapshot(player, session, { result = "resync", seq = seq }))
		return
	else
		state.angle = angle
		result = TrainingConfig.judge(state, angle)
		if result ~= "miss" and now - session.lastHit < g.MinHitInterval then
			result = "miss"
		end
	end

	local gained = 0
	if result == "miss" then
		session.lockUntil = now + g.MissLockout
	else
		session.lastHit = now
		session.hits += 1
		local perfect = result == "perfect"
		if perfect then
			session.perfects += 1
			QuestEvents.fire(player, "perfect")
		end
		-- The streak multiplier counts this hit too.
		gained = TrainingConfig.gain(tierOf(player), state.streak + 1, perfect) * boost(player)
		session.gained += gained
		SkySpringService.setBounce(player, SkySpringService.getBounce(player) + gained)
	end
	state.angle = angle
	TrainingConfig.apply(state, result)
	remote:FireClient(player, "result", snapshot(player, session, { result = result, gained = gained, seq = seq }))
end

local function upgrade(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local tier = tierOf(player)
	local nextBoard = TrainingConfig.Boards[tier + 1]
	if not nextBoard then
		remote:FireClient(player, "refused", "You have the best springboard!")
		return
	end
	if not EconomyService.trySpend(player, nextBoard.Cost, "springboard " .. nextBoard.Name) then
		remote:FireClient(
			player,
			"refused",
			string.format("%s costs %s Coins", nextBoard.Name, Income.format(nextBoard.Cost))
		)
		return
	end
	data.boardTier = tier + 1
	render(player, true)
	-- The board was rebuilt under them: stand them back on the new deck.
	local session = sessions[player]
	local character = player.Character
	if session and character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local hip = if humanoid then humanoid.HipHeight else 2
		character:PivotTo(boardBase(session.plot) * CFrame.new(0, deckHeightOf(session.plot) + hip + 1.6, 0))
	end
	remote:FireClient(player, "board", boardInfo(player))
	toast(
		player,
		string.format("Upgraded to the %s! Training x%s", nextBoard.Name, Income.format(nextBoard.Multiplier))
	)
	print(string.format("[Training] %s bought %s (tier %d)", player.Name, nextBoard.Name, data.boardTier))
end

-- Auto bounce on or off. Turning it off starts a fresh game, as at the start.
local function setAuto(player: Player, on: boolean)
	local session = sessions[player]
	if not session or session.auto == on then
		return
	end
	session.auto = on
	if on then
		session.autoNext = os.clock() + TrainingConfig.Game.AutoInterval
		remote:FireClient(player, "auto", { on = true })
	else
		session.state = TrainingConfig.newState(Random.new():NextInteger(1, 2 ^ 30))
		session.clock = os.clock()
		session.lockUntil = 0
		session.lastHit = 0
		remote:FireClient(player, "auto", snapshot(player, session, { on = false }))
	end
end

-- Bounces for everyone on Auto.
local function runAuto()
	local g = TrainingConfig.Game
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, session in sessions do
			if session.auto and now >= session.autoNext then
				session.autoNext = now + g.AutoInterval
				session.autoCarry += g.BaseGain * TrainingConfig.board(tierOf(player)).Multiplier * g.AutoGainScale * boost(
					player
				)
				local whole = math.floor(session.autoCarry)
				session.autoCarry -= whole
				if whole > 0 then
					session.gained += whole
					SkySpringService.setBounce(player, SkySpringService.getBounce(player) + whole)
				end
				remote:FireClient(player, "autohit", { gained = whole, bounce = SkySpringService.getBounce(player) })
			end
		end
	end)
end

local function onEvent(player: Player, action: unknown, value: unknown, seq: unknown)
	if action == "tap" or action == "pass" then
		if type(value) == "number" and value == value and math.abs(value) < 1e6 then
			onTap(player, action :: string, value % 360, if type(seq) == "number" then seq else 0)
		end
	elseif action == "auto" then
		setAuto(player, value == true)
	elseif action == "stop" then
		stopTraining(player, "stopped")
	elseif action == "upgrade" then
		upgrade(player)
	elseif action == "info" then
		remote:FireClient(player, "board", boardInfo(player))
	end
end

-- Ends sessions whose player left the board (fell off, teleported, died).
local function watchSessions()
	local maxDistance = TrainingConfig.Game.MaxDistance
	while true do
		task.wait(0.5)
		for player, session in sessions do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not root or not humanoid or humanoid.Health <= 0 then
				stopTraining(player, "died")
			elseif (root.Position - boardBase(session.plot).Position).Magnitude > maxDistance then
				stopTraining(player, "left the board")
			elseif player:GetAttribute("Carrying") or player:GetAttribute("InFlight") then
				stopTraining(player, "busy")
			end
		end
	end
end

local function plotsFolder(): Instance?
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	return hub and hub:FindFirstChild("NestPlots")
end

-- Studio only: Workspace attribute BoardTier sets every player's board tier (saved), and
-- TrainStart (any value) starts every player training on their own board.
local function watchDevTier()
	Workspace:GetAttributeChangedSignal("TrainStart"):Connect(function()
		if Workspace:GetAttribute("TrainStart") == nil then
			return
		end
		Workspace:SetAttribute("TrainStart", nil)
		for _, player in Players:GetPlayers() do
			local plot = PlotService.getPlot(player)
			if plot then
				startTraining(player, plot)
			end
		end
	end)
	Workspace:GetAttributeChangedSignal("BoardTier"):Connect(function()
		local tier = tonumber(Workspace:GetAttribute("BoardTier"))
		if not tier then
			return
		end
		Workspace:SetAttribute("BoardTier", nil)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				local _, n = TrainingConfig.board(tier)
				data.boardTier = n
				render(player, true)
				remote:FireClient(player, "board", boardInfo(player))
				print(string.format("[Training] %s board tier %d (dev)", player.Name, n))
			end
		end
	end)
end

function TrainingService.isTraining(player: Player): boolean
	return sessions[player] ~= nil
end

function TrainingService.start()
	local folder = plotsFolder()
	if folder then
		for _, plot in folder:GetChildren() do
			if plot:IsA("BasePart") and plot:GetAttribute("PlotIndex") then
				ensureBoard(plot, 1)
			end
		end
	else
		warn("[TrainingService] no Workspace.Graybox.Hub.NestPlots: no springboards")
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	toastRemote = remotes:FindFirstChild("Toast") :: RemoteEvent?
	remote = Instance.new("RemoteEvent")
	remote.Name = "Training"
	remote.Parent = remotes
	remote.OnServerEvent:Connect(onEvent)

	PlayerData.onLoaded(function(player)
		render(player)
		remote:FireClient(player, "board", boardInfo(player))
	end)
	local function onPlayer(player: Player)
		player:GetAttributeChangedSignal("PlotIndex"):Connect(function()
			render(player)
		end)
		player.CharacterRemoving:Connect(function()
			stopTraining(player, "respawned")
		end)
		render(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
		local plot = boardPlots[player]
		boardPlots[player] = nil
		if plot then
			ensureBoard(plot, 1)
		end
	end)

	task.spawn(watchSessions)
	runAuto()
	if RunService:IsStudio() then
		watchDevTier()
	end
end

return TrainingService
