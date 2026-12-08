--[[
	SkyThemes: each floor's sky and lighting (Config.SkyThemes), blended by height on this player's
	own device. Lighting set by a client only changes that player's view, so everyone sees the sky
	for where they are.

	Every frame it works out a "floor position" from the camera's height: 1.0 on floor 1, 2.0 on
	floor 2, and in between while climbing or flying up with the Sky Spring (smoothstepped, so it
	eases in and out). Then it sets the Atmosphere, Lighting, a ColorCorrection tint and the skybox
	from the two floors' themes.

	Skyboxes are six fixed images, so they can't blend: a floor's skybox swaps in at SkyboxSwapAt
	of the blend, where MidHaze has made the sky thick enough to hide it.

	Studio: SkyThemes.setOverride(position) shows the sky at a floor position (nil goes back to
	live), and SkyThemes.setFrozen(true) stops writing Lighting so it can be tuned by hand in the
	Properties panel. See Dev/SkyPreview.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local SkyThemes = {}

local Themes = Config.SkyThemes
local Layers = Config.World.Layers

local override: number? = nil
local frozen = false
local current = 1

local atmosphere: Atmosphere
local tint: ColorCorrectionEffect
local sky: Sky?
local skyFloor: number? = nil
-- The place's own skybox, for floors that don't give one.
local placeSkybox: { [string]: string } = {}
local SKY_FACES = { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" }

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The floor position at height y: whole numbers while a floor's theme holds, fractions between.
function SkyThemes.floorPosition(y: number): number
	local count = math.min(#Layers, #Themes.Floors)
	for index = 1, count - 1 do
		local top = Layers[index].baseY + Themes.HoldAbove
		local nextBottom = Layers[index + 1].baseY - Themes.HoldBelow
		if y <= top then
			return index
		elseif y < nextBottom then
			return index + smoothstep((y - top) / (nextBottom - top))
		end
	end
	return count
end

local function lerp(a: any, b: any, t: number): any
	if a == nil then
		return b
	elseif b == nil then
		return a
	elseif typeof(a) == "Color3" then
		return (a :: Color3):Lerp(b, t)
	elseif typeof(a) == "number" then
		return a + (b - a) * t
	end
	return if t < 0.5 then a else b
end

local function apply(target: Instance, group: string, low, high, t: number)
	local a = low[group] or {}
	local b = high[group] or {}
	local keys = {}
	for key in a do
		keys[key] = true
	end
	for key in b do
		keys[key] = true
	end
	for key in keys do
		local value = lerp(a[key], b[key], t)
		if value ~= nil and (target :: any)[key] ~= value then
			(target :: any)[key] = value
		end
	end
end

local function setSkybox(floor: number)
	if skyFloor == floor or not sky then
		return
	end
	skyFloor = floor
	local textures = Themes.Floors[floor].skybox
	for _, face in SKY_FACES do
		local id = textures and textures[face] or placeSkybox[face]
		if id then
			(sky :: any)["Skybox" .. face] = id
		end
	end
end

function SkyThemes.apply(position: number)
	local floors = Themes.Floors
	local low = math.clamp(math.floor(position), 1, #floors)
	local high = math.min(low + 1, #floors)
	local t = math.clamp(position - low, 0, 1)
	local lowTheme, highTheme = floors[low], floors[high]

	apply(atmosphere, "atmosphere", lowTheme, highTheme, t)
	atmosphere.Haze = lerp(
		lowTheme.atmosphere and lowTheme.atmosphere.Haze or 0,
		highTheme.atmosphere and highTheme.atmosphere.Haze or 0,
		t
	) + Themes.MidHaze * math.sin(math.pi * t)
	apply(Lighting, "lighting", lowTheme, highTheme, t)
	apply(tint, "tint", lowTheme, highTheme, t)
	setSkybox(if t >= Themes.SkyboxSwapAt then high else low)
	current = position
end

function SkyThemes.current(): number
	return current
end

function SkyThemes.setOverride(position: number?)
	override = position
end

function SkyThemes.setFrozen(value: boolean)
	frozen = value
end

function SkyThemes.isFrozen(): boolean
	return frozen
end

-- The live Lighting values, written as a Config.SkyThemes floor (for the Sky preview's Print).
function SkyThemes.describeLive(): string
	local function color(c: Color3)
		return string.format("Color3.fromRGB(%d, %d, %d)", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
	end
	local function num(n: number)
		return string.format("%.2f", n)
	end
	return table.concat({
		"{",
		"\tatmosphere = {",
		"\t\tColor = " .. color(atmosphere.Color) .. ",",
		"\t\tDecay = " .. color(atmosphere.Decay) .. ",",
		"\t\tDensity = " .. num(atmosphere.Density) .. ",",
		"\t\tOffset = " .. num(atmosphere.Offset) .. ",",
		"\t\tGlare = " .. num(atmosphere.Glare) .. ",",
		"\t\tHaze = " .. num(atmosphere.Haze) .. ",",
		"\t},",
		"\tlighting = {",
		"\t\tAmbient = " .. color(Lighting.Ambient) .. ",",
		"\t\tOutdoorAmbient = " .. color(Lighting.OutdoorAmbient) .. ",",
		"\t\tBrightness = " .. num(Lighting.Brightness) .. ",",
		"\t\tClockTime = " .. num(Lighting.ClockTime) .. ",",
		"\t},",
		"\ttint = { TintColor = "
			.. color(tint.TintColor)
			.. ", Saturation = "
			.. num(tint.Saturation)
			.. ", Contrast = "
			.. num(tint.Contrast)
			.. ", Brightness = "
			.. num(tint.Brightness)
			.. " },",
		"},",
	}, "\n")
end

local function cameraHeight(): number?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	-- The focus follows the character, so zooming the camera out doesn't change the sky.
	return camera.Focus.Position.Y
end

function SkyThemes.start()
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	tint = Lighting:FindFirstChild("SkyTint") :: ColorCorrectionEffect?
		or (function()
			local effect = Instance.new("ColorCorrectionEffect")
			effect.Name = "SkyTint"
			effect.Parent = Lighting
			return effect
		end)()
	sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		for _, face in SKY_FACES do
			placeSkybox[face] = (sky :: any)["Skybox" .. face]
		end
	end

	RunService.RenderStepped:Connect(function()
		if frozen then
			return
		end
		local position = override
		if position == nil then
			local y = cameraHeight()
			if not y then
				return
			end
			position = SkyThemes.floorPosition(y)
		end
		if math.abs(position - current) > 1e-4 or skyFloor == nil then
			SkyThemes.apply(position)
		end
	end)
end

return SkyThemes
