--[[
	UiKit: the game's shared UI parts (design canvas "Bounce To The Clouds: buttons and bounce
	minigame", 2026-12-22). Same cream, ink and Fredoka look as the Critters menu.

	UiKit.key(spec) makes a "toy key": a rounded face with a darker lip under it and a white edge.
	It sinks onto its lip while pressed and lifts a little under the mouse. Colours say what a key
	does: yellow = travel or buy, green / blue = menus, red = stop or drop, cream = neutral,
	locked = can't be used yet.

	  local plot = UiKit.key({ Name = "Plot", Icon = "house", Label = "Plot", Palette = "yellow",
	      Width = 108, Height = 50, Parent = row })
	  plot.button.Activated:Connect(...)
	  plot.setPalette("locked")
	  plot.setLabel("Plot!")

	UiKit.dockKey(...) adds a menu tile to the shared dock on the left: a column low on the screen
	on desktop, small tiles without words in the top right corner on a phone. Both keep the view of
	the plaza's launch pads open.

	UiKit.alert(parent) puts a small red "!" on the top right corner of a key, for "there's something
	to do in here". It starts hidden; call the function it returns with true or false.

	UiKit.menu(gui, close) makes a window one of the menus: opening one closes the others.

	Every ScreenGui that shows these must use ZIndexBehavior.Sibling (UiKit.screen does).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UiIcons = require(script.Parent.UiIcons)

local UiKit = {}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

UiKit.INK = hex("462D0A")
UiKit.SOFT = hex("7A6243")
UiKit.CREAM = hex("FFFAEE")
UiKit.LINE = hex("EADCC0")
UiKit.PILL = hex("F3E6CB")
UiKit.TRACK = hex("E3D3B0")
UiKit.SHADOW = hex("D9C49A")
UiKit.WHITE = hex("FFFFFF")
UiKit.GREEN = hex("1F9D57")
UiKit.GREEN_DARK = hex("157443")
UiKit.GOLD = hex("FFC93C")
UiKit.GOLD_DARK = hex("B87408")
UiKit.RED = hex("D94736")
UiKit.BLUE = hex("2A80D2")

UiKit.TITLE = Font.fromEnum(Enum.Font.FredokaOne)
UiKit.BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)

type Palette = { top: Color3, base: Color3, lip: Color3, text: Color3 }
UiKit.PALETTES = {
	yellow = { top = hex("FFDB70"), base = hex("FFC02E"), lip = hex("CF8410"), text = hex("4F2F05") },
	green = { top = hex("3FBE77"), base = hex("1F9D57"), lip = hex("125F37"), text = hex("FFFFFF") },
	blue = { top = hex("4FAEF2"), base = hex("2A80D2"), lip = hex("1A5593"), text = hex("FFFFFF") },
	red = { top = hex("F4705F"), base = hex("D94736"), lip = hex("972A1B"), text = hex("FFFFFF") },
	cream = { top = hex("FFFFFF"), base = hex("FFF3DA"), lip = hex("D9C49A"), text = hex("462D0A") },
	locked = { top = hex("F1E8D4"), base = hex("E6DAC0"), lip = hex("C6B591"), text = hex("6B5230") },
} :: { [string]: Palette }

-- A phone is any screen under this height (same rule as the Critters menu).
local PHONE_HEIGHT = 600
local PHONE_SCALE = 0.92
local LIP = 5
local PRESS = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local ALERT_SIZE = 24
local ALERT_POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local RELEASE = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

---------------------------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------------------------

-- Instance.new with properties; frames and labels start with no background unless they're given a
-- BackgroundColor3.
function UiKit.make(class: string, props: { [string]: any }?): any
	local inst = Instance.new(class) :: any
	local given = props or {}
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		if given.BackgroundColor3 == nil then
			inst.BackgroundTransparency = 1
		end
	end
	for key, value in given do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	inst.Parent = given.Parent
	return inst
end
local make = UiKit.make

-- Rounded corners: px, or fully round without it.
function UiKit.corner(parent: Instance, px: number?)
	make("UICorner", { CornerRadius = if px then UDim.new(0, px) else UDim.new(0.5, 0), Parent = parent })
end

function UiKit.stroke(parent: Instance, thickness: number, color: Color3): UIStroke
	return make("UIStroke", {
		Thickness = thickness,
		Color = color,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function UiKit.gradient(parent: Instance, top: Color3, bottom: Color3): UIGradient
	return make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90, Parent = parent })
end

function UiKit.list(parent: Instance, horizontal: boolean, gap: number): UIListLayout
	return make("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
		Parent = parent,
	})
