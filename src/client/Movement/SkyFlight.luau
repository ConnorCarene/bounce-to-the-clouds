--[[
	SkyFlight: plays the Sky Spring launches and Home Cloud rides the server sends
	(SkySpringService).

	Why a scripted flight and not a physics jump: reaching layer 2 means rising ~1,000 studs. A
	ballistic jump that high needs a take-off speed of ~630 studs/s at Roblox gravity, and it's
	over in ~3 s with most of it a blur. It also can't be shaped (rise beside the ledge, then settle
	onto it) or capped. Instead the client moves the character along a fixed curve for `duration`
	seconds, setting the root's CFrame and velocity every physics step with the humanoid in the
	Physics state (so the character controller doesn't fight it). The player's own device owns
	their character, so this replicates normally. The server checks the result
	(SkySpringService), so a modified client gains nothing.

	The launch curve: the root rises to `peak` by 70% of the flight (fast first, slowing near the
	top), then eases down to the target and slows to a soft touchdown. Low down it leans sideways into the
	layer's column of open sky (Config.SkySpring.Columns), so its pad can stand anywhere on the plaza.
	It moves over to the target between 50% and 95%, when the
	character is already up near the peak, so it rises beside the landing ledge and comes down onto
	it from above instead of hitting it from below. A Home Cloud ride moves out sideways first (clear
	of the layer's catch clouds) and then descends. A "return" ride (from a layer's return cloud)
	glides under the layer to beside its landing ledge, rises past it, then settles onto it.

	While the server prepares a launch (streaming in the destination), and whenever gameplay is
	paused for streaming, a "Launching..." overlay shows.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local SkyFlight = {}

local player = Players.LocalPlayer
local State = Enum.HumanoidStateType

-- Studio tests can replace the end of a flight (e.g. to fake an arrival somewhere else). Called
-- with the root part after the flight; it may move the character before the arrival is reported.
SkyFlight.testArrivalHook = nil :: ((BasePart) -> ())?

local overlay: TextLabel
local preparing = false
local flying = false

local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Position along a flight at t in [0, 1].
function SkyFlight.positionAt(data, t: number): Vector3
	local start, target = data.start, data.target
	if data.kind == "ride" then
		-- Out sideways first (clear of the layer's catch clouds below it), then down.
		local h = smoothstep(t / 0.35)
		local y = start.Y + (target.Y - start.Y) * smoothstep((t - 0.15) / 0.85)
		local flat = Vector3.new(start.X, 0, start.Z):Lerp(Vector3.new(target.X, 0, target.Z), h)
		return Vector3.new(flat.X, y, flat.Z)
	elseif data.kind == "return" or data.kind == "lift" then
		-- From the return cloud under a layer: glide level to beside the landing ledge, rise past
		-- its edge to above it, then move over onto it and settle. The Summit's lift cloud flies
		-- the same way up to the rest pad.
		local approach = data.approach or target
		if t <= 0.4 then
			local u = smoothstep(t / 0.4)
			local flat = Vector3.new(start.X, 0, start.Z):Lerp(Vector3.new(approach.X, 0, approach.Z), u)
			return Vector3.new(flat.X, start.Y, flat.Z)
		elseif t <= 0.8 then
			local u = smoothstep((t - 0.4) / 0.4)
			return Vector3.new(approach.X, start.Y + (data.peak - start.Y) * u, approach.Z)
		end
		local u = smoothstep((t - 0.8) / 0.2)
		local flat = Vector3.new(approach.X, 0, approach.Z):Lerp(Vector3.new(target.X, 0, target.Z), u)
		return Vector3.new(flat.X, data.peak + (target.Y - data.peak) * u, flat.Z)
	end
	local y
	if t <= 0.7 then
		local u = t / 0.7
		y = start.Y + (data.peak - start.Y) * (1 - (1 - u) * (1 - u))
	else
		-- Eased at both ends: it tips over the peak gently and slows to a soft touchdown.
		y = data.peak + (target.Y - data.peak) * smoothstep((t - 0.7) / 0.3)
	end
	-- Low down it leans over into the layer's column of open sky, so the floors above the pad are
	-- never in the way.
	local column = data.column or start
	local lean = smoothstep((y - start.Y) / Config.SkySpring.LeanHeight)
	local rising = Vector3.new(start.X, 0, start.Z):Lerp(Vector3.new(column.X, 0, column.Z), lean)
	local h = smoothstep((t - 0.5) / 0.45)
	local flat = rising:Lerp(Vector3.new(target.X, 0, target.Z), h)
	return Vector3.new(flat.X, y, flat.Z)
end

local function updateOverlay()
	overlay.Visible = preparing or player.GameplayPaused
end

local function play(data, remote: RemoteEvent)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	flying = true
	humanoid:ChangeState(State.Physics)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = -Vector3.zAxis
	end
	look = look.Unit
	-- Flight time advances with the simulation, so a streaming pause holds the flight where it is
	-- instead of making it jump ahead.
	local elapsed = 0
	local previous = data.start
	while flying do
		local dt = RunService.PreSimulation:Wait()
		if not flying then
			break -- cancelled (or a teleport) while waiting: don't write one more frame over it
		end
		elapsed += dt
		local t = math.min(elapsed / data.duration, 1)
		local position = SkyFlight.positionAt(data, t)
		root.CFrame = CFrame.lookAt(position, position + look)
		root.AssemblyLinearVelocity = (position - previous) / math.max(dt, 1 / 240)
		previous = position
		if t >= 1 then
			break
		end
	end
	if not flying then
		return -- cancelled by the server
	end
	flying = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(data.target, data.target + look)
	humanoid:ChangeState(State.Freefall)
	if SkyFlight.testArrivalHook then
		SkyFlight.testArrivalHook(root)
	end
	remote:FireServer("arrived")
end

function SkyFlight.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "LaunchOverlay"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	overlay = Instance.new("TextLabel")
	overlay.Name = "Launching"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(120, 170, 230)
	overlay.BackgroundTransparency = 0.35
	overlay.Text = "Launching…"
	overlay.TextScaled = false
	overlay.TextSize = 42
	overlay.Font = Enum.Font.GothamBlack
	overlay.TextColor3 = Color3.new(1, 1, 1)
	overlay.Visible = false
	overlay.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	player:GetPropertyChangedSignal("GameplayPaused"):Connect(updateOverlay)

	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SkySpring") :: RemoteEvent
	remote.OnClientEvent:Connect(function(message, data)
		if message == "prepare" then
			preparing = true
			updateOverlay()
		elseif message == "fly" then
			preparing = false
			updateOverlay()
			flying = false -- end any flight in progress; the new one replaces it
			task.spawn(play, data, remote)
		elseif message == "cancel" then
			preparing = false
			flying = false
			updateOverlay()
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid:GetState() == State.Physics then
				humanoid:ChangeState(State.Freefall)
			end
		elseif message == "place" then
			-- A server teleport (Plot or Spawn button). Moved here as well, so this device's copy
			-- of the character can't carry on from where a cancelled ride left it.
			flying = false
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if character and root and data and typeof(data.target) == "CFrame" then
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(data.target)
			end
		end
	end)
end

return SkyFlight
