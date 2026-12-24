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

	The look (design canvas "Bounce To The Clouds: buttons and bounce minigame", 2026-12-22): a cream
	dial with the streak multiplier in its hub, a header with your Bounce and a bar that fills to the
	top multiplier, and toy keys below. It's laid out in design pixels (HOLDER) and one UIScale fits
	it to the screen. The hand and the zone are each a full-size square turned about the dial's
	centre by exactly the game's angles, so what you see is what is judged: decorate around them, but
	never offset, ease or delay their Rotation.
]]

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Income = require(ReplicatedStorage.Shared.Income)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)
local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)

local TrainingGame = {}

-- Design pixels (before the UIScale).
local HOLDER = Vector2.new(360, 482)
local RING = 280 -- the square the hand and zone turn in
local TRACK_RADIUS = RING * 0.45 -- the middle of the track, where the hand's tip runs
local TRACK_WIDTH = 26
local PLATE = 304
local HUB = 116
local DIAL_Y = 224 -- the dial's centre, from the top
-- Bars per side of the green zone and across the gold one. They're laid out from the zone's exact
-- half-widths, so its drawn edges are its judged edges.
local GREEN_BARS, GOLD_BARS = 8, 4

local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local ZONE_LOOK = {
	green = hex("4FD683"),
	greenEdge = hex("1B7F43"),
	gold = hex("FFC93C"),
	goldEdge = hex("B87408"),
}
-- While taps are ignored after a miss.
local ZONE_LOCKED = {
	green = hex("8C96B4"),
	greenEdge = hex("5D688C"),
	gold = hex("A9B1C9"),
	goldEdge = hex("5D688C"),
}
local NAVY = hex("2C3A62")
local TICK = hex("53649A")
local RESULTS = {
	perfect = { word = "PERFECT!", width = 112, fill = UiKit.GOLD, text = hex("4F2F05"), hub = UiKit.GOLD },
	good = { word = "GOOD", width = 76, fill = UiKit.GREEN, text = UiKit.WHITE, hub = UiKit.GREEN },
	miss = { word = "MISS", width = 72, fill = UiKit.RED, text = UiKit.WHITE, hub = UiKit.RED },
}
-- The how-to-play line hides once you clearly have it: a streak this long.
local HINT_STREAK = 3
local RESULT_SECONDS = 0.55
local POP = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SHRINK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local player = Players.LocalPlayer
local remote: RemoteEvent

-- UI
local gui: ScreenGui
local ringFrame: Frame
local ringScale: UIScale
local handPivot: Frame
local zonePivot: Frame
type Bar = { turn: Frame, frame: Frame, from: number, to: number, green: boolean, edge: boolean }
local zoneBars: { Bar } = {}
local effects: Frame
local hubStroke: UIStroke
local hubNumbers: Frame
local hubAuto: Frame
local multLabel: TextLabel
local streakLabel: TextLabel
local resultPill: Frame
local resultScale: UIScale
local resultLabel: TextLabel
local gainPill: Frame
local gainScale: UIScale
local gainLabel: TextLabel
local bounceLabel: TextLabel
local goalLabel: TextLabel
local boardLabel: TextLabel
local streakFill: Frame
local hintPill: Frame
local hintLabel: TextLabel
local upgradeKey: UiKit.Key
local upgradeName: TextLabel
local upgradeCost: TextLabel
local upgradeCoin: Frame

-- Game
local state: TrainingConfig.State? = nil
local active = false
-- Auto bounce: the server bounces for you at half pay; the ring sits idle.
local auto = false
local autoKey: UiKit.Key
local lockUntil = 0
local seq = 0
local board = { tier = 1, name = "Wooden Board", multiplier = 1 } :: { [string]: any }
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

-- A circle centred on the dial.
local function disc(name: string, diameter: number, color: Color3, zIndex: number, dy: number?): Frame
	local f = UiKit.make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, dy or 0),
		Size = UDim2.fromOffset(diameter, diameter),
		BackgroundColor3 = color,
		ZIndex = zIndex,
		Parent = ringFrame,
	})
	UiKit.corner(f)
	return f
end

-- Puts a dot on the track: its middle at `angle` degrees clockwise from the top of its parent.
local function placeOnTrack(f: Frame, angle: number)
	local a = math.rad(angle)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(RING / 2 + TRACK_RADIUS * math.sin(a), RING / 2 - TRACK_RADIUS * math.cos(a))
	f.Rotation = angle
end

