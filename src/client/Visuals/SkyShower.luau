--[[
	SkyShower: what a Sky Shower looks like (src/server/Services/SkyShowerService). Everything is made
	on this player's device from the stars listed in ReplicatedStorage.SkyShower: the banner, each star
	falling with a trail, the flash where it lands, and a golden beam with its distance that stands
	over it until someone catches it. Being local, a beam shows across the whole island however little
	of the map is streamed in. Beams only show for stars on the player's own floor.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local TrainingConfig = require(ReplicatedStorage.Shared.TrainingConfig)
local UiKit = require(script.Parent.Parent.Ui.UiKit)

local SkyShower = {}

local GOLD = Color3.fromRGB(255, 214, 92)
local PALE = Color3.fromRGB(255, 246, 210)
local SHAKE_RANGE = 180

local banner: TextLabel
local bannerShown = 0

local function say(text: string, seconds: number)
	bannerShown += 1
	local mine = bannerShown
	banner.Text = text
	banner.Visible = true
	banner.TextTransparency = 1
	TweenService:Create(banner, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	task.delay(seconds, function()
		if bannerShown == mine then
			banner.Visible = false
		end
	end)
end

local function makeBanner()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkyShower"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Size = UDim2.fromScale(0.7, 0.06)
	banner.BackgroundTransparency = 1
	banner.TextScaled = true
	banner.Font = Enum.Font.FredokaOne
	banner.TextColor3 = GOLD
	banner.TextStrokeColor3 = Color3.fromRGB(80, 50, 10)
	banner.TextStrokeTransparency = 0.1
	banner.Visible = false
	banner.Parent = gui
	-- On a phone 0.26 is where the Plot and Spawn keys are, so it goes under the quest card.
	UiKit.onViewport(function(view: Vector2)
		banner.Position = UDim2.fromScale(0.5, if UiKit.isPhone(view) then 0.54 else 0.26)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function sound(id: string, volume: number, pitch: number)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 8)
end

local function glow(name: string, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

local function eyePosition(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- Which layer this player is on, by height (each layer owns the slice from 100 under its base).
local function myLayer(): number
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local y = if root and root:IsA("BasePart") then root.Position.Y else 0
	local layer = 1
	for i, spec in Config.World.Layers do
		if y > spec.baseY - 100 then
			layer = i
		end
	end
	return layer
end

local function fall(target: Vector3, seconds: number)
	local side = Vector3.new(0.8, 0, 0.6) * 340
	local from = target + side + Vector3.new(0, 520, 0)
	local star = glow("FallingStar", Enum.PartType.Ball, Vector3.one * 9, PALE)
	star.Position = from
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, 4, 0)
	bottom.Position = Vector3.new(0, -4, 0)
	top.Parent = star
	bottom.Parent = star
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.9
	trail.Color = ColorSequence.new(PALE, GOLD)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = star
	star.Parent = Workspace

	local start = os.clock()
	while true do
		local t = math.min((os.clock() - start) / seconds, 1)
		star.Position = from:Lerp(target, t * t)
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	star.Transparency = 1
	Debris:AddItem(star, 1.5)

	-- The landing: a ring of light, a burst of sparks, and a shake if it's close.
	local ring = glow("StarRing", Enum.PartType.Cylinder, Vector3.new(0.6, 6, 6), GOLD)
	ring.CFrame = CFrame.new(target) * CFrame.Angles(0, 0, math.rad(90))
	ring.Transparency = 0.2
	ring.Parent = Workspace
	TweenService:Create(
		ring,
		TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.2, 60, 60), Transparency = 1 }
	):Play()
	Debris:AddItem(ring, 1)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(PALE, GOLD)
	sparks.Size = NumberSequence.new(2, 0)
	sparks.Lifetime = NumberRange.new(0.6, 1.2)
	sparks.Speed = NumberRange.new(25, 50)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 1
	sparks.Enabled = false
	sparks.Parent = star
	sparks:Emit(40)

	local distance = (eyePosition() - target).Magnitude
	sound("rbxasset://sounds/impact_explosion_03.mp3", 0.5 * math.clamp(1 - distance / 900, 0.1, 1), 1.5)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and distance < SHAKE_RANGE then
		local power = 0.8 * (1 - distance / SHAKE_RANGE)
		for i = 10, 1, -1 do
			humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * power * i / 5
			task.wait(0.03)
		end
		humanoid.CameraOffset = Vector3.zero
	end
end

type Beam = { part: Part, label: TextLabel, gui: BillboardGui, star: Instance }

local function makeBeam(star: Instance): Beam
	local position = star:GetAttribute("Position") :: Vector3
	local height = Config.SkyShower.BeamHeight
	local part = glow("StarBeam", Enum.PartType.Cylinder, Vector3.new(height, 5, 5), GOLD)
	part.CFrame = CFrame.new(position + Vector3.new(0, height / 2 - 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	part.Transparency = 0.6
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 14 - height / 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 1500
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = GOLD
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = part
	part.Parent = Workspace
	return { part = part, label = label, gui = gui, star = star }
end

function SkyShower.start()
	makeBanner()
	local folder = ReplicatedStorage:WaitForChild("SkyShower")
	local beams: { [Instance]: Beam } = {}
	local chime = TrainingConfig.Sounds.Good

	local function announce()
		local startsAt = folder:GetAttribute("StartsAt")
		if type(startsAt) == "number" and startsAt > Workspace:GetServerTimeNow() then
			say("A Sky Shower is coming! Watch for falling stars", Config.SkyShower.WarnSeconds)
			sound(chime.Id, chime.Volume, 0.8)
		end
	end
	folder:GetAttributeChangedSignal("StartsAt"):Connect(announce)
	announce()

	local function onStar(star: Instance)
		local position = star:GetAttribute("Position")
		local landsAt = star:GetAttribute("LandsAt")
		if typeof(position) ~= "Vector3" or type(landsAt) ~= "number" then
			return
		end
		star:GetAttributeChangedSignal("CaughtBy"):Connect(function()
			local name = star:GetAttribute("CaughtBy")
			if name then
				say(string.format("%s caught a star critter!", name), 3)
			end
		end)
		local left = landsAt - Workspace:GetServerTimeNow()
		if left > 0.3 then
			fall(position, left)
			say(string.format("A star landed on %s!", tostring(star:GetAttribute("Place"))), 3.5)
		end
		if star.Parent == folder then
			beams[star] = makeBeam(star)
		end
	end
	folder.ChildAdded:Connect(onStar)
	folder.ChildRemoved:Connect(function(star)
		local beam = beams[star]
		beams[star] = nil
		if beam then
			TweenService:Create(beam.part, TweenInfo.new(0.6), { Transparency = 1 }):Play()
			beam.gui:Destroy()
			Debris:AddItem(beam.part, 0.7)
		end
	end)
	for _, star in folder:GetChildren() do
		task.spawn(onStar, star)
	end

	while true do
		local layer, eye = myLayer(), eyePosition()
		for star, beam in beams do
			local show = star:GetAttribute("Layer") == layer and star:GetAttribute("CaughtBy") == nil
			beam.part.Transparency = if show then 0.6 + 0.12 * math.sin(os.clock() * 3) else 1
			beam.gui.Enabled = show
			local distance = (eye - (star:GetAttribute("Position") :: Vector3)).Magnitude
			beam.label.Text = string.format("★ %d studs", math.floor(distance / 5) * 5)
		end
		task.wait(0.1)
	end
end

return SkyShower
