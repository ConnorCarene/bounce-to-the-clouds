--[[
	WindLanes: layer 4's gusts (tag WindLane: an invisible box that blows along its LookVector;
	attributes Push, studs/s, and Offset, seconds; Config.Gusts). The beat comes from the server's
	clock, so everyone sees the same gust, and each player's own device pushes its own character.

	  warning  pale streaks start to run through the lane
	  blowing  they run thick and fast, the wind sounds, and it pushes you along
	  calm     go

	You can always walk against it (a walk is 16 studs/s). Something solid just upwind of you, like a
	crate, keeps it off, and it never pushes you into a wall.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Bouncers = require(script.Parent.Bouncers)
local Cfg = require(ReplicatedStorage.Shared.Config).Gusts

local WindLanes = {}

local STREAKS_WITHIN = 260 -- studs from the camera
local WALL = 2.2 -- how near a wall downwind stops the push, studs

local streaks: { [BasePart]: ParticleEmitter } = {}

-- How hard a lane blows at server time `now`: 0 to 1, and whether streaks show (the warning too).
function WindLanes.state(offset: number, now: number): (number, boolean)
	local t = (now + offset) % Cfg.Period - Cfg.Warn
	if t < 0 then
		return 0, true
	elseif t < Cfg.Blow then
		return math.clamp(math.min(t, Cfg.Blow - t) / Cfg.Ease, 0, 1), true
	end
	return 0, false
end

-- Streaks blown the length of the lane, from its upwind side.
local function makeStreaks(lane: BasePart): ParticleEmitter
	local size = lane.Size
	local source = Instance.new("Part")
	source.Name = "WindSource"
	source.Anchored = true
	source.CanCollide = false
	source.CanQuery = false
	source.CanTouch = false
	source.Transparency = 1
	source.Size = Vector3.new(size.X, size.Y * 0.7, 1)
	source.CFrame = lane.CFrame * CFrame.new(0, 0, size.Z / 2 + 3)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Streaks"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.EmissionDirection = Enum.NormalId.Front
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.SpreadAngle = Vector2.new(2, 2)
	e.Speed = NumberRange.new(30, 38)
	e.Lifetime = NumberRange.new((size.Z + 8) / 34)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.7),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	e.Squash = NumberSequence.new(3)
	e.Transparency = NumberSequence.new(0.25, 0.7)
	e.Color = ColorSequence.new(Color3.fromRGB(236, 252, 248))
	e.LightInfluence = 0
	e.LightEmission = 0.3
	e.Rate = 0
	e.Parent = source
	source.Parent = lane
	return e
end

-- Whether something solid is within `reach` of `from` along `dir`.
local function blocked(from: Vector3, dir: Vector3, reach: number, params: RaycastParams): boolean
	return Workspace:Raycast(from, dir * reach, params) ~= nil
end

function WindLanes.start()
	local player = Players.LocalPlayer
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true

	local sound = Instance.new("Sound")
	sound.Name = "Gust"
	sound.SoundId = Cfg.Sound.Id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = SoundService:FindFirstChild("Ambience") :: SoundGroup?
	sound.Parent = SoundService

	CollectionService:GetInstanceRemovedSignal("WindLane"):Connect(function(lane)
		streaks[lane :: BasePart] = nil
	end)

	RunService.PreSimulation:Connect(function(dt)
		local lanes = CollectionService:GetTagged("WindLane")
		if #lanes == 0 then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local loud = 0
		for _, lane in lanes do
			if not lane:IsA("BasePart") then
				continue
			end
			local blow, showing = WindLanes.state(lane:GetAttribute("Offset") or 0, now)
			local distance = (lane.Position - eye).Magnitude
			local near = distance < STREAKS_WITHIN
			if near and not streaks[lane] then
				streaks[lane] = makeStreaks(lane)
			end
			local e = streaks[lane]
			if e then
				e.Rate = if not near or not showing then 0 elseif blow > 0 then 26 else 7
			end
			loud = math.max(loud, blow * math.clamp(1 - distance / Cfg.Sound.Range, 0, 1))

			if blow > 0 and root and not root.Anchored and not Bouncers.hopping() then
				local at = lane.CFrame:PointToObjectSpace(root.Position)
				local half = lane.Size / 2
				if math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z then
					local dir = lane.CFrame.LookVector
					params.FilterDescendantsInstances = { character :: Instance }
					if
						not blocked(root.Position, -dir, Cfg.Shelter, params)
						and not blocked(root.Position, dir, WALL, params)
					then
						root.CFrame += dir * ((lane:GetAttribute("Push") or 8) * blow * dt)
					end
				end
			end
		end
		sound.Volume += (loud * Cfg.Sound.Volume - sound.Volume) * math.min(dt * 6, 1)
		if sound.Volume > 0.01 and not sound.IsPlaying then
			sound:Play()
		elseif sound.Volume <= 0.01 and sound.IsPlaying and loud == 0 then
			sound:Stop()
		end
	end)
end

return WindLanes