end

-- A label in the body font, left aligned, sized to its text unless given a Size.
function UiKit.text(props: { [string]: any }): TextLabel
	local all: { [string]: any } = {
		FontFace = UiKit.BODY,
		TextColor3 = UiKit.INK,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	if props.Size == nil then
		all.AutomaticSize = Enum.AutomaticSize.XY
	end
	for key, value in props do
		all[key] = value
	end
	return make("TextLabel", all)
end
local text = UiKit.text

function UiKit.icon(name: string, size: number, color: Color3?, color2: Color3?, props: { [string]: any }?): Frame
	local f = UiIcons.make(name, color, color2)
	f.Size = UDim2.fromOffset(size, size)
	if props then
		for key, value in props do
			(f :: any)[key] = value
		end
	end
	return f
end

function UiKit.screen(name: string, props: { [string]: any }?): ScreenGui
	local gui = make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	if props then
		for key, value in props do
			gui[key] = value
		end
	end
	return gui
end

-- A cream plate with a white edge and a lip under it, for counters and headers (not pressable).
-- Returns the holder (place it) and the plate (put things in it).
function UiKit.plate(props: { [string]: any }, radius: number?): (Frame, Frame)
	local holder = make("Frame", props)
	local lip = make("Frame", {
		Name = "Lip",
		Position = UDim2.fromOffset(0, LIP),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiKit.SHADOW,
		ZIndex = 1,
		Parent = holder,
	})
	UiKit.corner(lip, radius)
	UiKit.stroke(lip, 3, UiKit.SHADOW)
	local plate = make("Frame", {
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiKit.CREAM,
		ZIndex = 2,
		Parent = holder,
	})
	UiKit.corner(plate, radius)
	UiKit.stroke(plate, 3, UiKit.WHITE)
	return holder, plate
end

---------------------------------------------------------------------------------------------
-- Screen size
---------------------------------------------------------------------------------------------

-- Calls fn(viewportSize) now and whenever the screen changes size.
function UiKit.onViewport(fn: (Vector2) -> ())
	local connection: RBXScriptConnection? = nil
	local function update()
		local camera = Workspace.CurrentCamera
		fn(if camera then camera.ViewportSize else Vector2.new(1280, 720))
	end
	local function watch()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
end

function UiKit.isPhone(view: Vector2): boolean
	return view.Y < PHONE_HEIGHT
end

function UiKit.hudScale(view: Vector2): number
	return if UiKit.isPhone(view) then PHONE_SCALE else 1
end

-- True if the player asked their device for less movement: skip shakes and bursts then.
function UiKit.reducedMotion(): boolean
	return GuiService.ReducedMotionEnabled
end

---------------------------------------------------------------------------------------------
-- Toy keys
---------------------------------------------------------------------------------------------

export type KeySpec = {
	Name: string,
	Width: number,
	Height: number,
	Palette: string,
	Icon: string?,
	-- The icon's second colour (a flag's cloth). Default: the key's own face colour.
	IconColor2: Color3?,
	IconSize: number?,
	Label: string?,
	LabelSize: number?,
	-- true: icon above the label (menu tiles). Default: side by side.
	Stacked: boolean?,
	-- Corner radius in px. Default: fully round.
	Radius: number?,
	LayoutOrder: number?,
	Parent: Instance?,
}

export type Key = {
	button: TextButton,
	face: Frame,
	-- The icon and label sit in here; add more with a LayoutOrder above 2.
	content: Frame,
	label: TextLabel?,
	setPalette: (name: string) -> (),
	setLabel: (value: string) -> (),
	-- Fills the face from the left (0..1) in pale gold: how close a locked key is. nil = off.
	setProgress: (ratio: number?) -> (),
}

local PROGRESS_FILL = hex("FFE3A0")

