--[[
	TrainingGame: the Springboard training mini game (server side: TrainingService; numbers:
	ReplicatedStorage.Shared.TrainingConfig).

	A ring with a highlighted zone and a smaller gold Perfect zone in its middle, and a hand that
	spins round from 12 o'clock, clockwise first. Tap anywhere (phone), press Space (PC or a
	gamepad's A), or click, while the hand is in the zone. A hit bounces you, gives Bounce, speeds
	the hand up, turns it round and moves the zone. A miss resets the streak and the speed.

	The game runs here from the server's seed so every tap feels instant; the server keeps its own
	copy and has the last word (its "result" puts this copy back in step if they disagree).

	While training: your character is held on the deck and bobs, the phone's thumbstick and jump
	button are hidden, and Space doesn't jump. "Stop" ends it. "Upgrade" buys the next board tier.
	Other players' Train prompts are hidden: you can only train on your own board.
	Each Good, Perfect and Miss plays a sound (TrainingConfig.Sounds) unless "Training sounds" is
	off in Settings.

	Studio: the Workspace attribute TrainAutoplay ("perfect", "good" or "miss") taps for you.

	Mobile first: the ring sizes to the screen's short side, buttons are 52 px tall.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Income = require(ReplicatedStorage.Shared.Income)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)
local Toast = require(script.Parent.Toast)

local TrainingGame = {}

local SEGMENTS = 120
local RING_THICKNESS = 14
local COLORS = {
	ring = Color3.fromRGB(40, 52, 82),
	zone = Color3.fromRGB(110, 230, 140),
	perfect = Color3.fromRGB(255, 205, 60),
	hand = Color3.new(1, 1, 1),
	good = Color3.fromRGB(110, 230, 140),
	miss = Color3.fromRGB(240, 90, 80),
	locked = Color3.fromRGB(90, 96, 110),
	button = Color3.fromRGB(255, 200, 70),
	buttonText = Color3.fromRGB(70, 45, 10),
	stop = Color3.fromRGB(235, 95, 85),
	grey = Color3.fromRGB(120, 125, 135),
	auto = Color3.fromRGB(90, 150, 230),
	autoOn = Color3.fromRGB(60, 190, 120),
}

local player = Players.LocalPlayer
local remote: RemoteEvent

-- UI
local gui: ScreenGui
local ringFrame: Frame
local ringScale: UIScale
local segments: { Frame } = {}
local handPivot: Frame
local resultLabel: TextLabel
local gainLabel: TextLabel
local streakLabel: TextLabel
local bounceLabel: TextLabel
local hintLabel: TextLabel
local upgradeButton: TextButton

-- Game
local state: TrainingConfig.State? = nil
local active = false
-- Auto bounce: the server bounces for you at half pay; the ring sits idle.
local auto = false
local autoButton: TextButton
local lockUntil = 0
local seq = 0
local board = { tier = 1, name = "Wooden Board", multiplier = 1 } :: { [string]: any }
local drawnZone = -1
local drawnHalf = -1
local drawnLocked = false

-- Character
local root: BasePart? = nil
local standCf: CFrame? = nil
local hop = 0
local bobClock = 0
-- The board you're training on, and how low you must be (studs above the deck) before its pad
-- starts to squash.
local boardModel: Model? = nil
local SQUASH_LIFT = 0.7
local steppedConnection: RBXScriptConnection? = nil
-- Studio only: Workspace attribute TrainAutoplay = "perfect" | "good" | "miss" taps for you.
local autoplay = RunService:IsStudio()
local inputConnection: RBXScriptConnection? = nil

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function label(parent: Instance, name: string, size: UDim2, position: UDim2, textSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = size
	l.Position = position
	l.Font = Enum.Font.GothamBlack
	l.TextSize = textSize
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.Text = ""
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, text: string, color: Color3, textColor: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.TextColor3 = textColor
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.Text = text
	b.BorderSizePixel = 0
	b.Parent = parent
	corner(b, 0.5)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = b
	return b
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "TrainingGame"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Everything sits in a square that sizes to the screen's short side, low and centred.
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(0.62, 0.62)
	holder.Parent = gui
	-- On a wide screen the ring sits right of centre so your character stays in view; on a narrow
	-- (portrait) one it sits at the bottom.
	local function place()
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		if size.X >= size.Y * 1.2 then
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = UDim2.fromScale(0.73, 0.55)
		else
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Position = UDim2.new(0.5, 0, 1, -16)
		end
	end
	place()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 0.8
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = holder
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(340, 425)
	sizeLimit.MinSize = Vector2.new(220, 275)
	sizeLimit.Parent = holder

	streakLabel = label(holder, "Streak", UDim2.fromScale(1, 0.07), UDim2.fromScale(0.5, 0.035), 22)
	bounceLabel = label(holder, "Bounce", UDim2.fromScale(1, 0.06), UDim2.fromScale(0.5, 0.1), 18)
	bounceLabel.TextColor3 = Color3.fromRGB(200, 230, 255)

	-- The ring: a square at the top of the holder.
	ringFrame = Instance.new("Frame")
	ringFrame.Name = "Ring"
	ringFrame.BackgroundTransparency = 1
	ringFrame.AnchorPoint = Vector2.new(0.5, 0)
	ringFrame.Position = UDim2.fromScale(0.5, 0.14)
	ringFrame.Size = UDim2.fromScale(0.86, 0.86 * 0.8)
	ringFrame.Parent = holder
	local ringAspect = Instance.new("UIAspectRatioConstraint")
	ringAspect.AspectRatio = 1
	ringAspect.Parent = ringFrame
	ringScale = Instance.new("UIScale")
	ringScale.Parent = ringFrame

	-- A soft disc behind the ring so it reads on any sky.
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(1.08, 1.08)
	disc.BackgroundColor3 = Color3.fromRGB(20, 28, 50)
	disc.BackgroundTransparency = 0.45
	disc.Parent = ringFrame
	corner(disc, 0.5)

	-- The ring is SEGMENTS short bars round a circle; the zone recolours some of them.
	local segLength = math.pi / SEGMENTS * 1.06 -- as a share of the diameter, with a hair of overlap
	for i = 1, SEGMENTS do
		local a = math.rad((i - 0.5) / SEGMENTS * 360)
		local seg = Instance.new("Frame")
		seg.Name = "Seg"
		seg.BorderSizePixel = 0
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.fromScale(0.5 + 0.45 * math.sin(a), 0.5 - 0.45 * math.cos(a))
		seg.Size = UDim2.new(segLength * 0.9, 0, 0, RING_THICKNESS)
		seg.Rotation = math.deg(a)
		seg.BackgroundColor3 = COLORS.ring
		seg.Parent = ringFrame
		segments[i] = seg
	end

	-- The hand: a full-size square rotated about the ring's centre, with the needle in its top half.
	handPivot = Instance.new("Frame")
	handPivot.Name = "Hand"
	handPivot.BackgroundTransparency = 1
	handPivot.AnchorPoint = Vector2.new(0.5, 0.5)
	handPivot.Position = UDim2.fromScale(0.5, 0.5)
	handPivot.Size = UDim2.fromScale(1, 1)
	handPivot.ZIndex = 3
	handPivot.Parent = ringFrame
	local needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.BorderSizePixel = 0
	needle.AnchorPoint = Vector2.new(0.5, 1)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	needle.Size = UDim2.new(0, 6, 0.46, 0)
	needle.BackgroundColor3 = COLORS.hand
	needle.ZIndex = 3
	needle.Parent = handPivot
	corner(needle, 0.5)
	local tip = Instance.new("Frame")
	tip.Name = "Tip"
	tip.BorderSizePixel = 0
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromScale(0.5, 0.05)
	tip.Size = UDim2.fromOffset(RING_THICKNESS + 8, RING_THICKNESS + 8)
	tip.BackgroundColor3 = COLORS.hand
	tip.ZIndex = 4
	tip.Parent = handPivot
	corner(tip, 0.5)
	local tipStroke = Instance.new("UIStroke")
	tipStroke.Thickness = 3
	tipStroke.Color = Color3.fromRGB(30, 40, 70)
	tipStroke.Parent = tip
	local hub = Instance.new("Frame")
	hub.Name = "Hub"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromScale(0.1, 0.1)
	hub.BackgroundColor3 = COLORS.hand
	hub.ZIndex = 4
	hub.Parent = ringFrame
	corner(hub, 0.5)

	resultLabel = label(ringFrame, "Result", UDim2.fromScale(0.8, 0.16), UDim2.fromScale(0.5, 0.34), 34)
	resultLabel.ZIndex = 5
	gainLabel = label(ringFrame, "Gain", UDim2.fromScale(0.8, 0.12), UDim2.fromScale(0.5, 0.68), 26)
	gainLabel.ZIndex = 5
	gainLabel.TextColor3 = Color3.fromRGB(200, 230, 255)

	hintLabel = label(holder, "Hint", UDim2.fromScale(1, 0.05), UDim2.fromScale(0.5, 0.855), 15)
	hintLabel.TextColor3 = Color3.fromRGB(230, 235, 245)

	-- Buttons along the bottom: Upgrade (wide), Auto and Stop.
	upgradeButton = button(holder, "Upgrade", "", COLORS.button, COLORS.buttonText)
	upgradeButton.AnchorPoint = Vector2.new(0, 1)
	upgradeButton.Position = UDim2.fromScale(0, 1)
	upgradeButton.Size = UDim2.new(0.56, -6, 0, 52)
	autoButton = button(holder, "Auto", "Auto", COLORS.auto, Color3.new(1, 1, 1))
	autoButton.AnchorPoint = Vector2.new(0.5, 1)
	autoButton.Position = UDim2.fromScale(0.68, 1)
	autoButton.Size = UDim2.new(0.2, -6, 0, 52)
	local stop = button(holder, "Stop", "Stop", COLORS.stop, Color3.new(1, 1, 1))
	stop.AnchorPoint = Vector2.new(1, 1)
	stop.Position = UDim2.fromScale(1, 1)
	stop.Size = UDim2.new(0.22, -6, 0, 52)

	autoButton.Activated:Connect(function()
		remote:FireServer("auto", not auto)
	end)

	upgradeButton.Activated:Connect(function()
		if board.nextName then
			remote:FireServer("upgrade")
		end
	end)
	stop.Activated:Connect(function()
		remote:FireServer("stop")
	end)
end

local function refreshUpgrade()
	if not upgradeButton then
		return
	end
	local coins = player:GetAttribute("Coins") or 0
	if board.nextName then
		upgradeButton.Text = string.format(
			"Upgrade: %s x%s  (%s Coins)",
			board.nextName,
			Income.format(board.nextMultiplier),
			Income.format(board.nextCost)
		)
		local afford = coins >= board.nextCost
		upgradeButton.BackgroundColor3 = if afford then COLORS.button else COLORS.grey
		upgradeButton.TextColor3 = if afford then COLORS.buttonText else Color3.fromRGB(225, 228, 235)
	else
		upgradeButton.Text = string.format("%s: best board!", board.name)
		upgradeButton.BackgroundColor3 = COLORS.grey
		upgradeButton.TextColor3 = Color3.fromRGB(225, 228, 235)
	end
end

-- Whole numbers with commas up to a million ("12,480"), then the short form ("1.2M").
local function formatBounce(n: number): string
	if n >= 1e6 then
		return Income.format(n)
	end
	local text = tostring(math.floor(n))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function refreshLabels(bounce: number?)
	local s = state
	if not s then
		return
	end
	local mult = TrainingConfig.streakMultiplier(s.streak)
	if s.streak > 0 then
		streakLabel.Text = string.format("Streak %d   x%.1f", s.streak, mult)
	else
		streakLabel.Text = string.format("%s  x%s", board.name, Income.format(board.multiplier))
	end
	if bounce then
		bounceLabel.Text = "Bounce " .. formatBounce(bounce)
	end
end

-- Recolours the ring for the zone (only when it moved or changed width).
local function drawZone(force: boolean?)
	local s = state
	if not s then
		return
	end
	-- On Auto the ring shows no zone (half -1 colours nothing).
	local half = if auto then -1 else TrainingConfig.zoneHalf(s.streak)
	local locked = os.clock() < lockUntil
	if not force and math.abs(s.zone - drawnZone) < 0.5 and half == drawnHalf and locked == drawnLocked then
		return
	end
	drawnZone, drawnHalf, drawnLocked = s.zone, half, locked
	local perfect = TrainingConfig.Game.PerfectHalf
	for i, seg in segments do
		local a = (i - 0.5) / SEGMENTS * 360
		local off = math.abs(TrainingConfig.angleDiff(a, s.zone))
		if off <= perfect and not auto then
			seg.BackgroundColor3 = if locked then COLORS.locked else COLORS.perfect
			seg.Size = UDim2.new(seg.Size.X.Scale, 0, 0, RING_THICKNESS + 10)
		elseif off <= half then
			seg.BackgroundColor3 = if locked then COLORS.locked else COLORS.zone
			seg.Size = UDim2.new(seg.Size.X.Scale, 0, 0, RING_THICKNESS + 4)
		else
			seg.BackgroundColor3 = COLORS.ring
			seg.Size = UDim2.new(seg.Size.X.Scale, 0, 0, RING_THICKNESS)
		end
	end
end

-- One Sound per result, in a "Training" SoundGroup.
local sounds: { [string]: Sound } = {}
local function makeSounds()
	local group = Instance.new("SoundGroup")
	group.Name = "Training"
	group.Parent = SoundService
	for name, info in TrainingConfig.Sounds do
		local sound = Instance.new("Sound")
		sound.Name = "Training" .. name
		sound.SoundId = info.Id
		sound.Volume = info.Volume
		sound.SoundGroup = group
		sound.Parent = group
		sounds[string.lower(name)] = sound
	end
end

local function playSound(result: string)
	local sound = sounds[result]
	if sound and SettingsConfig.isOn(player, "TrainingSounds") then
		sound.TimePosition = 0
		sound:Play()
	end
end

local resultToken = 0
local function showResult(result: string)
	playSound(result)
	resultToken += 1
	local token = resultToken
	if result == "perfect" then
		resultLabel.Text = "PERFECT!"
		resultLabel.TextColor3 = COLORS.perfect
	elseif result == "good" then
		resultLabel.Text = "GOOD"
		resultLabel.TextColor3 = COLORS.good
	else
		resultLabel.Text = "MISS"
		resultLabel.TextColor3 = COLORS.miss
	end
	resultLabel.TextTransparency = 0
	resultLabel.TextStrokeTransparency = 0.4
	ringScale.Scale = if result == "miss" then 0.96 else 1.06
	TweenService:Create(ringScale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(0.55, function()
		if token == resultToken then
			TweenService:Create(resultLabel, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
		end
	end)
end

local gainToken = 0
local function showGain(amount: number)
	gainToken += 1
	local token = gainToken
	gainLabel.Text = "+" .. Income.format(amount) .. " Bounce"
	gainLabel.TextTransparency = 0
	gainLabel.TextStrokeTransparency = 0.4
	gainLabel.Position = UDim2.fromScale(0.5, 0.68)
	TweenService:Create(gainLabel, TweenInfo.new(0.6), { Position = UDim2.fromScale(0.5, 0.6) }):Play()
	task.delay(0.6, function()
		if token == gainToken then
			TweenService:Create(gainLabel, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
		end
	end)
end

local function miss(kind: string)
	local s = state :: TrainingConfig.State
	seq += 1
	remote:FireServer(kind, s.angle, seq)
	TrainingConfig.apply(s, "miss")
	lockUntil = os.clock() + TrainingConfig.Game.MissLockout
	showResult("miss")
	refreshLabels()
	drawZone(true)
end

local function tap()
	local s = state
	if not active or not s or auto then
		return
	end
	-- Judged where the hand was last drawn: that's what the player saw when they tapped.
	if os.clock() < lockUntil then
		if RunService:IsStudio() and not Workspace:GetAttribute("TrainAutoplay") then
			print(string.format("[Train] tap ignored: %.2f s left of the miss lockout", lockUntil - os.clock()))
		end
		return
	end
	local result = TrainingConfig.judge(s, s.angle)
	if RunService:IsStudio() and not Workspace:GetAttribute("TrainAutoplay") then
		-- Playtest log: where each real tap landed (off = degrees from the zone's centre).
		print(
			string.format(
				"[Train] tap streak=%d speed=%.0f judged off=%.1f half=%.1f -> %s",
				s.streak,
				s.speed,
				TrainingConfig.angleDiff(TrainingConfig.judgedAngle(s, s.angle), s.zone) * s.dir,
				TrainingConfig.zoneHalf(s.streak),
				result
			)
		)
	end
	if result == "miss" then
		miss("tap")
		return
	end
	seq += 1
	remote:FireServer("tap", s.angle, seq)
	TrainingConfig.apply(s, result)
	hop = 1
	if boardModel then
		-- A hit: the board's springs and effects pop (SpringboardMotion).
		boardModel:SetAttribute("HitAt", os.clock())
		boardModel:SetAttribute("HitPerfect", result == "perfect")
	end
	showResult(result)
	refreshLabels()
	drawZone(true)
end

-- This player's board model (its pivot is the deck's stand point at plot level).
local function findBoard(): Model?
	local index = player:GetAttribute("PlotIndex")
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	local plots = hub and hub:FindFirstChild("NestPlots")
	if not plots or not index then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("PlotIndex") == index then
			return plot:FindFirstChild("Springboard") :: Model?
		end
	end
	return nil
end

local function holdCharacter(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local model = findBoard()
	if not humanoid or not r or not model then
		return false
	end
	root = r
	boardModel = model
	local deckHeight = model:GetAttribute("DeckHeight")
	if type(deckHeight) ~= "number" then
		deckHeight = TrainingConfig.Placement.DeckHeight
	end
	standCf = model:GetPivot() * CFrame.new(0, deckHeight + humanoid.HipHeight + r.Size.Y / 2, 0)
	r.Anchored = true
	r.AssemblyLinearVelocity = Vector3.zero
	r.CFrame = standCf :: CFrame
	return true
end

local function releaseCharacter()
	local r = root
	root = nil
	if r and r.Parent then
		r.Anchored = false
		if standCf then
			r.CFrame = standCf
		end
	end
	standCf = nil
	if boardModel then
		boardModel:SetAttribute("Squash", nil)
		boardModel = nil
	end
end

local function step(dt: number)
	local s = state
	if not active or not s then
		return
	end
	local swept = not auto and TrainingConfig.advance(s, dt)
	if autoplay and not auto then
		-- Studio test: tap by itself ("perfect": at the zone's centre, "good": near its edge,
		-- "miss": just outside it, "none": never).
		local mode = Workspace:GetAttribute("TrainAutoplay")
		local judged = TrainingConfig.judgedAngle(s, s.angle)
		local off = math.abs(TrainingConfig.angleDiff(judged, s.zone))
		local half = TrainingConfig.zoneHalf(s.streak)
		local target = if mode == "perfect"
			then TrainingConfig.Game.PerfectHalf - 1
			elseif mode == "good" then half - 4
			elseif mode == "miss" then half + 8
			else nil
		local ahead = TrainingConfig.angleDiff(s.zone, judged) * s.dir
		local inWindow = target ~= nil and (if mode == "perfect" then off <= target else ahead > 0 and ahead <= target)
		if inWindow and os.clock() >= lockUntil then
			tap()
		end
	end
	if swept and os.clock() >= lockUntil then
		miss("pass")
	end
	handPivot.Visible = not auto
	handPivot.Rotation = s.angle
	drawZone()

	-- Bob on the deck, with a bigger hop after a hit.
	local r = root
	if r and standCf then
		local place = TrainingConfig.Placement
		bobClock += dt
		hop = math.max(0, hop - dt * 2.2)
		local bob = math.abs(math.sin(bobClock * math.pi / place.BobSeconds)) * place.Bob
		local lift = bob + place.HitHop * math.sin(hop * math.pi)
		-- The board's pad squashes while you're low on it, and you sink with it
		-- (src/client/Visuals/SpringboardMotion draws the squash).
		local squash = math.clamp(1 - lift / SQUASH_LIFT, 0, 1)
		local drop = 0
		local model = boardModel
		if model and model.Parent then
			model:SetAttribute("Squash", squash)
			local d = model:GetAttribute("Drop")
			drop = if type(d) == "number" then d * squash else 0
		end
		r.CFrame = (standCf :: CFrame) * CFrame.new(0, lift - drop, 0)
	end
end

local function onTapAction(_name: string, inputState: Enum.UserInputState, _input: InputObject)
	if inputState == Enum.UserInputState.Begin then
		tap()
	end
	return Enum.ContextActionResult.Sink
end

local function stopLocal()
	if not active then
		return
	end
	active = false
	state = nil
	gui.Enabled = false
	ContextActionService:UnbindAction("TrainingTap")
	if steppedConnection then
		steppedConnection:Disconnect()
		steppedConnection = nil
	end
	if inputConnection then
		inputConnection:Disconnect()
		inputConnection = nil
	end
	GuiService.TouchControlsEnabled = true
	releaseCharacter()
end

-- Makes this copy match the server's snapshot.
local function sync(snap: { [string]: any })
	local s = state
	if not s then
		return
	end
	s.angle = snap.angle
	s.dir = snap.dir
	s.speed = snap.speed
	s.streak = snap.streak
	s.zone = snap.zone
	TrainingConfig.reseed(s, snap.seed, snap.draws)
	s.travel = 0
	local ahead = (TrainingConfig.angleDiff(s.zone, s.angle) * s.dir) % 360
	s.passAt = ahead + TrainingConfig.zoneHalf(s.streak)
	refreshLabels()
	drawZone(true)
end

local function playHint(): string
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "Tap when the hand is in the green zone. Gold is Perfect!"
		else "Press Space when the hand is in the green zone. Gold is Perfect!"
end

local function refreshAuto()
	autoButton.Text = if auto then "Auto: On" else "Auto"
	autoButton.BackgroundColor3 = if auto then COLORS.autoOn else COLORS.auto
	hintLabel.Text = if auto
		then string.format(
			"Auto bounce: x%s Bounce. Tap Auto to play yourself for more!",
			tostring(TrainingConfig.Game.AutoGainScale)
		)
		else playHint()
	drawZone(true)
end

local function startLocal(snap: { [string]: any })
	stopLocal()
	auto = false
	board = snap.board or board
	state = TrainingConfig.newState(snap.seed)
	active = true
	lockUntil = 0
	seq = 0
	hop = 0
	bobClock = 0
	sync(snap)
	refreshLabels(snap.bounce)
	refreshUpgrade()
	resultLabel.TextTransparency = 1
	resultLabel.TextStrokeTransparency = 1
	gainLabel.TextTransparency = 1
	gainLabel.TextStrokeTransparency = 1
	refreshAuto()
	gui.Enabled = true

	GuiService.TouchControlsEnabled = false
	-- Space / gamepad A, above the jump binding so it doesn't jump.
	ContextActionService:BindActionAtPriority(
		"TrainingTap",
		onTapAction,
		false,
		Enum.ContextActionPriority.High.Value + 100,
		Enum.KeyCode.Space,
		Enum.KeyCode.ButtonA
	)
	-- A tap or click anywhere that isn't a button.
	inputConnection = UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			if RunService:IsStudio() and input.UserInputType == Enum.UserInputType.MouseButton1 then
				print("[Train] click ignored: it landed on a UI element")
			end
			return
		end
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			tap()
		end
	end)
	-- Wait a frame so the server's move onto the deck has arrived.
	task.defer(function()
		if active and not holdCharacter() then
			task.wait(0.2)
			if active then
				holdCharacter()
			end
		end
	end)
	steppedConnection = RunService.RenderStepped:Connect(step)
end

local function onResult(snap: { [string]: any })
	if not active or not state then
		return
	end
	board = snap.board or board
	refreshLabels(snap.bounce)
	if snap.gained and snap.gained > 0 then
		showGain(snap.gained)
	end
	-- Only the answer to the latest tap can be compared: older ones are already out of date.
	if snap.seq ~= seq then
		return
	end
	local s = state :: TrainingConfig.State
	local off = math.abs(TrainingConfig.angleDiff(s.zone, snap.zone))
	if snap.result == "resync" or snap.streak ~= s.streak or snap.dir ~= s.dir or off > 6 then
		if RunService:IsStudio() then
			-- Studio tests count how often the server disagreed.
			player:SetAttribute("TrainDisagree", (player:GetAttribute("TrainDisagree") or 0) + 1)
		end
		if snap.result == "miss" and s.streak > 0 then
			-- The server didn't count it: show that.
			showResult("miss")
			lockUntil = os.clock() + TrainingConfig.Game.MissLockout
		end
		-- Keep our hand where it is (it's ahead of the server's by the ping), take the rest.
		local angle = s.angle
		sync(snap)
		s.angle = if snap.result == "resync" then snap.angle else angle
	end
end

-- Hide Train prompts on boards that aren't ours (the server refuses them anyway).
local function watchPrompts()
	local function plotOf(prompt: ProximityPrompt): Instance?
		local model = prompt:FindFirstAncestor("Springboard")
		return model and model.Parent
	end
	local function refresh(prompt: ProximityPrompt)
		local plot = plotOf(prompt)
		if plot then
			-- The Training attribute, not `active`: the attribute can change before the "stop" message
			-- arrives, and reading `active` then left the prompt hidden for good.
			prompt.Enabled = player:GetAttribute("Training") ~= true
				and plot:GetAttribute("OwnerUserId") == player.UserId
		end
	end
	local prompts: { [ProximityPrompt]: boolean } = {}
	local function track(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == "TrainPrompt" then
			prompts[inst] = true
			refresh(inst)
			local plot = plotOf(inst)
			if plot then
				plot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
					refresh(inst)
				end)
			end
			inst.AncestryChanged:Connect(function()
				if not inst:IsDescendantOf(game) then
					prompts[inst] = nil
				end
			end)
		end
	end
	Workspace.DescendantAdded:Connect(track)
	for _, inst in Workspace:GetDescendants() do
		track(inst)
	end
	player:GetAttributeChangedSignal("Training"):Connect(function()
		for prompt in prompts do
			refresh(prompt)
		end
	end)
end

function TrainingGame.start()
	remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Training") :: RemoteEvent
	buildGui()
	makeSounds()
	remote.OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "start" then
			startLocal(payload)
		elseif kind == "result" then
			onResult(payload)
		elseif kind == "stop" then
			stopLocal()
		elseif kind == "board" then
			local bought = board ~= nil and payload.tier > board.tier
			board = payload
			if bought and active then
				-- A celebration hop while the new board grows in.
				playSound("perfect")
				hop = 1
			end
			refreshUpgrade()
			refreshLabels()
			if active then
				-- The board was rebuilt: stand on the new one.
				releaseCharacter()
				task.spawn(function()
					-- The new board may take a moment to arrive.
					for _ = 1, 20 do
						if not active or holdCharacter() then
							return
						end
						task.wait(0.05)
					end
				end)
			end
		elseif kind == "auto" and active then
			auto = payload.on == true
			if not auto then
				-- A fresh game from the server, as at the start.
				lockUntil = 0
				sync(payload)
			end
			refreshAuto()
		elseif kind == "autohit" and active and auto then
			hop = 1
			if boardModel then
				boardModel:SetAttribute("HitAt", os.clock())
			end
			playSound("good")
			refreshLabels(payload.bounce)
			if payload.gained > 0 then
				showGain(payload.gained)
			end
		elseif kind == "refused" then
			Toast.show(payload)
		end
	end)
	player:GetAttributeChangedSignal("Coins"):Connect(refreshUpgrade)
	player.CharacterRemoving:Connect(stopLocal)
	watchPrompts()
	remote:FireServer("info")
end

return TrainingGame