-- A full-size square that turns about the dial's centre.
local function pivot(name: string, zIndex: number): Frame
	return UiKit.make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex,
		Parent = ringFrame,
	})
end

local function buildHeader(holder: Frame)
	local _, plate = UiKit.plate({
		Name = "Header",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 3),
		Size = UDim2.fromOffset(300, 58),
		Parent = holder,
	}, 20)
	UiKit.icon("spring", 26, UiKit.BLUE, nil, { Position = UDim2.fromOffset(12, 8), Parent = plate })
	-- Your Bounce, and what the next floor's launchpad needs: "35 / 1,000".
	local amount = UiKit.make("Frame", {
		Name = "Amount",
		Position = UDim2.fromOffset(46, 6),
		Size = UDim2.fromOffset(120, 28),
		Parent = plate,
	})
	UiKit.list(amount, true, 5).HorizontalAlignment = Enum.HorizontalAlignment.Left
	bounceLabel = UiKit.text({
		Name = "Bounce",
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = UiKit.TITLE,
		TextSize = 24,
		Text = "0",
		LayoutOrder = 1,
		Parent = amount,
	})
	goalLabel = UiKit.text({
		Name = "Goal",
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		TextColor3 = UiKit.SOFT,
		TextSize = 14,
		Text = "",
		LayoutOrder = 2,
		Parent = amount,
	})
	boardLabel = UiKit.text({
		Name = "Board",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 8),
		Size = UDim2.fromOffset(130, 24),
		TextColor3 = UiKit.SOFT,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = plate,
	})
	-- How far the streak is towards the top multiplier.
	local track = UiKit.make("Frame", {
		Name = "StreakBar",
		Position = UDim2.fromOffset(14, 38),
		Size = UDim2.new(1, -62, 0, 12),
		BackgroundColor3 = UiKit.TRACK,
		Parent = plate,
	})
	UiKit.corner(track)
	streakFill = UiKit.make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = UiKit.GREEN,
		Parent = track,
	})
	UiKit.corner(streakFill)
	UiKit.text({
		Name = "Top",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0, 44),
		FontFace = UiKit.TITLE,
		TextColor3 = UiKit.SOFT,
		Text = "x" .. Income.format(TrainingConfig.Game.MaxStreakMultiplier),
		Parent = plate,
	})
end

