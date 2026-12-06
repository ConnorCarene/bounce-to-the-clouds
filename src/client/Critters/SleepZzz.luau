--[[
	SleepZzz: little "z" letters that float up and fade above a sleeping critter.

	local zzz = SleepZzz.new(bodyPart, scale)
	zzz.active = true      -- start puffing out z's (false stops new ones; the rest drift away)
	zzz:update(dt)         -- call every frame
	zzz:destroy()
]]

local SleepZzz = {}
SleepZzz.__index = SleepZzz

local SPAWN_EVERY = 0.8 -- seconds between z's
local LIFETIME = 2.4 -- seconds each z floats for
local COLOR = Color3.fromHex("7E9DDA") -- Puff's foot blue
local GUI_SIZE = Vector2.new(2.2, 2.6) -- studs at scale 1
local OFFSET = Vector3.new(0.9, 1.9, 0) -- studs at scale 1, from the body part's centre

function SleepZzz.new(adornee: BasePart, scale: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SleepZzz"
	gui.Size = UDim2.fromScale(GUI_SIZE.X * scale, GUI_SIZE.Y * scale)
	gui.StudsOffset = OFFSET * scale
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Adornee = adornee
	gui.Parent = adornee

	return setmetatable({
		gui = gui,
		active = false,
		spawnTimer = 0,
		letters = {},
		count = 0,
	}, SleepZzz)
end

function SleepZzz:spawnLetter()
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = COLOR
	label.TextStrokeColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	-- every third one is a capital, so it reads "z z Z"
	self.count += 1
	label.Text = if self.count % 3 == 0 then "Z" else "z"
	label.Parent = self.gui
	table.insert(self.letters, { label = label, age = 0, wobble = math.random() * math.pi * 2 })
end

function SleepZzz:update(dt: number)
	if self.active then
		self.spawnTimer -= dt
		if self.spawnTimer <= 0 then
			self.spawnTimer = SPAWN_EVERY
			self:spawnLetter()
		end
	else
		self.spawnTimer = 0 -- the first z appears as soon as it falls asleep again
	end

	for i = #self.letters, 1, -1 do
		local z = self.letters[i]
		z.age += dt
		local t = z.age / LIFETIME
		if t >= 1 then
			z.label:Destroy()
			table.remove(self.letters, i)
		else
			-- drift up and to the right, swaying, growing, then fading out
			local sway = math.sin(z.age * 3 + z.wobble) * 0.08
			local size = 0.22 + 0.2 * t
			z.label.Position = UDim2.fromScale(0.2 + 0.55 * t + sway, 0.9 - 0.8 * t)
			z.label.Size = UDim2.fromScale(size, size * GUI_SIZE.X / GUI_SIZE.Y)
			z.label.Rotation = -12 + math.sin(z.age * 2 + z.wobble) * 12
			local fade = math.clamp((t - 0.6) / 0.4, 0, 1)
			local fadeIn = math.clamp(1 - t / 0.1, 0, 1)
			z.label.TextTransparency = math.max(fade, fadeIn)
			z.label.TextStrokeTransparency = 0.2 + 0.8 * math.max(fade, fadeIn)
		end
	end

	self.gui.Enabled = #self.letters > 0
end

function SleepZzz:destroy()
	self.gui:Destroy()
end

return SleepZzz
