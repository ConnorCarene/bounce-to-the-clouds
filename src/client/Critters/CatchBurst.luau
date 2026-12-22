--[[
	CatchBurst: a hiding spot bursting open, drawn with particles on this player's device. Tuning is in
	Config.Burst; docs/catch-burst.md has the design.

	The critter's own spot (`caught`) gets every layer. The empty ones round it, and a poked decoy, get
	fewer puffs and bits and no light, so the eye goes to the right one:
	  puffs   cartoon cloud lumps that shoot out, stop short, and shrink away. They leave the middle
	          clear for the critter, which pops out Config.Reveal.Burst seconds later.
	  bits    petals, straw, drops... by what it was (HidingSpots `bits`)
	  ring    a flat shock wave                    (caught only)
	  glow    a flash in the middle                (caught only)
	  sparks  streaks of light                     (caught only)
	The light is always the same colour, so it never gives away a mutation.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local HidingSpots = require(ReplicatedStorage.Shared.HidingSpots)

local CatchBurst = {}

local B = Config.Burst
local CLOUD_COLOR = Color3.fromHex("F4F7FC")
local ALL_WAYS = Vector2.new(180, 180)

local function texture(name: string): string
	local id = B.Textures[name]
	return if id and id ~= "" then id else B.Fallback[name] or B.FallbackOther
end

-- A NumberSequence from { time, value } pairs, every value times `scale`.
local function curve(points: { { number } }, scale: number?): NumberSequence
	local keys = {}
	for i, p in points do
		keys[i] = NumberSequenceKeypoint.new(p[1], p[2] * (scale or 1))
	end
	return NumberSequence.new(keys)
end

-- Bursts a hiding spot of size `scale` centred on `position`. `kind` is "Cloud" or a name in
-- HidingSpots; `speed` under 1 slows it down (Studio previews).
function CatchBurst.play(
	position: Vector3,
	scale: number,
	kind: string?,
	color: Color3?,
	caught: boolean?,
	speed: number?
)
	local camera = workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - position).Magnitude else 0
	if distance > B.Range then
		return
	end
	local timeScale = speed or 1
	local puffColor = color or CLOUD_COLOR
	local share = if caught then "Caught" else "Empty"

	local at = Instance.new("Attachment")
	at.Name = "CatchBurst"
	at.WorldPosition = position
	at.Parent = workspace.Terrain
	local longest = 0

	local function emit(name: string, count: number, life: NumberRange, props: { [string]: any })
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = name
		emitter.Rate = 0
		emitter.Lifetime = life
		emitter.TimeScale = timeScale
		emitter.SpreadAngle = ALL_WAYS
		for key, value in props do
			(emitter :: any)[key] = value
		end
		emitter.Parent = at
		emitter:Emit(count)
		longest = math.max(longest, life.Max)
	end

	emit("Puffs", B.Puffs[share], NumberRange.new(0.4, 0.65), {
		Texture = texture("Puff"),
		Color = ColorSequence.new(puffColor:Lerp(Color3.new(1, 1, 1), 0.35), puffColor),
		Size = curve({ { 0, 0.7 }, { 0.18, 1.7 }, { 0.5, 1.45 }, { 1, 0 } }, scale),
		Speed = NumberRange.new(7 * scale, 13 * scale),
		Drag = 6,
		Acceleration = Vector3.new(0, 3 * scale, 0),
		Rotation = NumberRange.new(-25, 25),
		RotSpeed = NumberRange.new(-40, 40),
		LightInfluence = 0.6,
	})

	if distance < B.Near then
		local spot = kind and HidingSpots.KINDS[kind]
		local bits = B.Bits[if spot then spot.bits else "Wisps"]
		local each = math.max(1, math.round(bits.count * B.BitsShare[share] / #bits.colors))
		-- a big spot throws bigger bits further, but not in proportion: they're still petals
		local grow = math.sqrt(scale)
		for _, hex in bits.colors do
			emit("Bits", each, NumberRange.new(bits.life * 0.65, bits.life), {
				Texture = texture(bits.texture),
				Color = ColorSequence.new(if hex == "puff" then puffColor else Color3.fromHex(hex)),
				Size = curve({ { 0, 1 }, { 0.7, 0.9 }, { 1, 0 } }, bits.size * grow),
				Speed = NumberRange.new(bits.speed * 0.5 * grow, bits.speed * grow),
				Drag = 2,
				Acceleration = Vector3.new(0, -bits.fall, 0),
				Orientation = if bits.along
					then Enum.ParticleOrientation.VelocityParallel
					else Enum.ParticleOrientation.FacingCamera,
				Rotation = if bits.along then NumberRange.new(0) else NumberRange.new(0, 360),
				RotSpeed = if bits.along then NumberRange.new(0) else NumberRange.new(-260, 260),
				LightInfluence = 0.6,
				ZOffset = 0.5,
			})
		end
	end

	if caught then
		emit("Ring", 1, NumberRange.new(0.38), {
			Texture = texture("Ring"),
			Size = curve({ { 0, 1 }, { 0.35, 5.2 }, { 1, 7.5 } }, scale),
			Transparency = curve({ { 0, 0.15 }, { 0.4, 0.45 }, { 1, 1 } }),
			-- just enough speed, straight up, for VelocityPerpendicular to lay it flat
			Speed = NumberRange.new(0.05),
			SpreadAngle = Vector2.zero,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			LightEmission = 0.6,
			LightInfluence = 0,
			-- draws over the meadow grass, which would bury it
			ZOffset = 1.5,
		})
		emit("Glow", 1, NumberRange.new(0.22), {
			Texture = texture("Glow"),
			Color = ColorSequence.new(B.SparkColor),
			Size = curve({ { 0, 2 }, { 0.3, 6 }, { 1, 4 } }, scale),
			Transparency = curve({ { 0, 0.1 }, { 0.3, 0.2 }, { 1, 1 } }),
			Speed = NumberRange.new(0),
			LightEmission = 1,
			LightInfluence = 0,
			ZOffset = 1,
		})
		emit("Sparks", B.Sparks, NumberRange.new(0.25, 0.45), {
			Texture = texture("Streak"),
			Color = ColorSequence.new(Color3.new(1, 1, 1), B.SparkColor),
			Size = curve({ { 0, 0.9 }, { 0.6, 0.7 }, { 1, 0 } }, math.sqrt(scale)),
			Speed = NumberRange.new(22 * scale, 34 * scale),
			Drag = 5,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			LightEmission = 1,
			LightInfluence = 0,
			ZOffset = 0.8,
		})
	end

	task.delay(longest / timeScale + 0.2, function()
		at:Destroy()
	end)
end

-- Loads the textures ahead, so the first burst isn't blank.
function CatchBurst.start()
	task.spawn(function()
		local ids = {}
		for name in B.Textures do
			table.insert(ids, texture(name))
		end
		ContentProvider:PreloadAsync(ids)
	end)
end

return CatchBurst