function UiKit.key(spec: KeySpec): Key
	local look = UiKit.PALETTES[spec.Palette]
	local button = make("TextButton", {
		Name = spec.Name,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(spec.Width, spec.Height),
		BackgroundColor3 = look.lip,
		LayoutOrder = spec.LayoutOrder or 0,
	})
	UiKit.corner(button, spec.Radius)
	UiKit.stroke(button, 3, UiKit.WHITE)

	-- The face's own colour stays white: the gradient paints it.
	local face = make("Frame", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -LIP),
		BackgroundColor3 = UiKit.WHITE,
		Parent = button,
	})
	UiKit.corner(face, spec.Radius)
	local paint = UiKit.gradient(face, look.top, look.base)
	local inset = math.floor((spec.Radius or spec.Height / 2) * 0.7)
	local shine = make("Frame", {
		Name = "Shine",
		Position = UDim2.fromOffset(inset, 4),
		Size = UDim2.new(1, -2 * inset, 0, 4),
		BackgroundColor3 = UiKit.WHITE,
		BackgroundTransparency = 0.55,
		Parent = face,
	})
	UiKit.corner(shine)

	local content = make("Frame", {
		Name = "Content",
		-- Centred, so a UIScale put in it shrinks towards the middle.
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, if spec.Stacked then 3 else 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = face,
	})
	UiKit.list(content, not spec.Stacked, if spec.Stacked then 1 else 7)

	local palette = spec.Palette
	local progress: number? = nil
	local icon: Frame? = nil
	local label: TextLabel? = nil
	if spec.Label then
		label = text({
			Name = "Label",
			Text = spec.Label,
			FontFace = UiKit.TITLE,
			TextSize = spec.LabelSize or 19,
			LayoutOrder = 2,
			Parent = content,
		})
	end

	local function repaint()
		local now = UiKit.PALETTES[palette]
		button.BackgroundColor3 = now.lip
		shine.Visible = palette ~= "locked"
		if progress and progress > 0 and progress < 1 then
			-- A hard step in a left-to-right gradient, so the fill follows the rounded corners.
			local at = math.clamp(progress, 0.01, 0.98)
			paint.Rotation = 0
			paint.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, PROGRESS_FILL),
				ColorSequenceKeypoint.new(at, PROGRESS_FILL),
				ColorSequenceKeypoint.new(at + 0.005, now.base),
				ColorSequenceKeypoint.new(1, now.base),
			})
		else
			paint.Rotation = 90
			paint.Color = ColorSequence.new(now.top, now.base)
		end
		if label then
			label.TextColor3 = now.text
		end
		if icon then
			icon:Destroy()
			icon = nil
		end
		if spec.Icon then
			local second = if spec.IconColor2 and palette ~= "locked"
				then spec.IconColor2
				elseif spec.IconColor2 then now.text
				else now.top:Lerp(now.base, 0.5)
			icon = UiKit.icon(spec.Icon, spec.IconSize or 24, now.text, second, { LayoutOrder = 1, Parent = content })
		end
	end
	repaint()

	-- Press feedback. The button itself never moves, so the touch target stays put.
	local function moveFace(y: number, info: TweenInfo)
		TweenService:Create(face, info, { Position = UDim2.fromOffset(0, y) }):Play()
	end
	button.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			moveFace(LIP - 1, PRESS)
		elseif input.UserInputType == Enum.UserInputType.MouseMovement then
			moveFace(-2, PRESS)
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseMovement
		then
			moveFace(0, RELEASE)
		end
	end)

	button.Parent = spec.Parent
	return {
		button = button,
		face = face,
		content = content,
		label = label,
		setPalette = function(name: string)
			if name ~= palette then
				palette = name
				repaint()
			end
		end,
		setLabel = function(value: string)
			if label then
				label.Text = value
			end
		end,
		setProgress = function(ratio: number?)
			if ratio ~= progress then
				progress = ratio
				repaint()
			end
		end,
	}
end

-- A red "!" on the top right corner of `parent`, hidden until the function it returns is called with
-- true. It pops in when it appears. Pass props to place it elsewhere.
function UiKit.alert(parent: Instance, props: { [string]: any }?): (on: boolean) -> ()
	local all: { [string]: any } = {
		Name = "Alert",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -5, 0, 5),
		Size = UDim2.fromOffset(ALERT_SIZE, ALERT_SIZE),
		BackgroundColor3 = UiKit.RED,
		Visible = false,
		ZIndex = 8,
		Parent = parent,
	}
	if props then
		for key, value in props do
			all[key] = value
		end
	end
	local badge = make("Frame", all)
	UiKit.corner(badge)
	UiKit.stroke(badge, 2, UiKit.WHITE)
	text({
		Name = "Mark",
		Text = "!",
		FontFace = UiKit.TITLE,
		TextSize = 18,
		TextColor3 = UiKit.WHITE,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = badge,
	})
	local scale = make("UIScale", { Parent = badge })
	return function(on: boolean)
		if on and not badge.Visible and not UiKit.reducedMotion() then
			scale.Scale = 0.3
			TweenService:Create(scale, ALERT_POP, { Scale = 1 }):Play()
		end
		badge.Visible = on
	end
