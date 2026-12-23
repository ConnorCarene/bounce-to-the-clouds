--[[
	FeatherCutscene: picking up a golden feather, about 1.7 seconds. Only on the finder's own device.
	Tuning in Config.GoldenFeathers.Cutscene; docs/feather-cutscene.md has the design.

	  rise   the feather leaps off its spot and spirals up round you on a gold ribbon, while the camera
	         swings in low so it's held against the sky
	  burst  over your head: rays, a ring, sparks and drifting down, you cheer, and the floor's tally
	         comes up with the new one lit
	  bank   it shrinks into the Feathers counter, which ticks up as it lands
	A floor's last feather gets a longer hold, with the others circling it.

	The camera only moves, and you only stop, when you're standing on ground that stays put
	(canStage). In the air, on a bounce cloud's hop, on a dash and so on, everything else plays
	around you as you go. Landing while the feather is still rising is in time for the camera.
	Any press skips to the end.
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CatchBurst = require(script.Parent.Parent.Critters.CatchBurst)
local Bouncers = require(script.Parent.Parent.Movement.Bouncers)
local Chime = require(script.Parent.Parent.Secrets.Chime)
local Dashes = require(script.Parent.Parent.Secrets.Dashes)
local CoinHud = require(script.Parent.Parent.Ui.CoinHud)
local UiKit = require(script.Parent.Parent.Ui.UiKit)
local Music = require(script.Parent.Music)

local FeatherCutscene = {}

export type Find = {
	model: Model?, -- the feather in the world, to copy
	floor: string,
	count: number,
	total: number,
	bonus: number, -- Feathers for completing the floor, or 0
	preview: boolean?,
}

local C = Config.GoldenFeathers.Cutscene
local SOUNDS = Config.GoldenFeathers.Sounds

local GOLD = Color3.fromHex("FFCD46")
local PALE = Color3.fromHex("FFF1B8")
local INK = Color3.fromHex("2A2F45")
local STEP = "FeatherCutscene"
local RAYS = 10
local RING_MAX = 10 -- feathers circling the last one
local CHEER = "rbxassetid://507770677" -- Roblox's own R15 cheer
-- Ground that moves, throws you or gives way: never stop anyone on it.
local UNSAFE = {
	"Bouncer",
	"Slide",
	"PuffStone",
	"PrismBridge",
	"MillWheel",
	"Spin",
	"Sway",
	"HomeCloud",
	"ReturnCloud",
	"LiftCloud",
	"SkySpring",
}
-- These stay on during the cutscene. (Hiding the touch controls would drop a held thumbstick.)
local KEEP_GUIS = { CoinHud = true, TouchGui = true, Toast = true }
-- Each find on a floor sounds a little higher than the one before, up this scale.
local KEYS = { 0, 2, 4, 5, 7 }

local player = Players.LocalPlayer
local stopCurrent: (() -> ())? = nil

---------------------------------------------------------------------------------------------------
-- Helpers

local function ease(t: number, style: Enum.EasingStyle, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(math.clamp(t, 0, 1), style, direction or Enum.EasingDirection.Out)
end

local function curve(points: { { number } }): NumberSequence
	local keys = {}
	for i, p in points do
		keys[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(keys)
end

local function tween(instance: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t = TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), props)
	t:Play()
	return t
end

-- Plays a sound of Config.GoldenFeathers.Sounds `key` semitones up, or `standIn` while it has no file.
local function playSound(name: string, key: number, standIn: () -> ())
	local spec = SOUNDS[name]
	if spec.id == "" then
		standIn()
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "Feather" .. name
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.PlaybackSpeed = 2 ^ (key / 12)
	sound.Parent = SoundService
	sound:Play()
	task.delay(6, sound.Destroy, sound)
end

local function notes(list: { number }, gap: number, key: number, volume: number)
	for i, note in list do
		task.delay((i - 1) * gap, Chime.note, note + key, volume)
	end
end

-- One burst of particles at `position`.
local function emit(position: Vector3, count: number, life: NumberRange, props: { [string]: any })
	local attachment = Instance.new("Attachment")
	attachment.Name = "FeatherBurst"
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = life
	emitter.LightInfluence = 0
	emitter.SpreadAngle = Vector2.new(180, 180)
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = attachment
	emitter:Emit(count)
	task.delay(life.Max + 0.2, attachment.Destroy, attachment)
end

local function glow(position: Vector3, size: number, seconds: number)
	emit(position, 1, NumberRange.new(seconds), {
		Texture = CatchBurst.texture("Glow"),
		Color = ColorSequence.new(PALE, GOLD),
		Size = curve({ { 0, size * 0.4 }, { 0.25, size }, { 1, size * 0.7 } }),
		Transparency = curve({ { 0, 0.45 }, { 0.3, 0.65 }, { 1, 1 } }),
		Speed = NumberRange.new(0),
		LightEmission = 1,
	})
end

local function sparks(position: Vector3, count: number, speed: number)
	emit(position, count, NumberRange.new(0.3, 0.55), {
		Texture = CatchBurst.texture("Streak"),
		Color = ColorSequence.new(Color3.new(1, 1, 1), GOLD),
		Size = curve({ { 0, 1.1 }, { 0.6, 0.8 }, { 1, 0 } }),
		Speed = NumberRange.new(speed * 0.6, speed),
		Drag = 5,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(0.5),
		LightEmission = 1,
		ZOffset = 0.5,
	})
end

local function ring(position: Vector3, size: number)
	emit(position, 1, NumberRange.new(0.45), {
		Texture = CatchBurst.texture("Ring"),
		Color = ColorSequence.new(PALE, GOLD),
		Size = curve({ { 0, size * 0.15 }, { 0.35, size * 0.75 }, { 1, size } }),
		Transparency = curve({ { 0, 0 }, { 0.5, 0.25 }, { 1, 1 } }),
		Speed = NumberRange.new(0),
		LightEmission = 0.6,
	})
end

-- Gold down that puffs out and rocks its way to the ground.
local function down(position: Vector3, count: number)
	emit(position, count, NumberRange.new(1.2, 2), {
		Texture = CatchBurst.texture("Petal"),
		Color = ColorSequence.new(PALE, GOLD),
		Size = curve({ { 0, 0.25 }, { 0.15, 0.6 }, { 0.75, 0.5 }, { 1, 0 } }),
		Speed = NumberRange.new(9, 16),
		Drag = 4,
		Acceleration = Vector3.new(0, -7, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-160, 160),
		LightEmission = 0.35,
		ZOffset = 0.8,
	})
end

---------------------------------------------------------------------------------------------------
-- The feather, its ribbon and its rays

local function copyFeather(source: Model): Model
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			-- Untagged, or GoldenFeathers would take it for another one to find.
			CollectionService:RemoveTag(d, "GoldenFeather")
			d.LocalTransparencyModifier = 0
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = true
			d.Rate = 24
		end
	end
	model.Name = "FoundFeather"
	model.Parent = Workspace
	return model
end

local function addRibbon(model: Model)
	local core = model.PrimaryPart
	if not core then
		return
	end
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.4, 0)
	bottom.Position = Vector3.new(0, -0.4, 0)
	top.Parent, bottom.Parent = core, core
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Lifetime = 0.4
	trail.Color = ColorSequence.new(GOLD)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.LightEmission = 0.4
	trail.LightInfluence = 0
	trail.FaceCamera = true
	trail.Parent = core
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 16
	light.Brightness = 1.5
	light.Shadows = false
	light.Parent = core
end

type Rays = { part: Part, update: (at: Vector3, eye: Vector3, reach: number, turn: number, fade: number) -> () }

-- Shafts of light fanned round a point, always square on to the camera.
local function makeRays(): Rays
	local part = Instance.new("Part")
	part.Name = "FeatherRays"
	part.Size = Vector3.one * 0.1
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	local rays = {}
	for i = 1, RAYS do
		local a = i / RAYS * 2 * math.pi
		local inner, outer = Instance.new("Attachment"), Instance.new("Attachment")
		inner.Parent, outer.Parent = part, part
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = inner, outer
		beam.Color = ColorSequence.new(PALE, GOLD)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0 = 0.15
		beam.Parent = part
		-- long and short in turn
		local long = if i % 2 == 0 then 1 else 0.65
		rays[i] =
			{ inner = inner, outer = outer, beam = beam, long = long, way = Vector3.new(math.cos(a), math.sin(a), 0) }
	end
	part.Parent = Workspace
	return {
		part = part,
		update = function(at, eye, reach, turn, fade)
			-- a little behind the feather
			local away = (at - eye).Unit
			part.CFrame = CFrame.lookAt(at + away * 1.5, eye) * CFrame.Angles(0, 0, turn)
			for _, ray in rays do
				ray.inner.Position = ray.way * 0.8
				ray.outer.Position = ray.way * math.max(reach * ray.long, 0.9)
				ray.beam.Width1 = reach * ray.long * 0.32
				ray.beam.Transparency = NumberSequence.new(1 - 0.6 * fade, 1)
			end
		end,
	}
end

---------------------------------------------------------------------------------------------------
-- The screen: cinema bars, the tally, and the feather that flies to the counter

local function outlined(props: { [string]: any }): TextLabel
	local label = UiKit.text(props)
	label.TextStrokeColor3 = INK
	label.TextStrokeTransparency = 0
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

local function makeBars(gui: ScreenGui): (number) -> ()
	local bars = {}
	for i = 0, 1 do
		bars[i] = UiKit.make("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, i),
			Position = UDim2.fromScale(0, i),
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = INK,
			Parent = gui,
		})
	end
	return function(amount: number)
		for i = 0, 1 do
			bars[i].Size = UDim2.fromScale(1, 0.09 * amount)
		end
	end
end

-- The words and one pip per feather on the floor, the new one popping in last.
local function showTally(gui: ScreenGui, find: Find): CanvasGroup
	local set = find.bonus > 0
	local still = UiKit.reducedMotion()
	local box = UiKit.make("CanvasGroup", {
		Name = "Tally",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.77),
		Size = UDim2.fromOffset(560, 130),
		Parent = gui,
	})
	local fit = UiKit.make("UIScale", { Parent = box })
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local size = math.min(if UiKit.isPhone(view) then 0.75 else 1.15, view.X * 0.95 / 560)
	fit.Scale = if still then size else size * 0.6
	tween(fit, 0.25, { Scale = size }, Enum.EasingStyle.Back)

	outlined({
		Name = "Title",
		FontFace = UiKit.TITLE,
		TextSize = 42,
		TextColor3 = GOLD,
		Size = UDim2.new(1, 0, 0, 50),
		Text = if set then string.format("All %d golden feathers!", find.total) else "Golden feather!",
		Parent = box,
	})
	outlined({
		Name = "Floor",
		TextSize = 22,
		TextColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 28),
		Text = if set
			then string.format("%s complete! +%d Feathers", find.floor, find.bonus)
			else string.format("%d of %d on %s", find.count, find.total, find.floor),
		Parent = box,
	})
	local row = UiKit.make("Frame", {
		Name = "Pips",
		Position = UDim2.fromOffset(0, 88),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = box,
	})
	UiKit.list(row, true, 7)
	for i = 1, find.total do
		local lit = i <= find.count
		-- in a slot of its own, so the new one popping in doesn't push the rest about
		local slot = UiKit.make("Frame", {
			Size = UDim2.fromOffset(13, 13),
			BackgroundTransparency = 1,
			LayoutOrder = i,
			Parent = row,
		})
		local pip = UiKit.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if lit then GOLD else INK,
			BackgroundTransparency = if lit then 0 else 0.45,
			Parent = slot,
		})
		UiKit.corner(pip)
		UiKit.stroke(pip, 2, if lit then INK else Color3.new(1, 1, 1))
		if i == find.count and not still then
			local pop = UiKit.make("UIScale", { Scale = 0, Parent = pip })
			task.delay(0.2, function()
				if pip.Parent then
					pop.Scale = 2.4
					tween(pop, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
				end
			end)
		end
	end
	return box
end

-- Feather icons fly from `from` (a point on the screen) to the counter. It counts up on the first.
local function bank(from: Vector2, count: number, key: number, pays: number)
	local target = CoinHud.featherBox()
	local gui = UiKit.screen("FeatherBank", { ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 15 })
	gui.Parent = player:WaitForChild("PlayerGui")
	for i = 1, count do
		task.delay((i - 1) * 0.07, function()
			local icon = UiKit.icon("feather", 46, nil, nil, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(from.X, from.Y),
				Parent = gui,
			})
			local scale = UiKit.make("UIScale", { Parent = icon })
			local start = os.clock()
			while target and os.clock() - start < C.Bank do
				local u = ease((os.clock() - start) / C.Bank, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local to = target.AbsolutePosition - gui.AbsolutePosition + Vector2.new(20, target.AbsoluteSize.Y / 2)
				-- a curve that sags below the straight line
				local bend = Vector2.new((from.X + to.X) / 2, math.max(from.Y, to.Y) + 40 * i)
				local p = from:Lerp(bend, u):Lerp(bend:Lerp(to, u), u)
				icon.Position = UDim2.fromOffset(p.X, p.Y)
				scale.Scale = 1.3 - 0.6 * u
				task.wait()
			end
			icon:Destroy()
			if i == 1 then
				if pays > 0 then
					CoinHud.landFeathers(pays)
				end
				playSound("Bank", key, function()
					Chime.note(24 + key, 0.45)
				end)
			end
			if i == count then
				gui:Destroy()
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------
-- Taking the stage

-- The character's parts, if it can be in a cutscene.
local function body(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

-- Something else is moving the player or using the screen.
local function taken(): boolean
	return player:GetAttribute("InFlight") ~= nil or player:GetAttribute("Training") == true
end

-- True if the player can be stopped here and the camera borrowed.
local function canStage(humanoid: Humanoid, root: BasePart): boolean
	local camera = Workspace.CurrentCamera
	if
		UiKit.reducedMotion()
		or not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or taken()
		or Dashes.running()
		or Bouncers.hopping()
		or root.Anchored
		or humanoid.FloorMaterial == Enum.Material.Air
	then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	params.RespectCanCollide = true
	local hit =
		Workspace:Raycast(root.Position, Vector3.new(0, -(humanoid.HipHeight + root.Size.Y / 2 + 1.2), 0), params)
	if not hit then
		return false
	end
	local at: Instance? = hit.Instance
	if at and at:IsA("BasePart") and not at.Anchored then
		return false
	end
	while at and at ~= Workspace do
		for _, tag in UNSAFE do
			if CollectionService:HasTag(at, tag) then
				return false
			end
		end
		at = at.Parent
	end
	return true
end

-- A camera spot, as a direction and distance from a point near the player.
type Shot = { yaw: number, pitch: number, distance: number, focus: Vector3, fov: number }

local function shotFrame(shot: Shot, root: Vector3): CFrame
	local focus = root + shot.focus
	local back = CFrame.fromOrientation(shot.pitch, shot.yaw, 0).LookVector
	return CFrame.lookAt(focus + back * math.max(shot.distance, 0.1), focus)
end

-- The way the player was looking, written as a Shot, so blending back to it lands exactly there.
local function currentShot(camera: Camera, root: Vector3): Shot
	local back = -camera.CFrame.LookVector
	local distance = math.max((camera.CFrame.Position - root).Magnitude, 0.5)
	return {
		yaw = math.atan2(-back.X, -back.Z),
		pitch = math.asin(math.clamp(back.Y, -1, 1)),
		distance = distance,
		focus = camera.CFrame.Position - back * distance - root,
		fov = camera.FieldOfView,
	}
end

-- True if nothing you can see is between two points. Invisible parts (zones, walls) don't count, and
-- go on the `ignore` list.
local function seen(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 1, 12 do
		params.FilterDescendantsInstances = ignore
		local hit = Workspace:Spherecast(from, 0.4, to - from, params)
		if not hit then
			return true
		elseif not hit.Instance:IsA("BasePart") or hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 0.95 then
			return false
		end
		table.insert(ignore, hit.Instance)
	end
	return false
end

-- The nearest clear view of the player and the feather, round from where the camera is, or nil.
local function findShot(from: Shot, root: Vector3): Shot?
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local feather = root + Vector3.new(0, C.Apex, 0)
	for _, pitch in { C.Pitch, C.Pitch + 14 } do
		for _, swing in { 22, -22, 0, 50, -50, 85, -85, 130, -130 } do
			local shot = {
				yaw = from.yaw + math.rad(swing),
				pitch = math.rad(pitch),
				distance = C.Distance,
				focus = Vector3.new(0, C.Apex * 0.42, 0),
				fov = from.fov,
			}
			local eye = shotFrame(shot, root).Position
			if seen(root, eye, ignore) and seen(feather, eye, ignore) then
				return shot
			end
		end
	end
	return nil
end

local function blend(a: Shot, b: Shot, t: number): Shot
	return {
		yaw = a.yaw + (b.yaw - a.yaw) * t,
		pitch = a.pitch + (b.pitch - a.pitch) * t,
		distance = a.distance + (b.distance - a.distance) * t,
		focus = a.focus:Lerp(b.focus, t),
		fov = a.fov + (b.fov - a.fov) * t,
	}
end

type Stage = { at: number, from: Shot, to: Shot, leave: () -> () }

-- Stops the player, clears the screen and turns the music down. `leave` puts it all back.
local function takeStage(humanoid: Humanoid, root: BasePart, now: number): Stage?
	local camera = Workspace.CurrentCamera
	local from = currentShot(camera, root.Position)
	local to = findShot(from, root.Position)
	if not to then
		return nil
	end
	local walk, jumpHeight, jumpPower, turns =
		humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower, humanoid.AutoRotate
	humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower, humanoid.AutoRotate = 0, 0, 0, false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	-- Held in place, so nothing can blow or knock you off a ledge meanwhile.
	root.Anchored = true
	-- Turned to the camera, so your face is in the shot.
	local at = root.Position
	local back = (shotFrame(to, at).Position - at) * Vector3.new(1, 0, 1)
	local turn = tween(root, 0.3, { CFrame = CFrame.lookAt(at, at + back) })

	local hidden: { ScreenGui } = {}
	for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
		if
			gui:IsA("ScreenGui")
			and gui.Enabled
			and not KEEP_GUIS[gui.Name]
			and not string.find(gui.Name, "^Feather")
		then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	Music.duck(true)
	camera.CameraType = Enum.CameraType.Scriptable

	return {
		at = now,
		from = from,
		to = to,
		leave = function()
			turn:Cancel()
			if root.Parent then
				root.Anchored = false
			end
			if humanoid.Parent then
				humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = walk, jumpHeight, jumpPower
				humanoid.AutoRotate = turns
			end
			for _, gui in hidden do
				if gui.Parent then
					gui.Enabled = true
				end
			end
			Music.duck(false)
			camera.FieldOfView = from.fov
			camera.CameraType = Enum.CameraType.Custom
		end,
	}
end

---------------------------------------------------------------------------------------------------

-- Loads the sounds ahead, so the first find isn't out of step with its picture.
function FeatherCutscene.preload()
	local sounds = {}
	for _, spec in SOUNDS do
		if spec.id ~= "" then
			local sound = Instance.new("Sound")
			sound.SoundId = spec.id
			table.insert(sounds, sound)
		end
	end
	ContentProvider:PreloadAsync(sounds)
	for _, sound in sounds do
		sound:Destroy()
	end
end

-- Ends the one that's playing, at once.
function FeatherCutscene.stop()
	if stopCurrent then
		stopCurrent()
	end
end

function FeatherCutscene.play(find: Find)
	FeatherCutscene.stop()
	local humanoid, root = body()
	local set = find.bonus > 0
	local key = if set then 0 else KEYS[math.clamp(math.ceil(find.count / find.total * #KEYS), 1, #KEYS)]
	local pays = if find.preview then 0 else Config.GoldenFeathers.Reward + find.bonus
	if not humanoid or not root then
		return
	end
	if pays > 0 then
		CoinHud.holdFeathers(pays)
	end

	local gui = UiKit.screen("FeatherCutscene", { ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = -5 })
	gui.Parent = player:WaitForChild("PlayerGui")
	local setBars = makeBars(gui)
	local feather = if find.model then copyFeather(find.model) else nil
	local circle: { Model } = {}
	local rays: Rays? = nil
	local tally: CanvasGroup? = nil
	local cheer: AnimationTrack? = nil
	local grade: ColorCorrectionEffect? = nil

	-- Where it starts, round the player: the spiral sets off from there.
	local offset = if feather and not find.preview
		then feather:GetPivot().Position - root.Position
		else root.CFrame.LookVector * 4
	local angle0 = math.atan2(offset.Z, offset.X)
	local radius0 = math.max((offset * Vector3.new(1, 0, 1)).Magnitude, 1.5)
	local startAt = root.Position

	local elapsed = 0
	local stage: Stage? = nil
	local burstAt: number? = nil
	local bankedAt: number? = nil
	local skipped = false
	local connections: { RBXScriptConnection } = {}
	local done = false

	local function finish()
		if done then
			return
		end
		done = true
		stopCurrent = nil
		RunService:UnbindFromRenderStep(STEP)
		for _, connection in connections do
			connection:Disconnect()
		end
		if stage then
			stage.leave()
		end
		if cheer then
			cheer:Stop(0.2)
		end
		if feather then
			feather:Destroy()
		end
		for _, other in circle do
			other:Destroy()
		end
		if rays then
			rays.part:Destroy()
		end
		if grade then
			local g = grade
			tween(g, 0.3, { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
			task.delay(0.35, g.Destroy, g)
		end
		if tally then
			tween(tally, 0.25, { GroupTransparency = 1 })
		end
		task.delay(0.3, gui.Destroy, gui)
		-- Cut short before it was banked: the count still has to catch up.
		if pays > 0 and not bankedAt then
			CoinHud.landFeathers(pays)
		end
	end
	stopCurrent = finish

	local function held(): Vector3
		return (root :: BasePart).Position + Vector3.new(0, C.Apex, 0)
	end

	local function burst()
		burstAt = elapsed
		local at = held()
		local big = if set then 1.6 else 1
		-- Kept low: any brighter and it whites out the feather and your face.
		glow(at, if set then 8 else 7, 0.35)
		ring(at, 13 * big)
		sparks(at, if set then 28 else 16, 34 * big)
		down(at, if set then 34 else 14)
		if feather and feather.PrimaryPart then
			local light = feather.PrimaryPart:FindFirstChildOfClass("PointLight")
			if light then
				light.Brightness = 2.5
				tween(light, 0.6, { Brightness = 1.5 })
			end
		end
		rays = makeRays()
		tally = showTally(gui, find)
		if set then
			playSound("Set", 0, function()
				notes({ 0, 4, 7, 12 }, 0.11, 0, 0.8)
				task.delay(0.5, notes, { 12, 16, 19, 24 }, 0, 0, 0.6)
			end)
			grade = Instance.new("ColorCorrectionEffect")
			local g = grade :: ColorCorrectionEffect
			g.Name = "FeatherGrade"
			g.Parent = Lighting
			tween(g, 0.25, { Brightness = 0.04, Saturation = 0.15, TintColor = Color3.fromHex("FFF0CC") })
		else
			playSound("Reveal", key, function()
				notes({ 12, 16, 19 }, 0, key, 0.6)
			end)
		end
		-- Not with a critter on your head, or if you're on the move.
		local animator = (humanoid :: Humanoid):FindFirstChildOfClass("Animator")
		if
			stage
			and animator
			and humanoid.RigType == Enum.HumanoidRigType.R15
			and not player:GetAttribute("Carrying")
		then
			local animation = Instance.new("Animation")
			animation.AnimationId = CHEER
			cheer = animator:LoadAnimation(animation)
			local track = cheer :: AnimationTrack
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = false
			track:Play(0.1)
		end
	end

	local function toBank()
		bankedAt = elapsed
		local camera = Workspace.CurrentCamera
		local point = camera:WorldToViewportPoint(held())
		local from = if point.Z > 0 then Vector2.new(point.X, point.Y) else camera.ViewportSize / 2
		glow(held(), 4, 0.25)
		sparks(held(), 6, 18)
		bank(from, if set then 5 else 1, key, pays)
	end

	-- The camera's share of the cutscene shot, 0 (the player's own view) to 1.
	local function cameraShare(): number
		if not stage then
			return 0
		end
		local into = ease((elapsed - stage.at) / C.CameraIn, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut)
		if bankedAt then
			return into
				* (1 - ease((elapsed - bankedAt) / C.CameraOut, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut))
		end
		return into
	end

	local function poseFeathers(at: Vector3, eye: Vector3)
		if feather then
			local scale, position, spin
			if not burstAt then
				local u = math.clamp(elapsed / C.Rise, 0, 1)
				local angle = angle0 + 1.25 * 2 * math.pi * ease(u, Enum.EasingStyle.Sine)
				local radius = radius0 * (1 - u ^ 3)
				local height = offset.Y + (C.Apex - offset.Y) * ease(u, Enum.EasingStyle.Quad)
				position = at + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
				scale = C.HeldScale * (0.75 + 0.25 * u)
				spin = CFrame.Angles(0, elapsed * 14, 0)
			else
				local since = elapsed - burstAt
				position = held() + Vector3.new(0, math.sin(since * 4) * 0.15, 0)
				scale = C.HeldScale * (1 + 0.5 * (1 - ease(since / 0.3, Enum.EasingStyle.Back)))
				-- its flat side to the camera, rocking
				local flat = (eye - position) * Vector3.new(1, 0, 1)
				local facing = if flat.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, flat) else CFrame.identity
				spin = facing * CFrame.Angles(0, math.sin(since * 5) * 0.35, 0)
				if bankedAt then
					scale *= 1 - ease((elapsed - bankedAt) / 0.15, Enum.EasingStyle.Quad)
				end
			end
			feather:ScaleTo(math.max(scale, 0.02))
			feather:PivotTo(CFrame.new(position) * spin)
		end
		-- The floor's others wind in round the last one, then out into the light.
		for i, other in circle do
			local wind = ease(elapsed / (C.Rise + 0.3), Enum.EasingStyle.Quad)
			local gather = if bankedAt then ease((elapsed - bankedAt) / 0.2, Enum.EasingStyle.Quad) else 0
			local radius = (11 - 6.5 * wind) * (1 - gather)
			local angle = i / #circle * 2 * math.pi + elapsed * 2.6
			local position = at
				+ Vector3.new(
					math.cos(angle) * radius,
					C.Apex - 1 + math.sin(angle * 2) * 0.5,
					math.sin(angle) * radius
				)
			other:ScaleTo(math.max(0.5 * wind * (1 - gather), 0.02))
			other:PivotTo(CFrame.new(position) * CFrame.Angles(0, -angle, 0))
		end
	end

	local function step(dt: number)
		elapsed += dt
		local camera = Workspace.CurrentCamera
		local h, r = body()
		if
			h ~= humanoid
			or r ~= root
			or not camera
			or taken()
			or (stage and (root.Position - startAt).Magnitude > 12)
		then
			finish()
			return
		end
		local at = root.Position

		if not stage and not burstAt and not skipped and canStage(humanoid, root) then
			startAt = at
			stage = takeStage(humanoid, root, elapsed)
		end

		if not burstAt then
			local ready = if stage then math.max(C.Rise, stage.at + C.CameraIn) else C.Rise
			if elapsed >= ready or skipped then
				burst()
			end
		elseif not bankedAt and (skipped or elapsed - burstAt >= (if set then C.SetHold else C.Hold)) then
			toBank()
		end

		local share = cameraShare()
		if stage then
			local frame = shotFrame(blend(stage.from, stage.to, share), at)
			local punch = if burstAt then math.exp(-(elapsed - burstAt) * 5) else 0
			camera.CFrame = frame
			camera.Focus = CFrame.new(at)
			camera.FieldOfView = stage.from.fov - C.Punch * punch * share
			setBars(share)
		end
		local eye = camera.CFrame.Position
		poseFeathers(at, eye)
		if rays and burstAt then
			local since = elapsed - burstAt
			local fade = if bankedAt then 1 - math.clamp((elapsed - bankedAt) / 0.2, 0, 1) else 1
			local reach = (if set then 11 else 7) * ease(since / 0.3, Enum.EasingStyle.Back)
			rays.update(held(), eye, reach, if UiKit.reducedMotion() then 0 else since * 0.6, fade)
		end

		if bankedAt and elapsed - bankedAt >= C.CameraOut then
			finish()
		end
	end

	if feather then
		addRibbon(feather)
		if set and find.model then
			for i = 1, math.min(find.total - 1, RING_MAX) do
				circle[i] = copyFeather(find.model)
			end
		end
		local from = root.Position + offset
		glow(from, 5, 0.3)
		sparks(from, 10, 24)
	end
	playSound("Grab", key, function()
		Chime.note(key, 0.7)
	end)
	playSound("Rise", key, function()
		notes({ 4, 7, 9 }, C.Rise / 4, key, 0.35)
	end)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			local kind, code = input.UserInputType, input.KeyCode
			-- The touch jump button counts as "processed", so any new touch will do.
			local press = kind == Enum.UserInputType.Touch
				or (
					not processed
					and (
						kind == Enum.UserInputType.MouseButton1
						or code == Enum.KeyCode.Space
						or code == Enum.KeyCode.ButtonA
					)
				)
			if press and stage and elapsed >= C.SkipAfter then
				skipped = true
			end
		end)
	)
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function(dt)
		-- Whatever goes wrong, never leave the player stopped with a borrowed camera.
		local ok, problem = pcall(step, dt)
		if not ok then
			warn("[FeatherCutscene] " .. tostring(problem))
			finish()
		end
	end)
end

return FeatherCutscene
