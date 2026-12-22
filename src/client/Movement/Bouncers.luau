--[[
	Bouncers: the cloud lake's springy clouds and the Hill Slide (docs/sky-islands-layer1.md), on
	each player's own device (the character's physics is the client's).

	- A part tagged Bouncer tosses you when you land on it (checked with a short raycast under the
	  root every frame). With a HopTo attribute (a Vector3, the next cloud's top) it works out the
	  arc that lands you there from where you are, rising at HopUp studs/s, and holds you on that arc
	  until you land, so air control can't throw a hop off. With only HopUp (the Giant Cloud Mound's
	  trampoline) it's a straight bounce up and you steer as usual.
	  With SoftLand (the bounce clouds on the islands, src/server/Dev/Playground) you stop where you
	  land instead of skidding on, and a trail and a whoosh follow the hop.
	- A part tagged Slide pushes you down it, along its LookVector, at its SlideSpeed attribute while
	  you're on it. Off the end you keep some of that speed (Config.Bouncers.SlideExitKeep).

	The server doesn't need to know: the lanes, mound and slide sit inside route zones, and the
	plaza's wall has gaps where they come in (GrayboxBuilder, HubGround).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Bouncers = {}

-- The hop the local player is on, if any.
local hop: Hop? = nil

type Hop = { start: number, duration: number, velocity: Vector3, soft: boolean }

-- The trail behind a player on a bounce cloud's hop, made once per character.
local function trailOn(root: BasePart): Trail
	local found = root:FindFirstChild("HopTrail")
	if found and found:IsA("Trail") then
		return found
	end
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.9, 0)
	bottom.Position = Vector3.new(0, -0.9, 0)
	top.Parent = root
	bottom.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "HopTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.45
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 210, 255))
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.LightEmission = 0.4
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = root
	return trail
end

-- The arc from `from` (a root position) that brings the root down onto `target` (a cloud's top
-- middle, `standHeight` under where the root will be), rising at `up` studs/s. Returns the launch
-- velocity and the flight time.
function Bouncers.arc(
	from: Vector3,
	target: Vector3,
	up: number,
	standHeight: number,
	gravity: number
): (Vector3, number)
	local dy = target.Y + standHeight - from.Y
	-- Rising at `up` must at least reach the target's height.
	local minUp = if dy > 0 then math.sqrt(2 * gravity * dy) + 8 else 0
	up = math.max(up, minUp)
	local duration = (up + math.sqrt(math.max(up * up - 2 * gravity * dy, 0))) / gravity
	local flat = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	local across = flat / duration
	return Vector3.new(across.X, up, across.Z), duration
end

-- True while a bounce cloud is carrying the local player.
function Bouncers.hopping(): boolean
	return hop ~= nil
end

function Bouncers.start()
	local player = Players.LocalPlayer
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local lastToss = 0
	local sliding: Vector3? = nil
	local whoosh = Instance.new("Sound")
	whoosh.Name = "HopWhoosh"
	whoosh.SoundId = Config.Bouncers.HopSound.Id
	whoosh.Volume = Config.Bouncers.HopSound.Volume
	whoosh.PlaybackSpeed = Config.Bouncers.HopSound.Pitch
	whoosh.Parent = SoundService

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			hop = nil
			sliding = nil
			return
		end
		local now = os.clock()
		local gravity = Workspace.Gravity

		-- On a hop: hold the planned arc until it lands (or runs out).
		if hop then
			local t = now - hop.start
			if t > hop.duration + 0.15 or (t > 0.15 and humanoid.FloorMaterial ~= Enum.Material.Air) then
				if hop.soft then
					trailOn(root).Enabled = false
					root.AssemblyLinearVelocity = Vector3.new(0, math.min(root.AssemblyLinearVelocity.Y, 0), 0)
				end
				hop = nil
			else
				root.AssemblyLinearVelocity = Vector3.new(hop.velocity.X, hop.velocity.Y - gravity * t, hop.velocity.Z)
				return
			end
		end

		params.FilterDescendantsInstances = { character }
		local standHeight = humanoid.HipHeight + root.Size.Y / 2
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -(standHeight + 1.2), 0), params)
		local part = hit and hit.Instance

		if part and CollectionService:HasTag(part, "Slide") then
			local speed = part:GetAttribute("SlideSpeed") or 60
			local down = part.CFrame.LookVector
			sliding = down * speed
			root.AssemblyLinearVelocity = sliding
			return
		elseif sliding then
			-- Just off the slide: carry some of its speed onto the run-out.
			local keep = sliding * Config.Bouncers.SlideExitKeep
			root.AssemblyLinearVelocity = Vector3.new(keep.X, root.AssemblyLinearVelocity.Y, keep.Z)
			sliding = nil
		end

		if not part or not CollectionService:HasTag(part, "Bouncer") then
			return
		end
		if now - lastToss < Config.Bouncers.Cooldown or root.AssemblyLinearVelocity.Y > 5 then
			return
		end
		local up = part:GetAttribute("HopUp") or 80
		local target = part:GetAttribute("HopTo")
		lastToss = now
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		if typeof(target) == "Vector3" then
			local velocity, duration = Bouncers.arc(root.Position, target, up, standHeight, gravity)
			local soft = part:GetAttribute("SoftLand") == true
			hop = { start = now, duration = duration, velocity = velocity, soft = soft }
			if soft then
				trailOn(root).Enabled = true
				whoosh:Play()
			end
			root.AssemblyLinearVelocity = velocity
		else
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
		end
		player:SetAttribute("Hops", (player:GetAttribute("Hops") or 0) + 1)
	end)
end

return Bouncers
