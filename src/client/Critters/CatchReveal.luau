--[[
	CatchReveal: the cloud bursts and the critter inside is revealed (visual and sound only).
	The beat sheet is docs/catch-reveal.md; all timings are in Config.Reveal.

	Remotes.CloudPoof (position, scale, kind, color, caught): any hiding spot bursting, seen by
	everyone. CatchBurst draws it.
	Remotes.CatchReveal (info): someone caught a critter (see HuntService.catch). The server has
	already rolled it; this only performs the result.
	  - The catcher gets the full reveal (RevealPlan works out the beats). Their controls pause.
	    1. The cloud bursts and the critter pops out Tiny.
	    2. Charges: it shakes harder and harder (rattle rising in pitch, a white glow building),
	       then either POPS into the next size (squash, overshoot, a note one step up the scale)
	       or FIZZLES (a sigh of smoke). Fake-outs fizzle too, so a fizzle is only the end once the
	       name comes up. Pops into Huge and Giant push the camera in and cut the sound just
	       before. Going past what the cloud hinted at calls out "Bigger than it looked!".
	    3. It lands on its real size with its name.
	    4. A mutation gets its own finale: Sunny flares, Stormy is struck by lightning, Rainbow
	       rings sweep up it, Galaxy dims the world and pulls in a swirl of stars.
	    5. It hops onto the player's head, where the server's carried copy takes over.
	    After Config.Reveal.SkipAfter reveals in a session, a tap jumps to the result.
	  - Everyone else sees a rare catch named above the catcher's head.

	Studio: set the player attribute DevRevealPreview (e.g. "Huge Stormy", "Giant Galaxy Flitwing",
	"Big surprise") on your own player in the client view to play a reveal in front of you, or
	DevBurstPreview ("Bloom", "Cloud large", "Barrel empty slow") for just the burst.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local HidingSpots = require(ReplicatedStorage.Shared.HidingSpots)
local RevealPlan = require(ReplicatedStorage.Shared.RevealPlan)
local CatchBurst = require(script.Parent.CatchBurst)
local CritterVisibility = require(script.Parent.CritterVisibility)
local FeatherCutscene = require(script.Parent.Parent.Visuals.FeatherCutscene)
local Music = require(script.Parent.Parent.Visuals.Music)
local Income = require(ReplicatedStorage.Shared.Income)
local Species = require(ReplicatedStorage.Shared.Species)

local CatchReveal = {}

local player = Players.LocalPlayer
local R = Config.Reveal

local RAINBOW_COLORS = {
	Color3.fromHex("FF6B6B"),
	Color3.fromHex("FFD93D"),
	Color3.fromHex("6BCB77"),
	Color3.fromHex("4D96FF"),
	Color3.fromHex("C77DFF"),
}
local SUN_GOLD = Color3.fromHex("FFD23F")
local STORM_BOLT = Color3.fromHex("DDF3FF")
local GALAXY_VIOLET = Color3.fromHex("B98CFF")
local GALAXY_STAR = Color3.fromHex("E8DEFF")

local gui: ScreenGui
local sizeLabel: TextLabel
local calloutLabel: TextLabel
local skipLabel: TextLabel
-- The mutation showcase: an invisible full-screen button (any click or tap carries on), with dark
-- shades top and bottom so the critter stays bright in the middle, and a "Tap to continue".
local backdrop: TextButton
local shades: { Frame } = {}
local continueLabel: TextLabel
-- "Earns 1.2K Coins/sec": what the critter makes in the pen (Income.perSecond).
local earnLabel: TextLabel
local shownEarn = 0
local revealing = false
local revealsSeen = 0
-- The camera's field of view when the reveal started; drama beats push away from it and back.
local baseFov = 70

-- Set by a tap during a skippable reveal: every wait below returns early, and the reveal jumps
-- to the result.
local skipped = false
local skippable = false

---------------------------------------------------------------------------------------------------
-- Small helpers

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function ease(t: number, style: Enum.EasingStyle, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(math.clamp(t, 0, 1), style, direction or Enum.EasingDirection.Out)
end

-- Waits `seconds`, or less if the reveal is skipped. Returns true if it was skipped.
local function hold(seconds: number): boolean
	local start = os.clock()
	while os.clock() - start < seconds do
		if skipped then
			return true
		end
		task.wait()
	end
	return skipped
end

-- Runs `step(t)` every frame for `seconds` with t going 0 -> 1. Stops early on a skip (t never
-- reaches 1 then). Returns true if it was skipped.
local function animate(seconds: number, step: (number) -> (), unskippable: boolean?): boolean
	local start = os.clock()
	while true do
		if skipped and not unskippable then
			return true
		end
		local t = math.min(1, (os.clock() - start) / math.max(seconds, 1e-3))
		step(t)
		if t >= 1 then
			return false
		end
		task.wait()
	end
end

local function semitones(n: number): number
	return 2 ^ (n / 12)
end

local function playSound(name: string, pitch: number?, at: Vector3?): Sound?
	local spec = R.Sounds[name] or Config.Hunt.Sounds[name]
	if not spec or spec.id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.PlaybackSpeed = spec.pitch * (pitch or 1)
	sound.Looped = spec.loop == true
	local holder: Instance = SoundService
	if at then
		local attachment = Instance.new("Attachment")
		attachment.WorldPosition = at
		attachment.Parent = workspace.Terrain
		holder = attachment
		sound.RollOffMaxDistance = 120
	end
	sound.Parent = holder
	sound:Play()
	if not sound.Looped then
		task.delay(6, function()
			(if holder == SoundService then sound else holder):Destroy()
		end)
	end
	return sound
end

-- True if the sound slot has a file (an empty id means "not uploaded yet").
local function hasSound(name: string): boolean
	local spec = R.Sounds[name]
	return spec ~= nil and spec.id ~= ""
end

local function fadeOut(sound: Sound?, seconds: number)
	if not sound then
		return
	end
	local tween = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 })
	tween.Completed:Connect(function()
		sound:Destroy()
	end)
	tween:Play()
end

local function effectPart(shape: Enum.PartType, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = material or Enum.Material.Neon
	part.Color = color
	part.Parent = workspace.Terrain
	return part
end

local function tweenAndDestroy(instance: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		props
	)
	tween.Completed:Connect(function()
		instance:Destroy()
	end)
	tween:Play()
end

---------------------------------------------------------------------------------------------------
-- Effects

-- A ring of puffs that fly out, swell and fade (each pop, and a preview ending). A hiding spot
-- bursting is CatchBurst.
local function poof(position: Vector3, scale: number, color: Color3?)
	local count = 7
	for i = 1, count do
		local angle = (i / count) * 2 * math.pi + math.random() * 0.4
		local d = (1.1 + math.random() * 0.5) * scale
		local ball = effectPart(Enum.PartType.Ball, color or Color3.fromHex("F4F7FC"), Enum.Material.SmoothPlastic)
		ball.Size = Vector3.new(d, d, d)
		ball.Position = position
		local out = Vector3.new(math.cos(angle), 0.35 + math.random() * 0.5, math.sin(angle)) * 2.4 * scale
		tweenAndDestroy(ball, 0.55, { Position = position + out, Size = ball.Size * 1.6, Transparency = 1 })
	end
end

local function flash(position: Vector3, color: Color3, size: number, seconds: number?)
	local ball = effectPart(Enum.PartType.Ball, color)
	ball.Transparency = 0.2
	ball.Size = Vector3.one * size * 0.5
	ball.Position = position
	tweenAndDestroy(ball, seconds or 0.45, { Size = Vector3.one * size * 2.2, Transparency = 1 })
end

-- A flat ring on the ground that spreads out and fades (each pop, bigger for bigger sizes).
local function groundRing(position: Vector3, color: Color3, diameter: number)
	local ring = effectPart(Enum.PartType.Cylinder, color)
	ring.Transparency = 0.35
	ring.Size = Vector3.new(0.12, diameter * 0.4, diameter * 0.4)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	tweenAndDestroy(ring, 0.5, { Size = Vector3.new(0.12, diameter * 1.6, diameter * 1.6), Transparency = 1 })
end

-- A burst of sparkle particles (one-off).
local function sparkleBurst(position: Vector3, color: Color3, count: number, speed: number)
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new(0)
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3
	emitter.Enabled = false
	emitter.Parent = attachment
	emitter:Emit(count)
	task.delay(1.5, function()
		attachment:Destroy()
	end)
end

-- A world colour grade on this screen only, tweened in, held by the caller, and faded by the
-- returned function.
local function colorGrade(props: { [string]: any }, seconds: number): (number) -> ()
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "RevealGrade"
	grade.Parent = Lighting
	TweenService:Create(grade, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
	return function(out: number)
		tweenAndDestroy(grade, out, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
	end
end

-- Screen shake, added by the reveal camera on top of its framing.
local shakeOffset = Vector3.zero
local function screenShake(strength: number, seconds: number)
	task.spawn(function()
		animate(seconds, function(t)
			local a = strength * (1 - t) ^ 2
			shakeOffset = Vector3.new((math.random() * 2 - 1) * a, (math.random() * 2 - 1) * a, 0)
		end, true)
		shakeOffset = Vector3.zero
	end)
end

local function tweenFov(fov: number, seconds: number)
	local camera = workspace.CurrentCamera
	if camera then
		TweenService:Create(
			camera,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
			{ FieldOfView = fov }
		):Play()
	end
end

-- A jagged lightning bolt from `from` to `to`, gone in a moment.
local function bolt(from: Vector3, to: Vector3, width: number)
	local segments = 7
	local points = { from }
	local side = (to - from).Unit:Cross(Vector3.new(1, 0, 0))
	if side.Magnitude < 0.1 then
		side = Vector3.new(0, 0, 1)
	end
	side = side.Unit
	local side2 = (to - from).Unit:Cross(side).Unit
	local length = (to - from).Magnitude
	for i = 1, segments - 1 do
		local base = from:Lerp(to, i / segments)
		local wiggle = length * 0.07
		table.insert(points, base + side * (math.random() * 2 - 1) * wiggle + side2 * (math.random() * 2 - 1) * wiggle)
	end
	table.insert(points, to)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local piece = effectPart(Enum.PartType.Block, STORM_BOLT)
		piece.Size = Vector3.new(width, width, (b - a).Magnitude + width)
		piece.CFrame = CFrame.lookAt((a + b) / 2, b)
		task.delay(0.07, function()
			tweenAndDestroy(piece, 0.18, { Transparency = 1 })
		end)
	end
end

---------------------------------------------------------------------------------------------------
-- UI

local function popLabel(label: TextLabel, text: string, color: Color3, big: boolean)
	label.Text = text
	-- under a gradient the text is white, so the gradient shows its own colours
	label.TextColor3 = if label:FindFirstChildOfClass("UIGradient") then Color3.new(1, 1, 1) else color
	label.Visible = true
	local scale = label:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = if big then 1.6 else 1.25
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

-- Animated text gradients per mutation (Connor, 2026-12-18). Each frame `step(gradient, t)`
-- moves its gradient; the label's text is white so the gradient shows its true colours.
local function seq(colors: { Color3 }): ColorSequence
	local points = {}
	for i, c in colors do
		table.insert(points, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(points)
end

local SUN_BASE = Color3.fromHex("FFC83D")
local GRADIENTS = {
	-- a white shine sweeping across warm gold, every 1.4 s
	Sunny = function(g: UIGradient, t: number)
		if not g:GetAttribute("Ready") then
			g:SetAttribute("Ready", true)
			g.Color = seq({ SUN_BASE, SUN_BASE, Color3.fromHex("FFF7D6"), SUN_BASE, SUN_BASE })
		end
		local u = (t % 1.4) / 1.4
		g.Offset = Vector2.new(-1 + 2 * u, 0)
	end,
	-- steel blue drifting, with a white lightning flicker now and then
	Stormy = function(g: UIGradient, t: number)
		local flash = (t % 1.3) < 0.07 or ((t + 0.15) % 1.3) < 0.04
		if flash then
			g.Color = seq({ Color3.fromHex("FFFFFF"), Color3.fromHex("E6F4FF"), Color3.fromHex("FFFFFF") })
		else
			g.Color = seq({ Color3.fromHex("6F7C99"), Color3.fromHex("BFD3F2"), Color3.fromHex("8FA3C9") })
		end
		g.Offset = Vector2.new(math.sin(t * 1.5) * 0.25, 0)
	end,
	-- every hue scrolling across the text
	Rainbow = function(g: UIGradient, t: number)
		local colors = {}
		for i = 0, 6 do
			table.insert(colors, Color3.fromHSV((i / 6 * 0.85 - t * 0.35) % 1, 0.55, 1))
		end
		g.Color = seq(colors)
	end,
	-- violet, cyan and pink slowly turning, with a twinkle
	Galaxy = function(g: UIGradient, t: number)
		if not g:GetAttribute("Ready") then
			g:SetAttribute("Ready", true)
			g.Color = seq({
				Color3.fromHex("8A5CFF"),
				Color3.fromHex("5DD9FF"),
				Color3.fromHex("E3C8FF"),
				Color3.fromHex("FF8AD8"),
				Color3.fromHex("8A5CFF"),
			})
		end
		g.Rotation = (t * 45) % 360
		local twinkle = 0.5 + 0.5 * math.sin(t * 6)
		g.Offset = Vector2.new(math.sin(t * 0.8) * 0.2, 0)
		g.Transparency = NumberSequence.new(0.15 * twinkle)
	end,
}

local gradientRuns: { [TextLabel]: RBXScriptConnection } = {}

local function setGradient(label: TextLabel, mutation: string?)
	local run = gradientRuns[label]
	if run then
		run:Disconnect()
		gradientRuns[label] = nil
	end
	local gradient = label:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient:Destroy()
	end
	local step = mutation and GRADIENTS[mutation]
	if not step then
		return
	end
	local g = Instance.new("UIGradient")
	g.Parent = label
	local start = os.clock()
	step(g, 0)
	gradientRuns[label] = RunService.RenderStepped:Connect(function()
		step(g, os.clock() - start)
	end)
end

local function makeLabel(name: string, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.6, height)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromHex("2A2F45")
	label.Visible = false
	Instance.new("UIScale").Parent = label
	label.Parent = gui
	return label
end

---------------------------------------------------------------------------------------------------
-- The player and their carried critter

-- The ground below a point, and whether it's Terrain grass.
local function groundUnder(position: Vector3): (Vector3, boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position, Vector3.new(0, -10, 0), params)
	if not hit then
		return position - Vector3.new(0, 1, 0), false
	end
	return hit.Position, hit.Instance:IsA("Terrain") and hit.Material == Enum.Material.Grass
end

-- Pause the player's walking and jumping (the default controls are core scripts, so this goes
-- through the Humanoid). Returns a function that restores them.
local function freeze(): () -> ()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return function() end
	end
	local walk, jumpHeight, jumpPower = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	return function()
		if humanoid.Parent then
			humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = walk, jumpHeight, jumpPower
		end
	end
end

-- Hide (or show again) the server's carried critter on this screen while the reveal plays. Set on
-- this device only (it doesn't replicate). LocalTransparencyModifier can't be used: the camera
-- resets it on every part in the character.
local hiddenParts: { [BasePart]: number } = {}
local function setCarriedHidden(hidden: boolean)
	if not hidden then
		for part, transparency in hiddenParts do
			part.Transparency = transparency
		end
		table.clear(hiddenParts)
	end
	local character = player.Character
	local carried = character and character:FindFirstChild("CarriedCritter")
	if not carried then
		return
	end
	for _, d in carried:GetDescendants() do
		if d:IsA("BasePart") and hidden then
			hiddenParts[d] = d.Transparency
			d.Transparency = 1
		elseif d:IsA("BillboardGui") or d:IsA("Sparkles") then
			d.Enabled = not hidden
		end
	end
end

---------------------------------------------------------------------------------------------------
-- The critter on stage

-- Terrain grass stands about a stud tall: a Tiny critter would sink into it, studs.
local GRASS = 0.9

type Stage = {
	model: Model?,
	template: Model?,
	baseScale: number,
	place: CFrame, -- standing spot, facing the camera
	ground: Vector3,
	size: number, -- size index it's showing now
	glow: Highlight?,
	scale: number, -- the size scale it's posed at right now (swells and pops included)
	unitHeight: number, -- studs tall at scale 1
	unitCenter: Vector3, -- middle of its box at scale 1, in `place` space (floaters, odd pivots)
	yaw: number, -- turn about its own middle, radians (the Galaxy turn, the showcase spin)
	mutated: boolean, -- its mutation colours are on
}

local function sizeScale(size: number): number
	return CritterRoll.SIZES[size].scale
end

-- Studs tall at a size (Puff is ~3 studs at scale 1; other species are close enough for effects).
local function heightAt(stage: Stage, size: number): number
	return stage.unitHeight * sizeScale(size)
end

local function centerOf(stage: Stage): Vector3
	return stage.place:PointToWorldSpace(stage.unitCenter * sizeScale(stage.size))
end

local function pose(stage: Stage, scale: number, offset: CFrame?)
	local model = stage.model
	local template = stage.template
	if not model or not template then
		return
	end
	stage.scale = math.max(0.02, scale)
	model:ScaleTo(stage.baseScale * stage.scale)
	local spin = CFrame.identity
	if stage.yaw ~= 0 then
		-- turn about the middle of its box, not its pivot (Flitwing's is under its tail tip)
		local c = stage.unitCenter * stage.scale
		local axis = CFrame.new(c.X, 0, c.Z)
		spin = axis * CFrame.Angles(0, stage.yaw, 0) * axis:Inverse()
	end
	model:PivotTo(stage.place * spin * (offset or CFrame.identity) * template:GetPivot().Rotation)
end

local function setGlow(stage: Stage, transparency: number, color: Color3?)
	if stage.glow then
		stage.glow.FillTransparency = math.clamp(transparency, 0, 1)
		if color then
			stage.glow.FillColor = color
		end
	end
end

local function makeStage(info): Stage
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local models = ReplicatedStorage:FindFirstChild("CritterModels")
	local template = models and (models:FindFirstChild(info.species) or models:FindFirstChild("Puff"))
	local ground, grassy = groundUnder(info.position)
	if grassy then
		ground += Vector3.new(0, GRASS, 0)
	end
	local place = CFrame.new(ground)
	-- face the camera, so the face is seen whichever side of the cloud the player stands
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position elseif root then root.Position else nil
	if eye then
		local to = (eye - ground) * Vector3.new(1, 0, 1)
		if to.Magnitude > 0.1 then
			place = CFrame.lookAt(ground, ground + to)
		end
	end
	local stage: Stage = {
		model = nil,
		template = nil,
		baseScale = 1,
		place = place,
		ground = ground,
		size = 1,
		glow = nil,
		scale = 0.02,
		unitHeight = 3,
		unitCenter = Vector3.new(0, 1.5, 0),
		yaw = 0,
		mutated = false,
	}
	if template and template:IsA("Model") then
		local model = template:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("BillboardGui") then
				d:Destroy() -- the showcase's species label: the reveal has its own titles
			end
		end
		stage.model = model
		stage.template = template
		stage.baseScale = template:GetScale()
		-- measure its box at scale 1 where it will stand: some species float or pivot off-centre
		-- (Flitwing's origin is under its tail tip), and at Colossal that offset is huge
		pose(stage, 1)
		local box, boxSize = model:GetBoundingBox()
		stage.unitHeight = boxSize.Y
		stage.unitCenter = place:PointToObjectSpace(box.Position)
		pose(stage, 0.02)
		local glow = Instance.new("Highlight")
		glow.FillColor = Color3.new(1, 1, 1)
		glow.FillTransparency = 1
		glow.OutlineTransparency = 1
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Adornee = model
		glow.Parent = model
		stage.glow = glow
		model.Parent = workspace
	end
	return stage
end

---------------------------------------------------------------------------------------------------
-- The reveal camera: takes over from the player's camera and frames the critter from a bit to the
-- side (so the avatar isn't in the way), keeping it a set share of the screen height as it grows,
-- low enough that the labels at the top never cover it.

local revealCam = {
	active = false,
	stage = nil :: Stage?,
	cf = CFrame.identity,
	saved = CFrame.identity,
	savedType = Enum.CameraType.Custom,
	dir = Vector3.new(0, 0, 1),
	pitch = 12,
}

local function framing(stage: Stage): CFrame
	local c = R.Camera
	local h = stage.unitHeight * math.max(stage.scale, sizeScale(1))
	local dist = math.max(c.MinDistance, (h / c.Fill) / 2 / math.tan(math.rad(baseFov) / 2))
	local center = stage.place:PointToWorldSpace(stage.unitCenter * math.max(stage.scale, sizeScale(1)))
	local look = center + Vector3.new(0, h * c.LookAbove, 0)
	local pitch = math.rad(revealCam.pitch)
	local offset = revealCam.dir * math.cos(pitch) * dist + Vector3.new(0, math.sin(pitch) * dist, 0)
	return CFrame.lookAt(look + offset, look)
end

-- The other HUD (Plot/Spawn buttons, coins, menus) and the music step aside during the reveal.
local hiddenGuis: { ScreenGui } = {}
local function setHudHidden(hidden: boolean)
	Music.duck(hidden)
	if hidden then
		for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
				table.insert(hiddenGuis, g)
			end
		end
	else
		for _, g in hiddenGuis do
			if g.Parent then
				g.Enabled = true
			end
		end
		table.clear(hiddenGuis)
	end
end

-- True if the player's own body is between a point and the camera, seen from above.
local AVATAR_RADIUS = 2.5
local function avatarBetween(from: Vector3, eye: Vector3): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local flat = Vector3.new(1, 0, 1)
	local line = (eye - from) * flat
	local to = (root.Position - from) * flat
	-- to a little past the camera: someone right behind it fills no picture
	local t = math.clamp(to:Dot(line) / math.max(line:Dot(line), 0.01), 0, 1)
	return (to - line * t).Magnitude < AVATAR_RADIUS
end

local function cameraOn(stage: Stage, targetSize: number)
	local camera = workspace.CurrentCamera
	if not camera or not R.Camera.Enabled then
		return
	end
	revealCam.active = true
	revealCam.stage = stage
	revealCam.saved = camera.CFrame
	revealCam.savedType = camera.CameraType
	revealCam.cf = camera.CFrame
	-- from the critter toward where the player was looking from, swung round to one side; the
	-- first swing with nothing solid between the critter and the camera wins
	local toEye = (camera.CFrame.Position - stage.ground) * Vector3.new(1, 0, 1)
	local dir = if toEye.Magnitude > 0.1 then toEye.Unit else Vector3.new(0, 0, 1)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { workspace.Terrain }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	if stage.model then
		table.insert(ignore, stage.model)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	-- Try swings round and two heights, judged at the size it will END at (where clutter matters
	-- most): rays from its middle and its top to where the camera would be. The first shot with
	-- both clear and the player's own body out of the way wins, else the one with the most clear.
	local side = R.Camera.SideAngle
	local finalScale = sizeScale(targetSize)
	local keepScale = stage.scale
	stage.scale = finalScale
	local h = stage.unitHeight * finalScale
	local middle = stage.place:PointToWorldSpace(stage.unitCenter * finalScale)
	local top = middle + Vector3.new(0, h * 0.4, 0)
	local best, bestClear = nil, -math.huge
	for _, pitch in { R.Camera.Pitch, R.Camera.Pitch + 18 } do
		for _, angle in { side, -side, side * 1.8, -side * 1.8, 0, side * 2.8, -side * 2.8 } do
			revealCam.dir = (CFrame.Angles(0, math.rad(angle), 0) * dir).Unit
			revealCam.pitch = pitch
			local eye = framing(stage).Position
			local clear = 0
			for _, from in { middle, top } do
				-- stop short of the camera itself so its own near clip can't count
				local ray = (eye - from) * 0.97
				if not workspace:Raycast(from, ray, params) then
					clear += 1
				end
			end
			if avatarBetween(middle, eye) then
				clear -= 2
			end
			if clear > bestClear then
				best, bestClear = { revealCam.dir, pitch, angle }, clear
			end
			if clear == 2 then
				break
			end
		end
		if bestClear == 2 then
			break
		end
	end
	revealCam.dir, revealCam.pitch = best[1], best[2]
	-- swung further round than usual: the critter turns with it, so its face still shows
	if math.abs(best[3]) > side then
		local face = CFrame.Angles(0, math.rad(-side * math.sign(best[3])), 0) * revealCam.dir
		stage.place = CFrame.lookAt(stage.ground, stage.ground + face)
	end
	stage.scale = keepScale
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("RevealCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local cam = workspace.CurrentCamera
		if not cam or not revealCam.stage then
			return
		end
		revealCam.cf = revealCam.cf:Lerp(framing(revealCam.stage), 1 - math.exp(-R.Camera.Smooth * dt))
		cam.CFrame = revealCam.cf * CFrame.new(shakeOffset)
	end)
end

-- Glides back to the player's own view over `seconds`, then hands the camera back.
local function cameraOff(seconds: number)
	if not revealCam.active then
		return
	end
	revealCam.active = false
	RunService:UnbindFromRenderStep("RevealCamera")
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local from = camera.CFrame
	animate(seconds, function(t)
		camera.CFrame = from:Lerp(revealCam.saved, ease(t, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut))
	end, true)
	camera.CameraType = revealCam.savedType
	revealCam.stage = nil
end

---------------------------------------------------------------------------------------------------
-- Beats

-- 1. The critter pops out of the burst at Tiny.
local function appear(stage: Stage)
	local target = sizeScale(1)
	animate(R.Appear, function(t)
		local s = target * ease(t, Enum.EasingStyle.Back)
		pose(stage, s, CFrame.new(0, math.sin(t * math.pi) * 1.2, 0))
	end)
	pose(stage, target)
	playSound("Pop", semitones(R.Notes[1] - 5))
	popLabel(sizeLabel, string.upper(CritterRoll.SIZES[1].name) .. "...", Color3.new(1, 1, 1), false)
end

-- 2a. A charge: shake harder and harder for step.hold seconds. Returns the charge sound (still
-- playing) and whether the reveal was skipped.
local function shake(stage: Stage, step): (Sound?, boolean)
	local rattle = playSound("Charge", 0.85)
	local baseVolume = if rattle then rattle.Volume else 0
	local height = heightAt(stage, stage.size)
	local scale = sizeScale(stage.size)
	if step.drama then
		tweenFov(baseFov + R.DramaFovPush, step.hold)
	end
	-- Big charges (fake-outs too, so it gives nothing away) end in a held breath: R.Silence of
	-- stillness and quiet after the shaking, with the riser swelling into it and cutting dead
	-- right at the pop (or the fizzle).
	local silence = if step.drama then R.Silence else 0
	local total = step.hold + silence
	if step.drama and hasSound("Riser") then
		local lead = R.RiserPeak - total
		task.delay(math.max(0, -lead), function()
			if skipped then
				return
			end
			local riser = playSound("Riser", 1)
			if riser and lead > 0 then
				riser.TimePosition = lead
			end
		end)
	end
	local silenceAt = if step.drama then step.hold else math.huge
	local phase = 0
	local last = os.clock()
	local wasSkipped = animate(total, function(t)
		local now = os.clock()
		local elapsed = t * total
		local p = math.min(1, elapsed / step.hold)
		local amp = step.intensity * (0.2 + 0.8 * p * p)
		local freq = 7 + 15 * p -- rattles faster as it builds
		phase += (now - last) * freq * 2 * math.pi
		last = now
		if elapsed >= silenceAt then
			-- the held breath before a big pop: everything goes still and quiet
			if rattle and rattle.Volume > 0 then
				rattle.Volume = 0
			end
			pose(stage, scale * (1 + 0.1 * step.intensity))
			setGlow(stage, 0.25)
			return
		end
		local tilt = math.sin(phase) * amp * 0.2
		local nod = math.sin(phase * 1.7 + 1) * amp * 0.08
		local hop = math.abs(math.sin(phase * 0.5)) * amp * 0.08 * height
		local swell = 1 + 0.1 * p * p * step.intensity
		pose(stage, scale * swell, CFrame.new(0, hop, 0) * CFrame.Angles(nod, 0, tilt))
		setGlow(stage, 1 - 0.6 * p * p * step.intensity)
		if rattle then
			rattle.PlaybackSpeed = R.Sounds.Charge.pitch * (0.8 + 0.7 * p + 0.06 * stage.size)
			rattle.Volume = baseVolume * (0.5 + 0.5 * p)
		end
	end)
	return rattle, wasSkipped
end

-- 2b. A pop into the next size.
local function pop(stage: Stage, step, plan)
	local fromScale = sizeScale(stage.size)
	local to = stage.size + 1
	local toScale = sizeScale(to)
	local drama = step.drama

	playSound("Pop", semitones(R.Notes[to]))
	if drama then
		if to >= 6 and hasSound("BigBoom") then
			playSound("BigBoom", math.max(0.7, 1 - 0.1 * (to - 6)))
		else
			playSound("Boom", math.max(0.45, 1 - 0.12 * (to - 4)))
		end
	end
	stage.size = to
	local center = centerOf(stage)
	flash(center, Color3.new(1, 1, 1), heightAt(stage, to) * 0.9, 0.35)
	poof(stage.ground + Vector3.new(0, heightAt(stage, to) * 0.3, 0), 0.35 + 0.25 * toScale)
	groundRing(stage.ground, Color3.new(1, 1, 1), heightAt(stage, to) * 1.4)
	if drama then
		-- every size past Huge hits harder
		local weight = to - 3
		screenShake(math.min(3, 0.6 * 1.6 ^ (weight - 1)), 0.4 + 0.12 * weight)
		sparkleBurst(center, Color3.fromHex("FFF4C2"), math.min(150, 30 * weight), 10 + 4 * math.min(toScale, 16))
		tweenFov(baseFov, 0.35)
	end
	local surprise = plan.surpriseAt == to
	popLabel(sizeLabel, string.upper(CritterRoll.SIZES[to].name) .. "!", Color3.new(1, 1, 1), drama or surprise)
	if surprise then
		playSound("Surprise", 1)
		popLabel(calloutLabel, "Bigger than it looked!", SUN_GOLD, true)
	end

	-- squash down, spring up past the new size, settle
	local squash = 0.06
	animate(R.Pop, function(t)
		local s
		if t * R.Pop < squash then
			s = lerp(fromScale * 1.1, fromScale * 0.85, (t * R.Pop) / squash)
		else
			local u = (t * R.Pop - squash) / (R.Pop - squash)
			s = lerp(fromScale * 0.85, toScale, ease(u, Enum.EasingStyle.Back))
		end
		pose(stage, s)
		setGlow(stage, lerp(0.15, 1, t))
	end, true)
	pose(stage, toScale)
	setGlow(stage, 1)
end

-- 2c. A fizzle: the shaking stops with a little sigh of smoke.
local function fizzle(stage: Stage, step)
	local scale = sizeScale(stage.size)
	local top = stage.ground + Vector3.new(0, heightAt(stage, stage.size) * 1.05, 0)
	playSound("Fizzle", 0.9 + math.random() * 0.2)
	poof(top, 0.2 + 0.12 * scale, Color3.fromHex("DADFEA"))
	animate(R.Fizzle, function(t)
		-- deflate a touch, then puff back to normal
		local dip = math.sin(t * math.pi) * 0.07
		pose(stage, scale * (1 + 0.1 * step.intensity * (1 - t) - dip))
		setGlow(stage, lerp(0.5, 1, t))
	end, true)
	pose(stage, scale)
	setGlow(stage, 1)
end

-- 3. The real size, with its name.
-- Counts the earnings line up from what it shows now to what `critter` earns.
local function showEarnings(critter, seconds: number)
	local target = Income.perSecond(critter)
	local from = shownEarn
	earnLabel.Visible = true
	local scale = earnLabel:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 1.25
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.spawn(function()
		animate(seconds, function(t)
			shownEarn = from + (target - from) * ease(t, Enum.EasingStyle.Quad)
			earnLabel.Text = "Earns " .. Income.format(shownEarn) .. " Coins/sec"
		end, true)
		shownEarn = target
		earnLabel.Text = "Earns " .. Income.format(target) .. " Coins/sec"
	end)
end

local function land(stage: Stage, info)
	local big = info.size >= Config.Hunt.RareSizeFrom
	playSound("Land", 1)
	popLabel(
		sizeLabel,
		string.upper(CritterRoll.SIZES[info.size].name) .. " " .. info.species .. "!",
		Color3.new(1, 1, 1),
		big
	)
	local scale = sizeScale(stage.size)
	animate(0.28, function(t)
		local bounce = math.sin(t * math.pi * 2) * (1 - t) * 0.08
		pose(stage, scale * (1 + bounce))
	end, true)
	pose(stage, scale)
	if big then
		sparkleBurst(centerOf(stage), Color3.new(1, 1, 1), 20, 8)
	end
	-- before the mutation lands, what it earns plain; the mutation then counts it up
	showEarnings({ species = info.species, size = info.size, mutation = stage.mutated and info.mutation }, 0.5)
end

---------------------------------------------------------------------------------------------------
-- 4. Mutation finales. Each recolours the critter at its peak (CritterRoll.applyMutation).

local function recolor(stage: Stage, mutation: string)
	stage.mutated = true
	if stage.model then
		CritterRoll.applyMutation(stage.model, mutation)
	end
end

local Finales = {}

-- Sunny: a warm flare, rays fanning out and spinning, a bright chime.
function Finales.Sunny(stage: Stage)
	local center = centerOf(stage)
	local h = heightAt(stage, stage.size)
	local fade = colorGrade({ Brightness = 0.12, TintColor = Color3.fromHex("FFF1CF") }, 0.3)
	playSound("Sunny", 1)
	local rays = {}
	local count = 10
	for i = 1, count do
		local ray = effectPart(Enum.PartType.Block, SUN_GOLD)
		ray.Transparency = 0.25
		rays[i] = ray
	end
	local facing = stage.place.Rotation
	local recolored = false
	animate(R.MutationLength.Sunny, function(t)
		local length = h * (0.4 + 1.4 * ease(t, Enum.EasingStyle.Quad))
		for i, ray in rays do
			local angle = (i / count) * 2 * math.pi + t * 1.6
			ray.Size = Vector3.new(0.18 * math.max(1, h / 3), length, 0.05)
			ray.CFrame = CFrame.new(center)
				* facing
				* CFrame.Angles(0, 0, angle)
				* CFrame.new(0, h * 0.45 + length / 2, h * 0.2) -- behind it, as seen from the camera
			ray.Transparency = lerp(0.2, 1, t ^ 2)
		end
		setGlow(stage, lerp(0.3, 1, t), SUN_GOLD)
		if t > 0.25 and not recolored then
			recolored = true
			recolor(stage, "Sunny")
			flash(center, SUN_GOLD, h, 0.4)
		end
	end, true)
	for _, ray in rays do
		ray:Destroy()
	end
	fade(0.5)
end

-- Stormy: the sky darkens, two bolts strike it, thunder, sparks linger.
function Finales.Stormy(stage: Stage)
	local center = centerOf(stage)
	local h = heightAt(stage, stage.size)
	local fade = colorGrade({ Brightness = -0.22, Saturation = -0.45, TintColor = Color3.fromHex("C9D3EE") }, 0.25)
	hold(0.3)
	local function strike(final: boolean)
		local top = center + Vector3.new((math.random() * 2 - 1) * 4, 28 + h, (math.random() * 2 - 1) * 4)
		bolt(top, center, 0.35 * math.max(1, h / 3))
		flash(center, STORM_BOLT, h * (if final then 1.3 else 0.7), 0.25)
		local white = colorGrade({ Brightness = 0.5 }, 0.03)
		task.delay(0.06, function()
			white(0.15)
		end)
		if final then
			playSound("Stormy", 1)
			screenShake(0.5, 0.35)
			recolor(stage, "Stormy")
		end
	end
	strike(false)
	hold(0.22)
	strike(true)
	setGlow(stage, 0.4, STORM_BOLT)
	local scale = sizeScale(stage.size)
	animate(R.MutationLength.Stormy - 0.52, function(t)
		-- jolted: a fast buzz that dies away
		local a = (1 - t) ^ 2 * 0.06
		pose(stage, scale, CFrame.Angles(0, 0, math.sin(t * 90) * a))
		setGlow(stage, lerp(0.4, 1, t))
		if math.random() < 0.15 then
			local spark = center
				+ Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1) * h * 0.5
			bolt(
				spark,
				spark + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * h * 0.4,
				0.08
			)
		end
	end, true)
	pose(stage, scale)
	fade(0.6)
end

-- Rainbow: coloured rings sweep up it one after another, its glow cycles through them, then it
-- takes its new colours with a rising run of notes.
function Finales.Rainbow(stage: Stage)
	local h = heightAt(stage, stage.size)
	local width = h * 1.25
	local length = R.MutationLength.Rainbow
	local rings = {}
	for i, color in RAINBOW_COLORS do
		local ring = effectPart(Enum.PartType.Cylinder, color)
		ring.Size = Vector3.new(0.15 * math.max(1, h / 3), width, width)
		ring.Transparency = 1
		rings[i] = ring
	end
	local notesPlayed = 0
	local recolored = false
	animate(length, function(t)
		for i, ring in rings do
			local start = (i - 1) * 0.11
			local u = math.clamp((t - start) / 0.45, 0, 1)
			ring.CFrame = CFrame.new(stage.ground + Vector3.new(0, h * 1.1 * u, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			ring.Transparency = if u <= 0 or u >= 1 then 1 else lerp(0.1, 0.8, u)
			if u > 0 and notesPlayed < i then
				notesPlayed = i
				playSound("Pop", semitones(R.Notes[math.min(i, #R.Notes)] + 12))
			end
		end
		local hue = (t * 2) % 1
		setGlow(stage, lerp(0.35, 1, math.max(0, t - 0.6) / 0.4), Color3.fromHSV(hue, 0.6, 1))
		if t > 0.65 and not recolored then
			recolored = true
			recolor(stage, "Rainbow")
			playSound("Rainbow", 1)
			sparkleBurst(centerOf(stage), Color3.new(1, 1, 1), 40, 10)
		end
	end, true)
	for _, ring in rings do
		ring:Destroy()
	end
end

-- Galaxy: the world dims, the critter lifts, a swirl of stars spirals into it, it implodes and
-- bursts in violet.
function Finales.Galaxy(stage: Stage)
	local h = heightAt(stage, stage.size)
	local length = R.MutationLength.Galaxy
	local fade =
		colorGrade({ Brightness = -0.4, Contrast = 0.15, Saturation = -0.5, TintColor = Color3.fromHex("C9B8FF") }, 0.4)
	playSound("Galaxy", 1)
	local count = 28
	local stars = {}
	for i = 1, count do
		local star = effectPart(Enum.PartType.Ball, if i % 3 == 0 then GALAXY_VIOLET else GALAXY_STAR)
		local d = (0.15 + math.random() * 0.2) * math.max(1, h / 3)
		star.Size = Vector3.new(d, d, d)
		star.Transparency = 1
		stars[i] = { part = star, angle = (i / count) * 2 * math.pi, tilt = (math.random() * 2 - 1) * 0.5 }
	end
	local scale = sizeScale(stage.size)
	local swirlEnd = 0.62
	local burstDone = false
	animate(length, function(t)
		local lift = h * 0.15 * math.sin(math.min(1, t / 0.9) * math.pi)
		local center = stage.ground + Vector3.new(0, h / 2 + lift, 0)
		-- stars spiral in, faster as they close
		local u = math.clamp(t / swirlEnd, 0, 1)
		local radius = h * 1.6 * (1 - ease(u, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
		for _, s in stars do
			local a = s.angle + u * u * 9
			local offset = Vector3.new(math.cos(a) * radius, math.sin(a * 0.5) * radius * s.tilt, math.sin(a) * radius)
			s.part.Position = center + offset
			s.part.Transparency = if u >= 1 then 1 else lerp(0.6, 0, math.min(1, u * 3))
		end
		-- implode as they arrive, then burst
		local s = scale
		if t > swirlEnd - 0.12 and t < swirlEnd then
			s = scale * lerp(1, 0.82, (t - (swirlEnd - 0.12)) / 0.12)
		elseif t >= swirlEnd then
			if not burstDone then
				burstDone = true
				recolor(stage, "Galaxy")
				flash(center, GALAXY_VIOLET, h * 1.6, 0.6)
				sparkleBurst(center, GALAXY_STAR, 70, 14)
				screenShake(0.4, 0.3)
			end
			local v = (t - swirlEnd) / (1 - swirlEnd)
			s = lerp(scale * 0.82, scale, ease(v * 2.5, Enum.EasingStyle.Back))
		end
		stage.yaw = t * 0.9
		pose(stage, s, CFrame.new(0, lift, 0))
		setGlow(
			stage,
			if t < swirlEnd then lerp(1, 0.3, u) else lerp(0.3, 1, (t - swirlEnd) / (1 - swirlEnd)),
			GALAXY_VIOLET
		)
	end, true)
	for _, s in stars do
		s.part:Destroy()
	end
	pose(stage, scale)
	fade(0.8)
end

local function mutationFinale(stage: Stage, info)
	local mutation = info.mutation
	local look = CritterRoll.MUTATIONS[mutation]
	hold(R.MutationPause)
	sizeLabel.Visible = false
	earnLabel.Visible = false
	calloutLabel.Visible = false
	setGradient(calloutLabel, nil)
	local finale = Finales[mutation]
	if finale and stage.model then
		finale(stage)
	else
		recolor(stage, mutation)
		flash(centerOf(stage), Color3.fromHex(look.callout), heightAt(stage, stage.size))
	end
	setGlow(stage, 1, Color3.new(1, 1, 1))
	setGradient(calloutLabel, mutation)
	popLabel(calloutLabel, "✨ " .. string.upper(mutation) .. " ✨", Color3.fromHex(look.callout), true)
	showEarnings(info, 0.8)
	popLabel(
		sizeLabel,
		string.upper(CritterRoll.SIZES[info.size].name) .. " " .. info.species .. "!",
		Color3.new(1, 1, 1),
		false
	)
end

---------------------------------------------------------------------------------------------------
-- 5. Hop up onto the player's head, shrinking to the carried size.

local function flyToHead(stage: Stage, info)
	local model, template = stage.model, stage.template
	if not model or not template then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = model:GetPivot()
	local fromScale = model:GetScale()
	local toScale = stage.baseScale
		* math.min(sizeScale(info.size), Config.Hunt.CarryMaxScale or math.huge)
		* Config.Hunt.CarryScale
	animate(R.Fly, function(t)
		local head = if root then root.CFrame * CFrame.new(0, root.Size.Y / 2 + 2.4, 0) else from
		local target = head * CFrame.Angles(0, math.pi, 0) * template:GetPivot().Rotation
		local arc = CFrame.new(0, math.sin(t * math.pi) * 3, 0)
		model:PivotTo(arc * from:Lerp(target, t))
		model:ScaleTo(fromScale + (toScale - fromScale) * t)
	end, true)
end

---------------------------------------------------------------------------------------------------
-- The whole reveal

-- A mutated catch stays on show: it keeps turning slowly, the world behind dims, and it waits
-- for a click or tap (or Space, Enter, gamepad A) before hopping onto the head.
local function showcase(stage: Stage, info)
	local look = CritterRoll.MUTATIONS[info.mutation]
	local color = Color3.fromHex(look.callout)
	backdrop.Visible = true
	for _, shade in shades do
		shade.BackgroundTransparency = 1
		TweenService:Create(shade, TweenInfo.new(0.4), { BackgroundTransparency = 0.15 }):Play()
	end
	continueLabel.Visible = false
	task.delay(R.ShowcaseMinSeconds, function()
		if continueLabel.Parent then
			continueLabel.Visible = true
		end
	end)
	local scale = sizeScale(stage.size)
	local shownAt = os.clock()
	local speed = 0
	local dismissed = false
	local function dismiss()
		if os.clock() - shownAt >= R.ShowcaseMinSeconds then
			dismissed = true
		end
	end
	local clicks = backdrop.Activated:Connect(dismiss)
	-- Keys and the gamepad only count when the game has them (not typing in chat or a text box);
	-- clicks and taps come through the backdrop button.
	local keys = UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.Space or k == Enum.KeyCode.Return or k == Enum.KeyCode.ButtonA then
			dismiss()
		end
	end)
	local last = os.clock()
	while not dismissed and stage.model and stage.model.Parent do
		local now = os.clock()
		local dt = now - last
		last = now
		-- ease up to full turning speed, so it carries on from the finale without a jolt
		speed = math.min(R.ShowcaseSpin, speed + R.ShowcaseSpin * dt * 2)
		-- linger on the face: slowest facing the camera (yaw 0), quickest showing its back
		local facing = (1 - math.cos(stage.yaw)) / 2
		stage.yaw += speed * (0.3 + 1.4 * facing) * dt
		local bob = math.sin((now - shownAt) * 2) * 0.03 * heightAt(stage, stage.size)
		pose(stage, scale, CFrame.new(0, bob, 0))
		setGlow(stage, 0.75 + 0.15 * math.sin((now - shownAt) * 3), color)
		task.wait()
	end
	clicks:Disconnect()
	keys:Disconnect()
	continueLabel.Visible = false
	for _, shade in shades do
		TweenService:Create(shade, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	end
	task.delay(0.25, function()
		backdrop.Visible = false
	end)
	setGlow(stage, 1, Color3.new(1, 1, 1))
end

-- Jump straight to the result after a skip.
local function jumpToResult(stage: Stage, info)
	stage.size = info.size
	pose(stage, sizeScale(info.size))
	setGlow(stage, 1)
	if info.mutation then
		recolor(stage, info.mutation)
		local look = CritterRoll.MUTATIONS[info.mutation]
		flash(centerOf(stage), Color3.fromHex(look.callout), heightAt(stage, info.size))
		setGradient(calloutLabel, info.mutation)
		popLabel(calloutLabel, "✨ " .. string.upper(info.mutation) .. " ✨", Color3.fromHex(look.callout), true)
	else
		calloutLabel.Visible = false
	end
	playSound("Pop", semitones(R.Notes[info.size]))
	land(stage, info)
	if not info.mutation then
		task.wait(0.7)
	end
end

local function playReveal(info, preview: boolean?)
	if revealing then
		return
	end
	revealing = true
	-- It would leave us its camera and its stopped walk to go back to.
	FeatherCutscene.stop()
	revealsSeen += 1
	shownEarn = 0
	skipped = false
	skippable = revealsSeen > R.SkipAfter
	skipLabel.Visible = skippable

	local unfreeze = if preview then function() end else freeze()
	local character = player.Character
	if not preview then
		-- the carried copy is made right after the reveal is sent; wait for it so it can be hidden
		if character and not character:FindFirstChild("CarriedCritter") then
			character:WaitForChild("CarriedCritter", 1)
		end
		setCarriedHidden(true)
	end
	local camera = workspace.CurrentCamera
	baseFov = if camera then camera.FieldOfView else 70

	local startedAt = os.clock()
	local plan = RevealPlan.make(info, Random.new())
	local stage = makeStage(info)
	cameraOn(stage, info.size)
	setHudHidden(true)

	-- 1. Burst, then Tiny pops out.
	local info0 = Species.get(info.species)
	local burst = info0 and R.BurstByFamily[info0.family]
	playSound(if burst and hasSound(burst) then burst else "Burst", 1)
	local wasSkipped = hold(R.Burst)
	if not wasSkipped then
		appear(stage)
		wasSkipped = skipped
	end

	-- 2. The charges.
	if not wasSkipped then
		for i, step in plan.steps do
			local rattle, s = shake(stage, step)
			fadeOut(rattle, 0.06)
			if s then
				wasSkipped = true
				break
			end
			if step.pops then
				pop(stage, step, plan)
			else
				fizzle(stage, step)
				if step.drama then
					tweenFov(baseFov, 0.3)
				end
			end
			if skipped then
				wasSkipped = true
				break
			end
			if i < #plan.steps and hold(R.Gap) then
				wasSkipped = true
				break
			end
		end
	end

	skipLabel.Visible = false
	if wasSkipped then
		jumpToResult(stage, info)
	else
		-- 3. Land (no skipping from here: it's nearly over).
		skippable = false
		land(stage, info)
		hold(R.LandHold)
		-- 4. Mutation.
		if info.mutation then
			mutationFinale(stage, info)
			task.wait(0.15)
		end
	end

	-- 4b. A mutated catch stays on show until the player clicks.
	if info.mutation then
		skippable = false
		showcase(stage, info)
	end

	-- 5. Hop onto the head (a preview just puffs away) as the camera glides back.
	tweenFov(baseFov, 0.3)
	if preview then
		task.wait(0.4)
		playSound("Poof", 1, centerOf(stage))
		poof(centerOf(stage), 0.5 + 0.3 * sizeScale(info.size))
		cameraOff(R.Fly + 0.15)
	else
		task.spawn(cameraOff, R.Fly + 0.15)
		flyToHead(stage, info)
	end
	if stage.model then
		stage.model:Destroy()
	end

	setHudHidden(false)
	if not preview then
		setCarriedHidden(false)
		-- "Hide my critters" in Settings hides it again
		CritterVisibility.refreshCarried()
	end
	if RunService:IsStudio() then
		print(
			string.format(
				"[Reveal] %s %s %s%s: %.1fs (planned %.1fs)",
				CritterRoll.SIZES[info.size].name,
				info.species,
				info.mutation or "",
				if wasSkipped then " (skipped)" else "",
				os.clock() - startedAt,
				RevealPlan.duration(plan, info.mutation)
			)
		)
	end
	sizeLabel.Visible = false
	earnLabel.Visible = false
	calloutLabel.Visible = false
	setGradient(calloutLabel, nil)
	unfreeze()
	skippable = false
	revealing = false
end

-- Others' rare catches: a callout above the catcher's head.
local function showOthersCatch(info)
	local character = info.catcher and info.catcher.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(240, 44)
	billboard.StudsOffset = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 200
	billboard.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = info.label .. "!"
	label.TextColor3 = if info.mutation
		then Color3.fromHex(CritterRoll.MUTATIONS[info.mutation].callout)
		else Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Parent = billboard
	billboard.Parent = gui
	task.delay(3, function()
		billboard:Destroy()
	end)
end

-- Studio: "Huge Stormy", "Giant Galaxy Flitwing", "Big surprise" -> a reveal in front of you.
local function previewFromText(text: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local info = { species = "Puff", size = 3, mutation = nil, surprise = false, bucket = nil }
	for word in string.gmatch(text, "%S+") do
		local lower = string.lower(word)
		local known = lower == "surprise" or lower == "none"
		if lower == "surprise" then
			info.surprise = true
		end
		for i, size in CritterRoll.SIZES do
			if string.lower(size.name) == lower then
				info.size = i
				known = true
			end
		end
		for name in CritterRoll.MUTATIONS do
			if string.lower(name) == lower then
				info.mutation = name
				known = true
			end
		end
		if not known then
			info.species = word
		end
	end
	if info.surprise then
		info.bucket = CritterRoll.surpriseBucketFor(info.size)
	end
	info.bucket = info.bucket or CritterRoll.bucketsFor(info.size)[1]
	-- where a poked cloud would be: the reveal camera handles the rest
	info.position = root.Position + root.CFrame.LookVector * 6
	CatchBurst.play(info.position, 1.05, "Cloud", nil, true)
	task.spawn(playReveal, info, true)
end

-- Studio: "Bloom", "Cloud large", "Barrel empty slow" -> just the burst, in front of you. slow plays
-- it at a tenth of the speed.
local function burstFromText(text: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local kind, scale, caught, speed = "Cloud", 1.05, true, 1
	for word in string.gmatch(text, "%S+") do
		local lower = string.lower(word)
		local bucket = Config.Hunt.Buckets[lower]
		if bucket then
			scale = bucket.scale
		elseif lower == "empty" then
			caught = false
		elseif lower == "slow" then
			speed = 0.1
		else
			kind = word
		end
	end
	local spot = HidingSpots.KINDS[kind]
	local at = root.Position + root.CFrame.LookVector * (6 + 3 * scale)
	at = groundUnder(at) + Vector3.new(0, 0.9 * scale, 0)
	CatchBurst.play(at, scale, kind, if spot then spot.puff else nil, caught, speed)
end

function CatchReveal.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "CatchReveal"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	backdrop = Instance.new("TextButton")
	backdrop.Name = "Showcase"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundTransparency = 1
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Visible = false
	backdrop.Parent = gui
	for i, y in { 0, 1 } do
		local shade = Instance.new("Frame")
		shade.Name = if i == 1 then "TopShade" else "BottomShade"
		shade.AnchorPoint = Vector2.new(0, y)
		shade.Position = UDim2.fromScale(0, y)
		shade.Size = UDim2.fromScale(1, 0.5)
		shade.BackgroundColor3 = Color3.fromHex("0E1022")
		shade.BackgroundTransparency = 1
		shade.BorderSizePixel = 0
		local fade = Instance.new("UIGradient")
		fade.Rotation = if i == 1 then 90 else -90 -- opaque at the screen edge, clear toward the middle
		-- firm behind the titles and earnings, fading out toward the middle
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = shade
		shade.Parent = backdrop
		shades[i] = shade
	end
	sizeLabel = makeLabel("Size", 0.14, 0.09)
	calloutLabel = makeLabel("Callout", 0.23, 0.07)
	skipLabel = makeLabel("Skip", 0.9, 0.035)
	continueLabel = makeLabel("Continue", 0.88, 0.045)
	earnLabel = makeLabel("Earnings", 0.3, 0.05)
	earnLabel.TextColor3 = Color3.fromHex("FFD23F")
	continueLabel.Text = "Tap to continue"
	skipLabel.Text = "Tap to skip"
	skipLabel.TextTransparency = 0.3
	gui.Parent = player:WaitForChild("PlayerGui")

	UserInputService.InputBegan:Connect(function(input, processed)
		if not skippable or processed then
			return
		end
		local t = input.UserInputType
		if
			t == Enum.UserInputType.MouseButton1
			or t == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
			or input.KeyCode == Enum.KeyCode.Space
		then
			skipped = true
		end
	end)

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local poofRemote = remotes:WaitForChild("CloudPoof") :: RemoteEvent
	local revealRemote = remotes:WaitForChild("CatchReveal") :: RemoteEvent
	CatchBurst.start()
	poofRemote.OnClientEvent:Connect(function(position, scale, kind, color, caught)
		playSound("Poof", 0.9 + math.random() * 0.2, position)
		CatchBurst.play(position, scale, kind, color, caught)
	end)
	revealRemote.OnClientEvent:Connect(function(info)
		if info.catcher == player then
			-- Studio test runs (RunJumpTrials) skip the reveal, which pauses the controls.
			if RunService:IsStudio() and player:GetAttribute("DevSkipReveal") then
				return
			end
			task.spawn(playReveal, info)
		elseif info.rare then
			showOthersCatch(info)
		end
	end)

	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DevRevealPreview"):Connect(function()
			local text = player:GetAttribute("DevRevealPreview")
			if typeof(text) == "string" and text ~= "" then
				previewFromText(text)
			end
		end)
		player:GetAttributeChangedSignal("DevBurstPreview"):Connect(function()
			local text = player:GetAttribute("DevBurstPreview")
			if typeof(text) == "string" and text ~= "" then
				burstFromText(text)
			end
		end)
	end
end

return CatchReveal