end

-- A round cream close button with an X.
function UiKit.closeKey(size: number, parent: Instance): Key
	return UiKit.key({
		Name = "Close",
		Width = size,
		Height = size,
		Palette = "cream",
		Icon = "close",
		IconSize = math.floor(size * 0.46),
		Parent = parent,
	})
end

---------------------------------------------------------------------------------------------
-- The menu dock (left side)
---------------------------------------------------------------------------------------------

local DOCK_TILE = 64
-- On a phone the tiles shrink to 48 px and show only their icon, drawn larger.
local DOCK_PHONE_SCALE = 0.75
local DOCK_PHONE_ICON = 1.3
local DOCK_NARROW = 830
local dock: Frame? = nil

local function getDock(): Frame
	local existing = dock
	if existing then
		return existing
	end
	local player = Players.LocalPlayer
	local gui = UiKit.screen("MenuDock")
	local frame = make("Frame", { Name = "Dock", AutomaticSize = Enum.AutomaticSize.XY, Parent = gui })
	local scale = make("UIScale", { Parent = frame })
	local layout = UiKit.list(frame, false, 12)
	dock = frame
	local current = Vector2.new(1280, 720)
	local function place()
		local view = current
		-- On a phone the bounce minigame needs this space.
		frame.Visible = not (UiKit.isPhone(view) and player:GetAttribute("Training") == true)
		if UiKit.isPhone(view) then
			scale.Scale = DOCK_PHONE_SCALE
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.Padding = UDim.new(0, 14)
			-- Top right, clear of the pads' labels. Most phones have no room beside the Plot,
			-- Spawn and Drop keys, so there the tiles drop below them.
			frame.AnchorPoint = Vector2.new(1, 0)
			frame.Position = UDim2.new(1, -13, 0, if gui.AbsoluteSize.X < DOCK_NARROW then 66 else 8)
		else
			scale.Scale = 1
			layout.FillDirection = Enum.FillDirection.Vertical
			layout.Padding = UDim.new(0, 12)
			-- A tablet has its thumbstick in the bottom corner: the dock stays above it there.
			local tablet = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			frame.AnchorPoint = Vector2.new(0, if tablet then 0.5 else 1)
			frame.Position = if tablet then UDim2.new(0, 16, 0.4, 0) else UDim2.new(0, 16, 1, -24)
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	UiKit.onViewport(function(view: Vector2)
		current = view
		place()
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	player:GetAttributeChangedSignal("Training"):Connect(place)
	return frame
end

-- The dock itself, for things that have to stay clear of it.
function UiKit.dock(): Frame
	return getDock()
end

function UiKit.dockKey(name: string, iconName: string, palette: string, order: number): Key
	local key = UiKit.key({
		Name = name,
		Width = DOCK_TILE,
		Height = DOCK_TILE,
		Palette = palette,
		Icon = iconName,
		IconSize = 30,
		Label = name,
		LabelSize = 13,
		Stacked = true,
		Radius = 18,
		LayoutOrder = order,
		Parent = getDock(),
	})
	local contentScale = make("UIScale", { Parent = key.content })
	UiKit.onViewport(function(view: Vector2)
		local phone = UiKit.isPhone(view)
		contentScale.Scale = if phone then DOCK_PHONE_ICON else 1
		key.content.Position = UDim2.new(0.5, 0, 0.5, if phone then 0 else 3)
		if key.label then
			key.label.Visible = not phone
		end
	end)
	return key
end

---------------------------------------------------------------------------------------------
-- Menus: one window at a time
---------------------------------------------------------------------------------------------

type Menu = { gui: ScreenGui, close: () -> () }
local menus: { Menu } = {}

-- Makes `gui` a menu: opening it closes any other. Roblox's player list hides while a menu is
-- open, because it draws over our windows and takes the clicks meant for their X.
function UiKit.menu(gui: ScreenGui, close: () -> ())
	table.insert(menus, { gui = gui, close = close })
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		local anyOpen = gui.Enabled
		for _, other in menus do
			if other.gui ~= gui and other.gui.Enabled then
				anyOpen = true
				if gui.Enabled then
					other.close()
				end
			end
		end
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not anyOpen)
	end)
end

-- Whether any menu window is open.
function UiKit.menuOpen(): boolean
	for _, menu in menus do
		if menu.gui.Enabled then
			return true
		end
	end
	return false
end

return UiKit