local function buildDial(holder: Frame)
	ringFrame = UiKit.make("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, DIAL_Y),
		Size = UDim2.fromOffset(RING, RING),
		Parent = holder,
	})
	ringScale = UiKit.make("UIScale", { Parent = ringFrame })

	UiKit.stroke(disc("Lip", PLATE, UiKit.SHADOW, 1, 7), 3, UiKit.WHITE)
	UiKit.stroke(disc("Plate", PLATE, UiKit.CREAM, 2), 3, UiKit.WHITE)

	-- Sky with a bank of clouds. The track is drawn over it and hides the clouds' outer edges.
	local inner = 2 * TRACK_RADIUS - TRACK_WIDTH
	UiKit.gradient(disc("Sky", inner, UiKit.WHITE, 3), hex("BFE4FF"), hex("F2FAFF"))
	local clouds = pivot("Clouds", 4)
	for _, puff in
		{
			{ 66, 202, 46, 46 },
			{ 94, 210, 56, 56 },
			{ 124, 220, 60, 60 },
			{ 160, 220, 64, 64 },
			{ 192, 210, 54, 54 },
			{ 216, 200, 42, 42 },
			{ 140, 230, 156, 44 },
		}
	do
		local f = UiKit.make("Frame", {
			Name = "Puff",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(puff[1], puff[2]),
			Size = UDim2.fromOffset(puff[3], puff[4]),
			BackgroundColor3 = UiKit.WHITE,
			Parent = clouds,
		})
		UiKit.corner(f)
	end

	-- The track: a thick smooth ring, with a dot every 15 degrees.
	local track = disc("Track", inner, UiKit.WHITE, 5)
	track.BackgroundTransparency = 1
	UiKit.stroke(track, TRACK_WIDTH, NAVY)
	local ticks = pivot("Ticks", 6)
	for i = 0, 23 do
		local tick = UiKit.make("Frame", {
			Name = "Tick",
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = TICK,
			Parent = ticks,
		})
		UiKit.corner(tick)
		placeOnTrack(tick, i * 15 + 7.5)
	end

	-- The zone, drawn round the top of its pivot: from/to are shares of green (perfect edge to zone
	-- edge) or gold (edge to edge). layoutZone sizes them. Each bar sits at the top of its own
	-- full-size square and only that square turns: Roblox rounds positions to whole pixels but not
	-- rotations, so the zone's outline stays smooth and its ends exact.
	zonePivot = pivot("Zone", 7)
	local function bars(green: boolean, edge: boolean, count: number, height: number, zIndex: number)
		local sides = if green then { -1, 1 } else { 1 }
		for _, side in sides do
			for i = 1, count do
				local turn = UiKit.make("Frame", {
					Name = (if green then "Green" else "Gold") .. (if edge then "Edge" else ""),
					Size = UDim2.fromScale(1, 1),
					ZIndex = zIndex,
					Parent = zonePivot,
				})
				local f = UiKit.make("Frame", {
					Name = "Bar",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, RING / 2 - TRACK_RADIUS),
					Size = UDim2.fromOffset(0, height),
					BackgroundColor3 = UiKit.WHITE,
					Parent = turn,
				})
				table.insert(zoneBars, {
					turn = turn,
					frame = f,
					from = side * (i - 1) / count,
					to = side * i / count,
					green = green,
					edge = edge,
				})
			end
		end
	end
	bars(true, true, GREEN_BARS, 30, 1)
	bars(true, false, GREEN_BARS, 22, 2)
	bars(false, true, GOLD_BARS, 40, 3)
	bars(false, false, GOLD_BARS, 32, 4)

	-- The hand: a needle in the top half of its pivot, with the tip centred on the track.
	handPivot = pivot("Hand", 8)
	local tipY = RING / 2 - TRACK_RADIUS
	for i, part in
		{
			{ width = 12, inset = 0, color = UiKit.INK },
			{ width = 6, inset = 3, color = UiKit.RED },
		}
	do
		local needle = UiKit.make("Frame", {
			Name = if i == 1 then "NeedleEdge" else "Needle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, tipY),
			Size = UDim2.new(0, part.width, 0.5, -tipY - part.inset),
			BackgroundColor3 = part.color,
			ZIndex = i,
			Parent = handPivot,
		})
		UiKit.corner(needle)
	end
	local tip = UiKit.make("Frame", {
		Name = "Tip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, tipY),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = UiKit.WHITE,
		ZIndex = 3,
		Parent = handPivot,
	})
	UiKit.corner(tip)
	UiKit.stroke(tip, 3, UiKit.INK)

	-- The hub: the streak multiplier, or the Auto sign.
	local hub = disc("Hub", HUB - 10, UiKit.WHITE, 9)
	hubStroke = UiKit.stroke(hub, 5, UiKit.LINE)
	hubNumbers = UiKit.make("Frame", { Name = "Numbers", Size = UDim2.fromScale(1, 1), Parent = hub })
	UiKit.list(hubNumbers, false, 0)
	multLabel = UiKit.text({
		Name = "Multiplier",
		FontFace = UiKit.TITLE,
		TextSize = 36,
		Text = "x1",
		LayoutOrder = 1,
		Parent = hubNumbers,
	})
	streakLabel = UiKit.text({ Name = "Streak", TextColor3 = UiKit.SOFT, LayoutOrder = 2, Parent = hubNumbers })
	hubAuto = UiKit.make("Frame", { Name = "Auto", Size = UDim2.fromScale(1, 1), Visible = false, Parent = hub })
	UiKit.list(hubAuto, false, 0)
	UiKit.icon("auto", 48, UiKit.GREEN_DARK, UiKit.WHITE, { LayoutOrder = 1, Parent = hubAuto })
	UiKit.text({
		Name = "Pay",
		FontFace = UiKit.TITLE,
		TextColor3 = UiKit.GREEN_DARK,
		Text = string.format("Auto x%s", tostring(TrainingConfig.Game.AutoGainScale)),
		LayoutOrder = 2,
		Parent = hubAuto,
	})

	effects = pivot("Effects", 10)

	resultPill = UiKit.make("Frame", {
		Name = "Result",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- On the hub's top edge: clear of the track, so it never hides the zone or the hand's tip.
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(76, 30),
		Rotation = -5,
		BackgroundColor3 = UiKit.GREEN,
		ZIndex = 11,
		Visible = false,
		Parent = ringFrame,
	})
	UiKit.corner(resultPill)
	UiKit.stroke(resultPill, 3, UiKit.WHITE)
	resultScale = UiKit.make("UIScale", { Parent = resultPill })
	resultLabel = UiKit.text({
		Name = "Word",
		Size = UDim2.fromScale(1, 1),
		FontFace = UiKit.TITLE,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = resultPill,
	})

	gainPill = UiKit.make("Frame", {
		Name = "Gain",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 217),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 28),
		BackgroundColor3 = UiKit.INK,
		ZIndex = 11,
		Visible = false,
		Parent = ringFrame,
	})
	UiKit.corner(gainPill)
	UiKit.make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = gainPill })
	UiKit.list(gainPill, true, 5)
	gainScale = UiKit.make("UIScale", { Parent = gainPill })
	UiKit.icon("spring", 16, hex("BFE3FF"), nil, { LayoutOrder = 1, Parent = gainPill })
	gainLabel = UiKit.text({
		Name = "Amount",
		FontFace = UiKit.TITLE,
		TextSize = 18,
		TextColor3 = UiKit.WHITE,
		LayoutOrder = 2,
		Parent = gainPill,
	})
