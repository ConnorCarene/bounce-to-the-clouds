--[[
	QuestHud: the quest tracker and the Quests panel (design: "Quests that drive progression",
	2026-12-18).

	- Tracker: one card at the top centre, under the Plot / Spawn row (on a phone at the top left,
	  under the Coins counter: in the middle it hides the player's head and the NPCs). It shows the current
	  Climb Log step, who gives it, its reward and a progress bar. When a step (or a daily) is
	  done it flashes green with the reward, then shows the next step. Tap it to open the panel. A red
	  "!" on it and on the Daily tab means today's quests haven't been looked at yet.
	- Panel: two tabs.
	    Climb Log: the chapter, then every step in it (done, current with progress, still to come)
	    with its giver and reward.
	    Daily: today's three quests with progress, a Swap button (one free swap a day), the bonus
	    for finishing all three, and when they reset.

	The server decides everything (QuestService): Remotes.Quests ("state", "reroll", "seenDaily") answers with
	the whole state, and Remotes.QuestsChanged pushes it (with notices for the flash) whenever it
	changes.

	Same cream look as the Critters menu. The panel is laid out in fixed design pixels (560x330)
	and a UIScale fits it to the screen, so it fills a landscape phone and stays a card on desktop.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Toast = require(script.Parent.Toast)
local UiIcons = require(script.Parent.UiIcons)
local UiKit = require(script.Parent.UiKit)

local QuestHud = {}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local CREAM = hex("FFFAEE")
local INK = hex("462D0A")
local SOFT = hex("8C7350")
local WHITE = hex("FFFFFF")
local LINE = hex("EADCC0")
local LIP = hex("D9C49A")
local PILL = hex("F3E6CB")
local GREEN = hex("1F9D57")
local GREEN_LIGHT = hex("DDF5E6")
local YELLOW = hex("FFC93C")
local TODO_FILL = hex("EFE6D3")
local BAR_TRACK = hex("EADFC8")

local FREDOKA = Font.fromEnum(Enum.Font.FredokaOne)
local function builder(weight: Enum.FontWeight): Font
	return Font.new("rbxasset://fonts/families/BuilderSans.json", weight)
end
local SEMI = builder(Enum.FontWeight.SemiBold)
local BOLD = builder(Enum.FontWeight.Bold)
local EXTRA = builder(Enum.FontWeight.ExtraBold)

-- Design sizes (px before UIScale).
local TRACKER_W, TRACKER_H = 300, 62
local PANEL_W, PANEL_H = 560, 330
-- The tracker sits under TeleportButtons' row (8 px down, 50 px tall).
local TRACKER_Y = 68
local TRACKER_LEFT = 13 -- on a phone, in line with the Coins counter
local DOCK_GAP = 14 -- room for the card's "!" beside the menu dock
local FLASH_SECONDS = 2.2
local FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local player = Players.LocalPlayer

-- The newest state, and who wants to hear about it (QuestHud.onState).
local latest: any = nil
local listeners: { (any) -> () } = {}

-- Calls fn(state) now (if the save has loaded) and whenever the server sends a new state.
function QuestHud.onState(fn: (any) -> ())
	table.insert(listeners, fn)
	if latest then
		task.spawn(fn, latest)
	end
end

---------------------------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------------------------

local function make(class: string, props: { [string]: any }?): any
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		if inst:IsA("Frame") or inst:IsA("ScrollingFrame") or inst:IsA("TextLabel") then
			inst.BackgroundTransparency = 1
		end
	end
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(inst :: any)[key] = value
		end
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, px: number?)
	return make("UICorner", { CornerRadius = if px then UDim.new(0, px) else UDim.new(0.5, 0), Parent = parent })
end

local function stroke(parent: Instance, thickness: number, color: Color3): UIStroke
	return make("UIStroke", {
		Thickness = thickness,
		Color = color,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function padding(parent: Instance, top: number, right: number, bottom: number, left: number)
	make("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
		Parent = parent,
	})
end

local function list(parent: Instance, horizontal: boolean, gap: number): UIListLayout
	return make("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

local function text(props: { [string]: any }): TextLabel
	local l = make("TextLabel", {
		FontFace = BOLD,
		TextColor3 = INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	for key, value in props do
		if key ~= "Parent" then
			(l :: any)[key] = value
		end
	end
	l.Parent = props.Parent
	return l
end

local function icon(name: string, color: Color3?, size: number, props: { [string]: any }?): Frame
	local f = UiIcons.make(name, color)
	f.Size = UDim2.fromOffset(size, size)
	for key, value in props or {} do
		(f :: any)[key] = value
	end
	return f
end

-- A reward pill: a feather or coin icon and the reward text ("2 Feathers").
local function rewardPill(reward: string, size: number, props: { [string]: any }): Frame
	local f = make("Frame", {
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = PILL,
		Size = UDim2.fromOffset(0, size + 8),
	})
	for key, value in props do
		if key ~= "Parent" then
			(f :: any)[key] = value
		end
	end
	corner(f)
	padding(f, 0, 8, 0, 6)
	list(f, true, 4)
	local kind = if string.find(reward, "Feather") then "feather" else "coin"
	icon(kind, nil, size, { LayoutOrder = 1, Parent = f })
	text({
		Text = reward,
		FontFace = BOLD,
		TextSize = size - 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 8),
		TextTruncate = Enum.TextTruncate.None,
		LayoutOrder = 2,
		Parent = f,
	})
	f.Parent = props.Parent
	return f
end

-- A progress bar: track + fill (0..1).
local function progressBar(parent: Instance, props: { [string]: any }, ratio: number): Frame
	local track = make("Frame", { BackgroundTransparency = 0, BackgroundColor3 = BAR_TRACK })
	for key, value in props do
		(track :: any)[key] = value
	end
	corner(track)
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundTransparency = 0,
		BackgroundColor3 = GREEN,
		Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1),
		Visible = ratio > 0,
		Parent = track,
	})
	corner(fill)
	track.Parent = parent
	return track
end

local function shortNumber(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", math.floor(n / 1e5) / 10)
	elseif n >= 1e4 then
		return string.format("%.1fK", math.floor(n / 100) / 10)
	end
	return tostring(math.floor(n))
end

local function countText(progress: number, target: number): string
	return shortNumber(progress) .. " / " .. shortNumber(target)
end

local function durationText(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	if h > 0 then
		return string.format("%dh %dm", h, m)
	end
	return string.format("%dm", math.max(1, m))
end

-- Fits a design-pixel layout to the screen.
local function fitScale(scale: UIScale, w: number, h: number, fill: number, maxScale: number)
	local function update()
		local camera = Workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(view.X * fill / w, view.Y * fill / h), 0.6, maxScale)
	end
	update()
	local function watch()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
	end
	watch()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		update()
		watch()
	end)
end

---------------------------------------------------------------------------------------------
-- The HUD
---------------------------------------------------------------------------------------------

-- Opens the panel on a tab, "main" or "daily" (Pip and Wendell do). Does nothing until start() has run.
QuestHud.open = function(_: string?) end

function QuestHud.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("Quests") :: RemoteFunction
	local changed = remotes:WaitForChild("QuestsChanged") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local state: any = nil
	local clockOffset = 0 -- server os.time() minus ours
	local tab = "main"
	local flashing = false
	local queue: { any } = {}

	---------------------------------------------------------------------------------------
	-- Tracker
	---------------------------------------------------------------------------------------
	local trackerGui = make("ScreenGui", {
		Name = "QuestTracker",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local holder = make("Frame", {
		Name = "Holder",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, TRACKER_Y),
		Size = UDim2.fromOffset(TRACKER_W, TRACKER_H),
		Visible = false,
		Parent = trackerGui,
	})
	local trackerScale = make("UIScale", { Parent = holder })
	-- The tracker grows a little on big screens, never past 1.25.
	fitScale(trackerScale, TRACKER_W * 2.8, TRACKER_H * 7, 1, 1.25)
	-- Where the dock's row starts before the middle card ends, the card moves left for it.
	local dock = UiKit.dock()
	local function clearDock()
		local camera = Workspace.CurrentCamera
		if camera and UiKit.isPhone(camera.ViewportSize) then
			holder.AnchorPoint = Vector2.zero
			holder.Position = UDim2.fromOffset(TRACKER_LEFT, TRACKER_Y)
			return
		end
		holder.AnchorPoint = Vector2.new(0.5, 0)
		local half = trackerGui.AbsoluteSize.X / 2
		local left = dock.AbsolutePosition.X
		local over = if left > half then half + holder.AbsoluteSize.X / 2 + DOCK_GAP - left else 0
		holder.Position = UDim2.new(0.5, -math.max(0, math.ceil(over)), 0, TRACKER_Y)
	end
	clearDock()
	trackerGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(clearDock)
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(clearDock)
	dock:GetPropertyChangedSignal("AbsolutePosition"):Connect(clearDock)

	local lip = make("Frame", {
		Name = "Lip",
		BackgroundTransparency = 0,
		BackgroundColor3 = LIP,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Parent = holder,
	})
	corner(lip, 14)
	stroke(lip, 3, LIP)
	local tracker = make("TextButton", {
		Name = "Tracker",
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = CREAM,
		Size = UDim2.fromScale(1, 1),
		Parent = holder,
	})
	corner(tracker, 14)
	stroke(tracker, 3, WHITE)
	padding(tracker, 6, 10, 6, 10)

	local trackerHeader = text({
		Name = "Header",
		FontFace = EXTRA,
		TextSize = 11,
		TextColor3 = SOFT,
		Size = UDim2.new(1, -120, 0, 14),
		Parent = tracker,
	})
	local trackerReward = make("Frame", {
		Name = "RewardSlot",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, -2),
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = tracker,
	})
	local trackerText = text({
		Name = "Step",
		FontFace = BOLD,
		TextSize = 15,
		Position = UDim2.fromOffset(0, 15),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = tracker,
	})
	local trackerBar = make("Frame", {
		Name = "Progress",
		Position = UDim2.fromOffset(0, 39),
		Size = UDim2.new(1, 0, 0, 11),
		Parent = tracker,
	})
	local trackerCount = text({
		Name = "Count",
		FontFace = EXTRA,
		TextSize = 12,
		TextColor3 = SOFT,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(84, 14),
		Parent = trackerBar,
	})

	-- The "Done!" flash, over the tracker.
	local flash = make("Frame", {
		Name = "Flash",
		BackgroundTransparency = 0,
		BackgroundColor3 = GREEN,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 5,
		Parent = holder,
	})
	corner(flash, 14)
	stroke(flash, 3, WHITE)
	padding(flash, 6, 10, 6, 10)
	local flashTitle = text({
		FontFace = FREDOKA,
		TextSize = 18,
		TextColor3 = WHITE,
		Size = UDim2.new(1, 0, 0, 22),
		ZIndex = 6,
		Parent = flash,
	})
	local flashBody = text({
		FontFace = BOLD,
		TextSize = 14,
		TextColor3 = WHITE,
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 24),
		ZIndex = 6,
		Parent = flash,
	})
	-- Out of the way while you train: on a phone it would sit over the minigame. On a phone it also
	-- hides on the first climb (GuideArrows), where it would cover the next stone.
	local climbing = false
	local function refreshTrackerShown()
		trackerGui.Enabled = player:GetAttribute("Training") ~= true and not climbing
	end
	player:GetAttributeChangedSignal("Training"):Connect(refreshTrackerShown)
	player:GetAttributeChangedSignal("GuideStop"):Connect(function()
		local camera = Workspace.CurrentCamera
		local now = player:GetAttribute("GuideStop") == "climb" and camera ~= nil and UiKit.isPhone(camera.ViewportSize)
		-- Only on a change: a catch reveal hides the HUD itself and mustn't be overruled.
		if now ~= climbing then
			climbing = now
			refreshTrackerShown()
		end
	end)
	refreshTrackerShown()
	trackerGui.Parent = playerGui

	local setTrackerAlert = UiKit.alert(holder)
	local setDailyAlert: (on: boolean) -> () = function() end

	local function refreshAlert()
		local new = state ~= nil and not state.loading and state.daily.new == true
		setTrackerAlert(new)
		setDailyAlert(new)
	end

	local function renderTracker()
		refreshAlert()
		if not state or state.loading then
			holder.Visible = false
			return
		end
		holder.Visible = true
		local main = state.main
		local bar = trackerBar:FindFirstChild("Track")
		if bar then
			bar:Destroy()
		end
		for _, child in trackerReward:GetChildren() do
			child:Destroy()
		end
		if main.finished then
			trackerHeader.Text = string.format("CLIMB LOG · CHAPTER %d DONE", main.chapter)
			trackerText.Text = main.text
			trackerCount.Text = ""
			local track = progressBar(trackerBar, { Name = "Track", Size = UDim2.new(1, -92, 0, 8) }, 1)
			track.AnchorPoint = Vector2.new(0, 0.5)
			track.Position = UDim2.fromScale(0, 0.5)
			return
		end
		trackerHeader.Text =
			string.format("STEP %d/%d · %s", main.stepNumber, main.stepCount, string.upper(main.giver))
		trackerText.Text = main.text
		trackerCount.Text = countText(main.progress, main.target)
		local track = progressBar(
			trackerBar,
			{ Name = "Track", Size = UDim2.new(1, -92, 0, 8) },
			if main.target > 0 then main.progress / main.target else 0
		)
		track.AnchorPoint = Vector2.new(0, 0.5)
		track.Position = UDim2.fromScale(0, 0.5)
		rewardPill(main.reward, 12, { Parent = trackerReward })
	end

	-- Plays queued notices one after another, then shows the current step.
	local function playQueue()
		if flashing then
			return
		end
		flashing = true
		while #queue > 0 do
			local notice = table.remove(queue, 1)
			if notice.kind == "chapter" then
				Toast.show(notice.text)
				flashTitle.Text = notice.text
				flashBody.Text = if state and state.main.finished
					then "Every chapter done!"
					else "Next chapter unlocked"
			else
				local label = if notice.kind == "daily"
					then "Daily done!"
					elseif notice.kind == "bonus" then "All dailies done!"
					else "Done!"
				flashTitle.Text = label .. (if notice.reward ~= "" then "  +" .. notice.reward else "")
				flashBody.Text = notice.text
			end
			holder.Visible = true
			flash.Visible = true
			flash.BackgroundTransparency = 1
			TweenService:Create(flash, FADE, { BackgroundTransparency = 0 }):Play()
			task.wait(FLASH_SECONDS)
		end
		local out = TweenService:Create(flash, FADE, { BackgroundTransparency = 1 })
		out:Play()
		out.Completed:Wait()
		flash.Visible = false
		flashing = false
		renderTracker()
	end

	---------------------------------------------------------------------------------------
	-- Panel
	---------------------------------------------------------------------------------------
	local gui = make("ScreenGui", {
		Name = "QuestMenu",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 6,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local dim = make("TextButton", {
		Name = "Dim",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local window = make("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PANEL_W, PANEL_H),
		BackgroundTransparency = 0,
		BackgroundColor3 = CREAM,
		Parent = gui,
	})
	corner(window, 18)
	stroke(window, 3, LINE)
	fitScale(make("UIScale", { Parent = window }), PANEL_W, PANEL_H, 0.9, 1.6)

	text({
		Name = "Title",
		Text = "Quests",
		FontFace = FREDOKA,
		TextSize = 26,
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.fromOffset(110, 44),
		Parent = window,
	})

	local tabsRow = make("Frame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(126, 12),
		Size = UDim2.fromOffset(300, 36),
		Parent = window,
	})
	list(tabsRow, true, 6)
	local function tabButton(name: string, order: number): TextButton
		local b = make("TextButton", {
			Name = name,
			Text = "",
			AutoButtonColor = true,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 36),
			LayoutOrder = order,
			BackgroundTransparency = 0,
			Parent = tabsRow,
		})
		corner(b)
		stroke(b, 2, LINE)
		padding(b, 0, 14, 0, 14)
		text({
			Name = "Label",
			FontFace = EXTRA,
			TextSize = 15,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 36),
			TextTruncate = Enum.TextTruncate.None,
			Parent = b,
		})
		return b
	end
	local mainTab = tabButton("ClimbLog", 1)
	local dailyTab = tabButton("Daily", 2)
	-- In its own empty frame after the tab: inside it, the "!" would stretch the tab.
	local dailyCorner = make("Frame", {
		Name = "DailyCorner",
		Size = UDim2.fromOffset(0, 36),
		LayoutOrder = 3,
		Parent = tabsRow,
	})
	setDailyAlert = UiKit.alert(dailyCorner, { Position = UDim2.fromOffset(-10, 3) })

	local close = make("TextButton", {
		Name = "Close",
		Text = "",
		AutoButtonColor = true,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(44, 44),
		BackgroundTransparency = 0,
		BackgroundColor3 = WHITE,
		Parent = window,
	})
	corner(close)
	stroke(close, 3, LINE)
	icon(
		"close",
		INK,
		22,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = close }
	)

	local body = make("ScrollingFrame", {
		Name = "Body",
		Position = UDim2.fromOffset(12, 60),
		Size = UDim2.new(1, -24, 1, -70),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = SOFT,
		Parent = window,
	})
	gui.Parent = playerGui

	list(body, false, 6)
	local footer: TextLabel? = nil
	local render: () -> ()

	-- A status badge: green check (done), yellow number (current), grey number (to come).
	local function badge(parent: Instance, status: string, number: number)
		local b = make("Frame", {
			Name = "Badge",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 0,
			BackgroundColor3 = if status == "done" then GREEN elseif status == "current" then YELLOW else TODO_FILL,
			Parent = parent,
		})
		corner(b)
		if status == "done" then
			icon("check", WHITE, 20, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Parent = b,
			})
		else
			text({
				Text = tostring(number),
				FontFace = EXTRA,
				TextSize = 15,
				TextColor3 = if status == "current" then INK else SOFT,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = b,
			})
		end
	end

	local function renderMain()
		local main = state.main
		local banner = make("Frame", {
			Name = "Chapter",
			Size = UDim2.new(1, -8, 0, 56),
			BackgroundTransparency = 0,
			BackgroundColor3 = PILL,
			LayoutOrder = 0,
			Parent = body,
		})
		corner(banner, 12)
		padding(banner, 6, 12, 6, 12)
		local done = 0
		for _, step in main.steps do
			if step.status == "done" then
				done += 1
			end
		end
		text({
			Text = string.format("Chapter %d · %s", main.chapter, main.chapterName),
			FontFace = FREDOKA,
			TextSize = 19,
			Size = UDim2.new(1, -90, 0, 24),
			Parent = banner,
		})
		text({
			Text = string.format("%d / %d steps", done, #main.steps),
			FontFace = EXTRA,
			TextSize = 13,
			TextColor3 = SOFT,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(90, 24),
			Parent = banner,
		})
		progressBar(banner, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 10) }, done / #main.steps)

		if main.finished then
			local note = make("Frame", {
				Name = "Next",
				Size = UDim2.new(1, -8, 0, 40),
				BackgroundTransparency = 0,
				BackgroundColor3 = GREEN_LIGHT,
				LayoutOrder = 1,
				Parent = body,
			})
			corner(note, 12)
			text({
				Text = main.text,
				FontFace = BOLD,
				TextSize = 15,
				TextColor3 = GREEN,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = note,
			})
		end

		for i, step in main.steps do
			local current = step.status == "current"
			local row = make("Frame", {
				Name = "Step" .. i,
				Size = UDim2.new(1, -8, 0, if current then 54 else 44),
				BackgroundTransparency = if current then 0 else 1,
				BackgroundColor3 = WHITE,
				LayoutOrder = 1 + i,
				Parent = body,
			})
			corner(row, 12)
			if current then
				stroke(row, 2, GREEN)
			end
			badge(row, step.status, i)
			local textColor = if step.status == "done" then SOFT else INK
			text({
				Text = step.text,
				FontFace = BOLD,
				TextSize = 15,
				TextColor3 = textColor,
				Position = UDim2.fromOffset(46, if current then 6 else 4),
				Size = UDim2.new(1, -200, 0, 20),
				Parent = row,
			})
			local sub = step.giver
			if current then
				sub = step.giver .. " · " .. countText(main.progress, main.target)
			end
			text({
				Text = sub,
				FontFace = SEMI,
				TextSize = 13,
				TextColor3 = SOFT,
				Position = UDim2.fromOffset(46, if current then 26 else 24),
				Size = UDim2.new(1, -200, 0, 16),
				Parent = row,
			})
			if current then
				progressBar(
					row,
					{ Position = UDim2.new(0, 46, 1, -9), Size = UDim2.new(1, -200, 0, 5) },
					if main.target > 0 then main.progress / main.target else 0
				)
			end
			rewardPill(step.reward, 13, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				BackgroundColor3 = if step.status == "done" then TODO_FILL else PILL,
				Parent = row,
			})
		end
	end

	local function resetsIn(): number
		return state.daily.resetsAt - (os.time() + clockOffset)
	end

	local function renderDaily()
		local daily = state.daily
		local rendering = state
		if daily.new then
			daily.new = false
			refreshAlert()
			task.spawn(pcall, remote.InvokeServer, remote, "seenDaily")
		end
		for i, quest in daily.list do
			local card = make("Frame", {
				Name = "Daily" .. i,
				Size = UDim2.new(1, -8, 0, 62),
				BackgroundTransparency = 0,
				BackgroundColor3 = if quest.done then GREEN_LIGHT else WHITE,
				LayoutOrder = i,
				Parent = body,
			})
			corner(card, 12)
			stroke(card, 2, if quest.done then GREEN else LINE)
			badge(card, if quest.done then "done" else "current", i)
			text({
				Text = quest.text,
				FontFace = BOLD,
				TextSize = 16,
				TextColor3 = INK,
				Position = UDim2.fromOffset(46, 7),
				Size = UDim2.new(1, -230, 0, 22),
				Parent = card,
			})
			progressBar(
				card,
				{ Position = UDim2.fromOffset(46, 36), Size = UDim2.new(1, -300, 0, 10) },
				quest.progress / math.max(1, quest.target)
			)
			text({
				Text = if quest.done then "Done!" else countText(quest.progress, quest.target),
				FontFace = EXTRA,
				TextSize = 13,
				TextColor3 = if quest.done then GREEN else SOFT,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -184, 0, 32),
				Size = UDim2.fromOffset(60, 18),
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = card,
			})
			rewardPill(quest.reward, 13, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 7),
				Parent = card,
			})
			if not quest.done and daily.rerollsLeft > 0 then
				local swap = make("TextButton", {
					Name = "Swap",
					Text = "",
					AutoButtonColor = true,
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -8, 1, -6),
					Size = UDim2.fromOffset(74, 24),
					BackgroundTransparency = 0,
					BackgroundColor3 = WHITE,
					Parent = card,
				})
				corner(swap)
				stroke(swap, 2, LINE)
				icon("spin", INK, 14, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 8, 0.5, 0),
					Parent = swap,
				})
				text({
					Text = "Swap",
					FontFace = EXTRA,
					TextSize = 13,
					Position = UDim2.fromOffset(28, 0),
					Size = UDim2.new(1, -30, 1, 0),
					Parent = swap,
				})
				swap.Activated:Connect(function()
					if state ~= rendering then
						return
					end
					local ok, answer = pcall(function()
						return remote:InvokeServer("reroll", i)
					end)
					if ok and type(answer) == "table" and not answer.loading then
						if answer.message then
							Toast.show(answer.message)
						end
						state = answer
						render()
					end
				end)
			end
		end

		local bonus = make("Frame", {
			Name = "Bonus",
			Size = UDim2.new(1, -8, 0, 40),
			BackgroundTransparency = 0,
			BackgroundColor3 = if daily.bonusDone then GREEN_LIGHT else PILL,
			LayoutOrder = 10,
			Parent = body,
		})
		corner(bonus, 12)
		local doneCount = 0
		for _, quest in daily.list do
			if quest.done then
				doneCount += 1
			end
		end
		text({
			Text = if daily.bonusDone
				then "All done today! Bonus collected"
				else string.format("Finish all %d for a bonus (%d/%d)", #daily.list, doneCount, #daily.list),
			FontFace = BOLD,
			TextSize = 15,
			TextColor3 = if daily.bonusDone then GREEN else INK,
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -170, 1, 0),
			Parent = bonus,
		})
		rewardPill(daily.bonusReward, 13, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Parent = bonus,
		})

		footer = text({
			Name = "Footer",
			FontFace = SEMI,
			TextSize = 13,
			TextColor3 = SOFT,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, -8, 0, 22),
			LayoutOrder = 11,
			Parent = body,
		})
	end

	local function refreshFooter()
		if footer and state and not state.loading then
			local swaps = state.daily.rerollsLeft
			footer.Text = string.format(
				"New quests in %s · %s",
				durationText(resetsIn()),
				if swaps > 0 then string.format("%d free swap left", swaps) else "no swaps left today"
			)
		end
	end

	local function setTabLook(button: TextButton, on: boolean, label: string)
		button.BackgroundColor3 = if on then GREEN else WHITE
		local l = button:FindFirstChild("Label") :: TextLabel
		l.Text = label
		l.TextColor3 = if on then WHITE else INK
	end

	render = function()
		renderTracker()
		if not gui.Enabled then
			return
		end
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		footer = nil
		if not state or state.loading then
			return
		end
		local doneCount = 0
		for _, quest in state.daily.list do
			if quest.done then
				doneCount += 1
			end
		end
		setTabLook(mainTab, tab == "main", "Climb Log")
		setTabLook(dailyTab, tab == "daily", string.format("Daily %d/%d", doneCount, #state.daily.list))
		if tab == "main" then
			renderMain()
		else
			renderDaily()
			refreshFooter()
		end
	end

	local function receive(newState: any)
		if type(newState) ~= "table" or newState.loading then
			return
		end
		state = newState
		if newState.daily and newState.daily.now then
			clockOffset = newState.daily.now - os.time()
		end
		latest = newState
		for _, fn in listeners do
			task.spawn(fn, newState)
		end
	end

	local function open(which: string?)
		tab = which or tab
		gui.Enabled = true
		render()
	end

	QuestHud.open = open

	UiKit.menu(gui, function()
		gui.Enabled = false
	end)
	tracker.Activated:Connect(function()
		if gui.Enabled then
			gui.Enabled = false
		else
			open("main")
		end
	end)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)
	dim.Activated:Connect(function()
		gui.Enabled = false
	end)
	mainTab.Activated:Connect(function()
		open("main")
	end)
	dailyTab.Activated:Connect(function()
		open("daily")
	end)

	changed.OnClientEvent:Connect(function(newState, notices)
		receive(newState)
		if type(notices) == "table" then
			for _, notice in notices do
				table.insert(queue, notice)
			end
		end
		if not flashing then
			renderTracker()
		end
		if gui.Enabled then
			render()
		end
		if #queue > 0 then
			task.spawn(playQueue)
		end
	end)

	-- The daily reset countdown.
	task.spawn(function()
		while true do
			task.wait(1)
			if gui.Enabled and tab == "daily" then
				refreshFooter()
			end
		end
	end)

	-- First state: ask until the save has loaded.
	for _ = 1, 30 do
		local ok, answer = pcall(function()
			return remote:InvokeServer("state")
		end)
		if ok and type(answer) == "table" and not answer.loading then
			receive(answer)
			render()
			break
		end
		task.wait(1)
	end
end

return QuestHud
