--[[
	UiIcons: the Critters menu's icons, drawn from Frames so they need no uploaded images
	(art/ui design, "Icon set"). Roblox fonts have no glyphs for these, and emoji don't render.

	UiIcons.make(name, color?, color2?) -> Frame
	  color2 fills an icon's holes and details (the gear's middle, a flag's cloth); default white.
	  A transparent square Frame (Size 1x1 scale: size it yourself). Every piece uses scale
	  coordinates, so the icon scales with its frame. Names: coin, fence, sort, chevronDown,
	  chevronLeft, chevronRight, arrowDown, close, plus, lock, cloud, kite, sunny, stormy, rainbow, galaxy,
	  sparkle, spin, feather, check, paw, book, gear, house, flag, stop, up, drop, run, spring, auto,
	  sound, note, shop, gift, ribbon, raindrops, bolt.
]]

local UiIcons = {}

local INK = Color3.fromRGB(70, 45, 10)

local function corner(parent: Instance, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.5, 0)
	c.Parent = parent
end

-- A rounded bar centred on (x, y), w by h (all fractions of the icon), turned by rot degrees.
local function bar(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, rot: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	f.Parent = parent
	corner(f, 0.5)
	return f
end

local function rect(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	rot: number?,
	round: number?
): Frame
	local f = bar(parent, x, y, w, h, color, rot)
	local c = f:FindFirstChildOfClass("UICorner") :: UICorner
	c.CornerRadius = UDim.new(round or 0.15, 0)
	return f
end

local function dot(parent: Instance, x: number, y: number, d: number, color: Color3): Frame
	local f = bar(parent, x, y, d, d, color)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Parent = f
	return f
end

-- A ring (circle outline) centred on (x, y), diameter d, line thickness in px (scaled by UIScale
-- like everything else).
local function ring(parent: Instance, x: number, y: number, d: number, color: Color3, thickness: number): Frame
	local f = dot(parent, x, y, d, color)
	f.BackgroundTransparency = 1
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = f
	return f
end

local function cloud(parent: Instance, color: Color3, yShift: number?)
	local dy = yShift or 0
	dot(parent, 0.34, 0.6 + dy, 0.34, color)
	dot(parent, 0.55, 0.47 + dy, 0.44, color)
	dot(parent, 0.74, 0.61 + dy, 0.3, color)
	rect(parent, 0.54, 0.69 + dy, 0.42, 0.17, color, 0, 0.3)
end

-- 4-point star: a diamond with its sides pinched by two crossing thin diamonds.
local function star(parent: Instance, x: number, y: number, s: number, color: Color3)
	rect(parent, x, y, s * 0.42, s * 0.42, color, 45, 0.1)
	rect(parent, x, y, s * 0.16, s, color, 0, 0.5)
	rect(parent, x, y, s, s * 0.16, color, 0, 0.5)
end

local DRAW: { [string]: (Frame, Color3, Color3) -> () } = {
	coin = function(f)
		dot(f, 0.5, 0.5, 0.88, Color3.fromHex("E8901A"))
		dot(f, 0.5, 0.5, 0.63, Color3.fromHex("FFB938"))
		bar(f, 0.5, 0.5, 0.11, 0.35, Color3.fromHex("E8901A"))
	end,
	fence = function(f, c)
		for _, x in { 0.21, 0.5, 0.79 } do
			rect(f, x, 0.56, 0.17, 0.66, c, 0, 0.35)
		end
		rect(f, 0.5, 0.47, 0.88, 0.1, c, 0, 0.2)
		rect(f, 0.5, 0.68, 0.88, 0.1, c, 0, 0.2)
	end,
	sort = function(f, c)
		for i, w in { 0.67, 0.46, 0.25 } do
			local y = 0.27 + (i - 1) * 0.23
			bar(f, 0.17 + w / 2, y, w, 0.12, c)
		end
	end,
	chevronDown = function(f, c)
		bar(f, 0.38, 0.52, 0.36, 0.12, c, 45)
		bar(f, 0.62, 0.52, 0.36, 0.12, c, -45)
	end,
	chevronLeft = function(f, c)
		bar(f, 0.48, 0.38, 0.36, 0.13, c, -45)
		bar(f, 0.48, 0.62, 0.36, 0.13, c, 45)
	end,
	chevronRight = function(f, c)
		bar(f, 0.52, 0.38, 0.36, 0.13, c, 45)
		bar(f, 0.52, 0.62, 0.36, 0.13, c, -45)
	end,
	arrowDown = function(f, c)
		bar(f, 0.5, 0.42, 0.12, 0.56, c)
		bar(f, 0.39, 0.6, 0.34, 0.12, c, 45)
		bar(f, 0.61, 0.6, 0.34, 0.12, c, -45)
	end,
	close = function(f, c)
		bar(f, 0.5, 0.5, 0.72, 0.14, c, 45)
		bar(f, 0.5, 0.5, 0.72, 0.14, c, -45)
	end,
	plus = function(f, c)
		bar(f, 0.5, 0.5, 0.56, 0.13, c)
		bar(f, 0.5, 0.5, 0.13, 0.56, c)
	end,
	lock = function(f, c)
		ring(f, 0.5, 0.36, 0.42, c, 2)
		rect(f, 0.5, 0.66, 0.64, 0.44, c, 0, 0.2)
	end,
	cloud = function(f, c)
		cloud(f, c)
	end,
	kite = function(f, c)
		local d = rect(f, 0.5, 0.46, 0.5, 0.5, c, 45, 0.1)
		d.BackgroundTransparency = 1
		local s = Instance.new("UIStroke")
		s.Color = c
		s.Thickness = 2
		s.Parent = d
		bar(f, 0.5, 0.46, 0.07, 0.68, c)
		bar(f, 0.5, 0.46, 0.68, 0.07, c)
		bar(f, 0.47, 0.9, 0.07, 0.16, c, 25)
	end,
	sunny = function(f, c)
		dot(f, 0.5, 0.5, 0.38, c)
		for i = 0, 7 do
			local a = math.rad(i * 45)
			bar(f, 0.5 + math.cos(a) * 0.36, 0.5 + math.sin(a) * 0.36, 0.1, 0.16, c, i * 45 + 90)
		end
	end,
	stormy = function(f, c)
		cloud(f, c, -0.08)
		rect(f, 0.5, 0.78, 0.1, 0.3, Color3.new(1, 1, 1), 25, 0.2)
	end,
	rainbow = function(f, c)
		local clip = Instance.new("Frame")
		clip.BackgroundTransparency = 1
		clip.Size = UDim2.fromScale(1, 0.72)
		clip.ClipsDescendants = true
		clip.Parent = f
		-- rings sized in the parent's terms: the clip is 0.72 tall, so scale y by 1/0.72
		local outer = ring(clip, 0.5, 0.72 / 0.72, 0.7, c, 2.6)
		outer.Position = UDim2.fromScale(0.5, 1)
		local inner = ring(clip, 0.5, 1, 0.34, c, 2.6)
		inner.Position = UDim2.fromScale(0.5, 1)
		star(f, 0.82, 0.2, 0.26, c)
	end,
	galaxy = function(f, c)
		star(f, 0.45, 0.55, 0.72, c)
		star(f, 0.8, 0.2, 0.26, c)
	end,
	sparkle = function(f, c)
		star(f, 0.5, 0.5, 0.9, c)
	end,
	feather = function(f)
		-- A pale blue plume with a darker quill: Feathers, the scarce currency.
		local plume = bar(f, 0.54, 0.44, 0.38, 0.78, Color3.fromHex("BFE3FF"), 35)
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromHex("4E8FC9")
		s.Thickness = 1.6
		s.Parent = plume
		bar(f, 0.47, 0.54, 0.07, 0.8, Color3.fromHex("4E8FC9"), 35)
	end,
	check = function(f, c)
		bar(f, 0.36, 0.58, 0.32, 0.14, c, 45)
		bar(f, 0.6, 0.48, 0.56, 0.14, c, -50)
	end,
	paw = function(f, c)
		bar(f, 0.5, 0.67, 0.52, 0.42, c)
		bar(f, 0.17, 0.45, 0.2, 0.24, c, -15)
		bar(f, 0.38, 0.25, 0.2, 0.26, c)
		bar(f, 0.62, 0.25, 0.2, 0.26, c)
		bar(f, 0.83, 0.45, 0.2, 0.24, c, 15)
	end,
	book = function(f, c, c2)
		rect(f, 0.28, 0.5, 0.4, 0.66, c, 0, 0.14)
		rect(f, 0.72, 0.5, 0.4, 0.66, c, 0, 0.14)
		bar(f, 0.5, 0.52, 0.06, 0.7, c2)
		for _, x in { 0.28, 0.72 } do
			bar(f, x, 0.36, 0.22, 0.07, c2)
			bar(f, x, 0.5, 0.22, 0.07, c2)
		end
	end,
	gear = function(f, c, c2)
		for i = 0, 3 do
			rect(f, 0.5, 0.5, 0.2, 0.94, c, i * 45, 0.25)
		end
		dot(f, 0.5, 0.5, 0.68, c)
		dot(f, 0.5, 0.5, 0.28, c2)
	end,
	house = function(f, c, c2)
		rect(f, 0.73, 0.28, 0.12, 0.26, c, 0, 0.1)
		rect(f, 0.5, 0.42, 0.54, 0.54, c, 45, 0.1)
		rect(f, 0.5, 0.66, 0.54, 0.44, c, 0, 0.12)
		rect(f, 0.5, 0.75, 0.17, 0.26, c2, 0, 0.2)
	end,
	flag = function(f, c, c2)
		rect(f, 0.58, 0.32, 0.56, 0.4, c2, 0, 0.15)
		bar(f, 0.26, 0.52, 0.12, 0.88, c)
	end,
	stop = function(f, c)
		rect(f, 0.5, 0.5, 0.6, 0.6, c, 0, 0.22)
	end,
	up = function(f, c)
		bar(f, 0.5, 0.56, 0.17, 0.66, c)
		bar(f, 0.35, 0.37, 0.46, 0.17, c, -45)
		bar(f, 0.65, 0.37, 0.46, 0.17, c, 45)
	end,
	drop = function(f, c)
		bar(f, 0.5, 0.36, 0.16, 0.52, c)
		bar(f, 0.37, 0.5, 0.4, 0.16, c, 45)
		bar(f, 0.63, 0.5, 0.4, 0.16, c, -45)
		bar(f, 0.5, 0.88, 0.74, 0.13, c)
	end,
	run = function(f, c)
		for _, x in { 0.32, 0.66 } do
			bar(f, x, 0.37, 0.42, 0.15, c, 45)
			bar(f, x, 0.63, 0.42, 0.15, c, -45)
		end
	end,
	spring = function(f, c)
		bar(f, 0.5, 0.14, 0.8, 0.14, c)
		bar(f, 0.5, 0.86, 0.8, 0.14, c)
		for i, y in { 0.32, 0.5, 0.68 } do
			bar(f, 0.5, y, 0.62, 0.1, c, if i % 2 == 1 then 14 else -14)
		end
	end,
	auto = function(f, c, c2)
		-- an "endless" sign: two rings side by side
		for _, x in { 0.27, 0.73 } do
			dot(f, x, 0.5, 0.5, c)
		end
		for _, x in { 0.27, 0.73 } do
			dot(f, x, 0.5, 0.26, c2)
		end
	end,
	sound = function(f, c)
		rect(f, 0.2, 0.5, 0.24, 0.32, c, 0, 0.15)
		rect(f, 0.36, 0.5, 0.34, 0.34, c, 45, 0.1)
		bar(f, 0.7, 0.5, 0.09, 0.34, c)
		bar(f, 0.88, 0.5, 0.09, 0.6, c)
	end,
	note = function(f, c)
		dot(f, 0.28, 0.76, 0.28, c)
		dot(f, 0.72, 0.68, 0.28, c)
		rect(f, 0.38, 0.48, 0.09, 0.58, c, 0, 0)
		rect(f, 0.82, 0.4, 0.09, 0.58, c, 0, 0)
		rect(f, 0.6, 0.18, 0.54, 0.17, c, -9, 0.1)
	end,
	shop = function(f, c, c2)
		-- a carrier bag with a cloud on it
		bar(f, 0.36, 0.24, 0.09, 0.34, c)
		bar(f, 0.64, 0.24, 0.09, 0.34, c)
		bar(f, 0.5, 0.11, 0.37, 0.09, c)
		rect(f, 0.5, 0.62, 0.78, 0.6, c, 0, 0.18)
		dot(f, 0.36, 0.65, 0.18, c2)
		dot(f, 0.5, 0.59, 0.26, c2)
		dot(f, 0.65, 0.65, 0.18, c2)
		bar(f, 0.505, 0.69, 0.44, 0.1, c2)
	end,
	gift = function(f)
		local red, dark, gold = Color3.fromHex("E45645"), Color3.fromHex("C93A2A"), Color3.fromHex("FFC93C")
		bar(f, 0.37, 0.18, 0.3, 0.16, gold, 28)
		bar(f, 0.63, 0.18, 0.3, 0.16, gold, -28)
		rect(f, 0.5, 0.67, 0.74, 0.5, red, 0, 0.1)
		rect(f, 0.5, 0.36, 0.88, 0.2, dark, 0, 0.2)
		rect(f, 0.5, 0.59, 0.16, 0.66, gold, 0, 0)
	end,
	ribbon = function(f)
		local pink, light = Color3.fromHex("F06BA8"), Color3.fromHex("FF9DC8")
		bar(f, 0.26, 0.55, 0.46, 0.2, pink, -45)
		bar(f, 0.74, 0.45, 0.46, 0.2, pink, -45)
		bar(f, 0.5, 0.5, 0.44, 0.2, light, 45)
	end,
	raindrops = function(f)
		local blue = Color3.fromHex("3C93DC")
		for _, p in { { 0.26, 0.42, 0.26 }, { 0.72, 0.32, 0.22 }, { 0.55, 0.76, 0.32 } } do
			rect(f, p[1], p[2] - p[3] * 0.38, p[3] * 0.66, p[3] * 0.66, blue, 45, 0.12)
			dot(f, p[1], p[2], p[3], blue)
		end
	end,
	bolt = function(f)
		local gold = Color3.fromHex("FFB51F")
		bar(f, 0.45, 0.29, 0.17, 0.56, gold, 28)
		bar(f, 0.5, 0.5, 0.5, 0.16, gold, -8)
		bar(f, 0.56, 0.7, 0.15, 0.54, gold, 28)
	end,
	spin = function(f, c)
		local r = ring(f, 0.48, 0.52, 0.64, c, 2.4)
		-- gap in the ring for the arrow head
		local gap = rect(r, 0.92, 0.12, 0.36, 0.36, Color3.new(1, 1, 1), 0, 0)
		gap.Name = "Gap"
		rect(f, 0.82, 0.22, 0.22, 0.22, c, 45, 0.1)
	end,
}

function UiIcons.make(name: string, color: Color3?, color2: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = "Icon_" .. name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	local draw = DRAW[name]
	if draw then
		draw(f, color or INK, color2 or Color3.new(1, 1, 1))
	end
	return f
end

-- The icon name for a family or mutation ("Cloud" -> "cloud"), or nil if there's none.
function UiIcons.forName(name: string?): string?
	local key = name and string.lower(name)
	return if key and DRAW[key] then key else nil
end

return UiIcons