end

local function buildKeys(holder: Frame)
	local function place(key: UiKit.Key, x: number)
		key.button.AnchorPoint = Vector2.new(0, 1)
		key.button.Position = UDim2.new(0, x, 1, -3)
	end
	upgradeKey = UiKit.key({
		Name = "Upgrade",
		Width = 186,
		Height = 60,
		Palette = "yellow",
		Icon = "up",
		IconSize = 26,
		Radius = 18,
		Parent = holder,
	})
	place(upgradeKey, 3)
	local lines = UiKit.make("Frame", {
		Name = "Lines",
		Size = UDim2.fromOffset(134, 44),
		LayoutOrder = 3,
		Parent = upgradeKey.content,
	})
	upgradeName = UiKit.text({
		Name = "Board",
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 19),
		FontFace = UiKit.TITLE,
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = lines,
	})
	upgradeCoin = UiKit.icon("coin", 17, nil, nil, { Position = UDim2.fromOffset(0, 24), Parent = lines })
	upgradeCost = UiKit.text({ Name = "Cost", Size = UDim2.new(1, -21, 0, 17), Parent = lines })

	autoKey = UiKit.key({
		Name = "Auto",
		Width = 75,
		Height = 60,
		Palette = "blue",
		Icon = "auto",
		IconSize = 26,
		Label = "Auto",
		LabelSize = 15,
		Stacked = true,
		Radius = 18,
		Parent = holder,
	})
	place(autoKey, 198)
	local stopKey = UiKit.key({
		Name = "Stop",
		Width = 75,
		Height = 60,
		Palette = "red",
		Icon = "stop",
		Label = "Stop",
		LabelSize = 15,
		Stacked = true,
		Radius = 18,
		Parent = holder,
	})
	place(stopKey, 282)

	autoKey.button.Activated:Connect(function()
		remote:FireServer("auto", not auto)
	end)
	upgradeKey.button.Activated:Connect(function()
		if board.nextName then
			remote:FireServer("upgrade")
		end
	end)
	stopKey.button.Activated:Connect(function()
		remote:FireServer("stop")
	end)
end

local function buildGui()
	gui = UiKit.screen("TrainingGame", { IgnoreGuiInset = true, DisplayOrder = 5, Enabled = false })

	local holder = UiKit.make("Frame", {
		Name = "Holder",
		Size = UDim2.fromOffset(HOLDER.X, HOLDER.Y),
		Parent = gui,
	})
	local fit = UiKit.make("UIScale", { Parent = holder })
	-- On a wide screen the dial sits right of centre so your character stays in view; on a narrow
	-- (portrait) one it sits at the bottom.
	UiKit.onViewport(function(view: Vector2)
		if view.X >= view.Y * 1.2 then
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			holder.Position = UDim2.fromScale(0.73, 0.53)
			fit.Scale = math.clamp(math.min(view.Y * 0.9 / HOLDER.Y, view.X * 0.5 / HOLDER.X), 0.5, 1.3)
		else
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Position = UDim2.new(0.5, 0, 1, -16)
			fit.Scale = math.clamp(math.min(view.Y * 0.62 / HOLDER.Y, view.X * 0.92 / HOLDER.X), 0.5, 1.3)
		end
	end)

	buildHeader(holder)
	buildDial(holder)
	hintPill = UiKit.make("Frame", {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 384),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		BackgroundColor3 = UiKit.INK,
		BackgroundTransparency = 0.18,
		Parent = holder,
	})
	UiKit.corner(hintPill)
	UiKit.make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = hintPill })
	hintLabel = UiKit.text({
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		TextSize = 14,
		TextColor3 = UiKit.WHITE,
		RichText = true,
		Parent = hintPill,
	})
	buildKeys(holder)
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function refreshUpgrade()
	if not upgradeKey then
		return
	end
	local coins = player:GetAttribute("Coins") or 0
	local textColor = UiKit.PALETTES.locked.text
	if board.nextName then
		local afford = coins >= board.nextCost
		upgradeName.Text = string.format("%s x%s", board.nextName, Income.format(board.nextMultiplier))
		-- Short of the price: how much you have, and the key fills up like a bar.
		upgradeCost.Text = if afford
			then Income.format(board.nextCost)
			else string.format("%s / %s", Income.format(coins), Income.format(board.nextCost))
		upgradeCost.Position = UDim2.fromOffset(21, 24)
		upgradeKey.setPalette(if afford then "yellow" else "locked")
		-- Whole percents, so a payout a second doesn't repaint the key for nothing.
		upgradeKey.setProgress(if afford then nil else math.floor(coins / board.nextCost * 100) / 100)
		if afford then
			textColor = UiKit.PALETTES.yellow.text
		end
	else
		upgradeName.Text = board.name
		upgradeCost.Text = "Best board!"
		upgradeCost.Position = UDim2.fromOffset(0, 24)
		upgradeKey.setPalette("locked")
		upgradeKey.setProgress(nil)
	end
	upgradeCoin.Visible = board.nextName ~= nil
	upgradeName.TextColor3 = textColor
	upgradeCost.TextColor3 = textColor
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

