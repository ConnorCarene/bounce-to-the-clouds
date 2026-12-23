--[[
	AmbientSound: the background sound of each place, on each player's own device. Tuning and
	sound ids in Shared.AmbienceConfig.Sound.

	Beds: long loops that play everywhere at once, each at a volume set by where you are:
	- Plaza: on floor 1, low down, near the hub centre (fades out over PlazaFade studs).
	- Meadow: the rest of floor 1 (the Meadow Hills islands).
	- Town: floor 2 (Kite Town). Rafters: floor 3. Shelf: floor 4.
	- Wind: between floors (flying up with the Sky Spring), and a little up high on floor 1.
	- HighWind: up on floor 2's shoulders and peak, and the top of the climb between floors.
	"Floor" is SkyThemes.floorPosition of your character's height, so it blends like the sky.

	Spots: 3D sounds on things in the world, found by name as they stream in, playing only
	when you're within earshot: waterfalls (layer 1), fountains, the bell and clock towers'
	belfries (wind chimes).

	All of it goes through the SoundGroup SoundService.Ambience, so a settings toggle can mute it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AmbienceConfig = require(ReplicatedStorage.Shared.AmbienceConfig)
local Config = require(ReplicatedStorage.Shared.Config)
local SkyThemes = require(script.Parent.SkyThemes)

local Cfg = AmbienceConfig.Sound

local AmbientSound = {}

type Spot = { sound: Sound, at: Vector3, max: number }

local group: SoundGroup
local beds: { [string]: { sound: Sound, volume: number, zone: string } } = {}
local spots: { Spot } = {}
local spotSeen: { [Instance]: boolean } = {}

-- Zone weights (0..1) for a listener position. Exposed for tests.
function AmbientSound.weights(pos: Vector3): { [string]: number }
	local floor = SkyThemes.floorPosition(pos.Y)
	local whole = math.floor(floor)
	local frac = floor - whole
	-- 1 halfway between floors, 0 on a floor.
	local transit = math.sin(math.pi * frac)
	local floor1 = math.clamp(2 - floor, 0, 1) * (1 - transit)
	local floor2 = math.clamp(1 - math.abs(floor - 2), 0, 1) * (1 - transit)
	local floor3 = math.clamp(1 - math.abs(floor - 3), 0, 1) * (1 - transit)
	local floor4 = math.clamp(floor - 3, 0, 1) * (1 - transit)
	local flat = Vector2.new(pos.X, pos.Z).Magnitude
	local near = math.clamp((Cfg.PlazaRadius + Cfg.PlazaFade - flat) / Cfg.PlazaFade, 0, 1)
	if pos.Y > Cfg.PlazaTop then
		near *= math.clamp(1 - (pos.Y - Cfg.PlazaTop) / 40, 0, 1)
	end
	local base2 = Config.World.Layers[2].baseY
	-- Higher up a floor: the Hilltop (floor 1, ~500) and the shoulders/peak (floor 2).
	local high1 = math.clamp((pos.Y - 250) / 300, 0, 1)
	local high2 = math.clamp((pos.Y - (base2 + 180)) / 220, 0, 1)
	-- Floor 3 up the rainbow.
	local high3 = math.clamp((pos.Y - (Config.World.Layers[3].baseY + 130)) / 150, 0, 1)
	-- Floor 4 up over the kettle.
	local high4 = math.clamp((pos.Y - (Config.World.Layers[4].baseY + 130)) / 150, 0, 1)
	return {
		Plaza = floor1 * near,
		Meadow = floor1 * (1 - near),
		Town = floor2 * (1 - 0.5 * high2),
		Rafters = floor3 * (1 - 0.4 * high3),
		Shelf = floor4,
		Wind = math.clamp(0.25 + 0.75 * transit + 0.35 * floor1 * high1, 0, 1) * (1 - 0.6 * floor2 * high2),
		HighWind = math.clamp(
			0.8 * transit * transit + floor2 * high2 + 0.7 * floor3 * high3 + 0.8 * floor4 * high4,
			0,
			1
		),
	}
end

local function makeSound(name: string, spec, parent: Instance): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = spec.id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = parent
	return sound
end

local function addSpot(kind: string, holder: Instance, at: Vector3)
	if spotSeen[holder] then
		return
	end
	spotSeen[holder] = true
	local spec = Cfg.Spots[kind]
	local attachment = Instance.new("Attachment")
	attachment.Name = "Ambience" .. kind
	local part = if holder:IsA("BasePart") then holder else holder:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return
	end
	attachment.Parent = part
	attachment.WorldPosition = at
	local sound = makeSound(kind, spec, attachment)
	sound.Volume = spec.volume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = spec.min
	sound.RollOffMaxDistance = spec.max
	-- Start each loop somewhere different so two waterfalls don't phase.
	sound.TimePosition = math.random() * 20
	table.insert(spots, { sound = sound, at = at, max = spec.max })
end

local function consider(instance: Instance)
	local name = instance.Name
	if
		name == "Waterfall"
		and instance:IsA("BasePart")
		and instance.Parent
		and instance.Parent.Name == "Waterfalls"
	then
		addSpot("Waterfall", instance, instance.Position)
	elseif name == "Hill_Fountain_A_Water_Glass" and instance:IsA("BasePart") then
		addSpot("Fountain", instance, instance.Position)
	elseif
		(name == "Hill_BellTower_Belfry_Bell_Copper" or name == "Hill_ClockTower_Belfry_Bell_Copper")
		and instance:IsA("BasePart")
	then
		addSpot("Chimes", instance, instance.Position)
	end
end

local function listener(): Vector3
	local player = Players.LocalPlayer
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.Focus.Position else Vector3.zero
end

function AmbientSound.start()
	group = Instance.new("SoundGroup")
	group.Name = "Ambience"
	group.Volume = Cfg.Volume
	group.Parent = SoundService

	for name, spec in Cfg.Beds do
		local sound = makeSound(name, spec, SoundService)
		sound.TimePosition = math.random() * 10
		sound:Play()
		beds[name] = { sound = sound, volume = spec.volume, zone = spec.zone }
	end

	task.spawn(function()
		for i, instance in Workspace:GetDescendants() do
			consider(instance)
			if i % 4000 == 0 then
				task.wait()
			end
		end
	end)
	Workspace.DescendantAdded:Connect(consider)

	-- Spots play only within earshot (keeps phones' sound channels free).
	task.spawn(function()
		while true do
			local pos = listener()
			for _, spot in spots do
				local near = (spot.at - pos).Magnitude < spot.max + 20 and spot.sound:IsDescendantOf(Workspace)
				if near and not spot.sound.IsPlaying then
					spot.sound:Play()
				elseif not near and spot.sound.IsPlaying then
					spot.sound:Stop()
				end
			end
			task.wait(AmbienceConfig.CullEvery)
		end
	end)

	local weights = AmbientSound.weights(listener())
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock >= 0.2 then
			clock = 0
			weights = AmbientSound.weights(listener())
		end
		local step = math.clamp(Cfg.Fade * dt * 2, 0, 1)
		for _, bed in beds do
			local target = bed.volume * (weights[bed.zone] or 0)
			local sound = bed.sound
			sound.Volume += (target - sound.Volume) * step
		end
	end)
end

return AmbientSound