-- "/ 1,000" for the first floor this much Bounce doesn't reach yet, or "" past the last one.
local function goalText(bounce: number): string
	for _, layer in Config.World.Layers do
		local need = layer.bounce or 0
		if need > bounce then
			return "/ " .. (if need >= 10000 then (Income.format(need):gsub("%.0", "")) else formatBounce(need))
		end
	end
	return ""
end

local function refreshLabels(bounce: number?)
	local s = state
	if not s then
		return
	end
	local mult = TrainingConfig.streakMultiplier(s.streak)
	local top = TrainingConfig.Game.MaxStreakMultiplier
	local maxed = mult >= top
	multLabel.Text = "x" .. (string.format("%.1f", mult):gsub("%.0$", ""))
	streakLabel.Text = if maxed
		then string.format("MAX · %d", s.streak)
		elseif s.streak > 0 then string.format("%d streak", s.streak)
		else "no streak"
	streakFill.BackgroundColor3 = if maxed then UiKit.GOLD else UiKit.GREEN
	streakFill.Visible = s.streak > 0
	TweenService:Create(streakFill, POP, { Size = UDim2.fromScale(math.clamp((mult - 1) / (top - 1), 0.05, 1), 1) })
		:Play()
	hintPill.Visible = auto or s.streak < HINT_STREAK
	boardLabel.Text = string.format("%s x%s", board.name, Income.format(board.multiplier))
	if bounce then
		bounceLabel.Text = formatBounce(bounce)
		goalLabel.Text = goalText(bounce)
	end
end

-- Sizes the zone's bars for a half-width (degrees). The bars overlap a hair so no seams show.
local function layoutZone(half: number)
	local perfect = TrainingConfig.Game.PerfectHalf
	for _, bar in zoneBars do
		local from, to
		if bar.green then
			local side = if bar.to < 0 then -1 else 1
			from = side * perfect + bar.from * (half - perfect)
			to = side * perfect + bar.to * (half - perfect)
		else
			from = -perfect + bar.from * 2 * perfect
			to = -perfect + bar.to * 2 * perfect
		end
		local height = bar.frame.Size.Y.Offset
		local width = math.rad(math.abs(to - from)) * (TRACK_RADIUS + height / 2)
		bar.frame.Size = UDim2.fromOffset(width + 1, height)
		bar.turn.Rotation = (from + to) / 2
	end
end

-- Turns the zone to where the game has it, and redraws it when its width or its lock changed.
local function drawZone(force: boolean?)
	local s = state
	if not s then
		return
	end
	-- On Auto the dial shows no zone.
	zonePivot.Visible = not auto
	zonePivot.Rotation = s.zone
	local half = TrainingConfig.zoneHalf(s.streak)
	local locked = os.clock() < lockUntil
	if half ~= drawnHalf then
		drawnHalf = half
		layoutZone(half)
	end
	if force or locked ~= drawnLocked then
		drawnLocked = locked
		local look = if locked then ZONE_LOCKED else ZONE_LOOK
		for _, bar in zoneBars do
			bar.frame.BackgroundColor3 = if bar.green
				then (if bar.edge then look.greenEdge else look.green)
				else (if bar.edge then look.goldEdge else look.gold)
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

-- A few sparks from the middle of the track at `angle`, and a gold ring for a Perfect.
local function burst(angle: number, perfect: boolean)
	if UiKit.reducedMotion() then
		return
	end
	local a = math.rad(angle)
	local center = Vector2.new(RING / 2 + TRACK_RADIUS * math.sin(a), RING / 2 - TRACK_RADIUS * math.cos(a))
	local info = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local count = if perfect then 8 else 5
	for i = 1, count do
		local way = a + i / count * 2 * math.pi
		local goal = center + Vector2.new(math.sin(way), -math.cos(way)) * (if perfect then 44 else 30)
		local spark = UiKit.make("Frame", {
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = if perfect then UiKit.GOLD else ZONE_LOOK.green,
			Parent = effects,
		})
		UiKit.corner(spark)
		TweenService:Create(spark, info, {
			Position = UDim2.fromOffset(goal.X, goal.Y),
			Size = UDim2.fromOffset(2, 2),
			BackgroundTransparency = 0.4,
		}):Play()
		Debris:AddItem(spark, 0.45)
	end
	if perfect then
		local ring = UiKit.make("Frame", {
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(PLATE, PLATE),
			Parent = effects,
		})
		UiKit.corner(ring)
		local line = UiKit.stroke(ring, 6, UiKit.GOLD)
		TweenService:Create(ring, info, { Size = UDim2.fromOffset(PLATE + 44, PLATE + 44) }):Play()
		TweenService:Create(line, info, { Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.45)
	end
end

-- Shakes the whole dial sideways (hand and zone together). Only for a miss, while taps are ignored.
local shake: Tween? = nil
local function shakeDial()
	if UiKit.reducedMotion() then
		return
	end
	if shake then
		shake:Cancel()
	end
	ringFrame.Position = UDim2.new(0.5, -6, 0, DIAL_Y)
	local t = TweenService:Create(
		ringFrame,
		TweenInfo.new(0.35, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, DIAL_Y) }
	)
	shake = t
	t:Play()
end

local resultToken = 0
local function showResult(result: string)
	playSound(result)
	resultToken += 1
	local token = resultToken
	local look = RESULTS[result]
	resultLabel.Text = look.word
	resultLabel.TextColor3 = look.text
	resultPill.BackgroundColor3 = look.fill
	resultPill.Size = UDim2.fromOffset(look.width, 30)
	resultPill.Visible = true
	resultScale.Scale = 0.6
	TweenService:Create(resultScale, POP, { Scale = 1 }):Play()
	hubStroke.Color = look.hub
	ringScale.Scale = if result == "miss" then 0.96 else 1.06
	TweenService:Create(ringScale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if result == "miss" then
		shakeDial()
	end
	task.delay(RESULT_SECONDS, function()
		if token ~= resultToken then
			return
		end
		hubStroke.Color = UiKit.LINE
		local out = TweenService:Create(resultScale, SHRINK, { Scale = 0 })
		out:Play()
		out.Completed:Wait()
		if token == resultToken then
			resultPill.Visible = false
		end
	end)
end

local gainToken = 0
local function showGain(amount: number)
	gainToken += 1
	local token = gainToken
	gainLabel.Text = "+" .. Income.format(amount)
	gainPill.Visible = true
	gainScale.Scale = 0.7
	TweenService:Create(gainScale, POP, { Scale = 1 }):Play()
	task.delay(0.8, function()
		if token ~= gainToken then
			return
		end
		local out = TweenService:Create(gainScale, SHRINK, { Scale = 0 })
		out:Play()
		out.Completed:Wait()
		if token == gainToken then
			gainPill.Visible = false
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
	burst(s.angle, result == "perfect")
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
	local verb = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Tap" else "Press Space"
	return verb .. ' in the <font color="#7FF0AB">green</font>. <font color="#FFD866">Gold is Perfect!</font>'
end

local function refreshAuto()
	autoKey.setLabel(if auto then "Auto on" else "Auto")
	autoKey.setPalette(if auto then "green" else "blue")
	hubNumbers.Visible = not auto
	hubAuto.Visible = auto
	hintLabel.Text = if auto then "Play yourself for streaks and double Bounce" else playHint()
	refreshLabels()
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
	resultPill.Visible = false
	gainPill.Visible = false
	hubStroke.Color = UiKit.LINE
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
