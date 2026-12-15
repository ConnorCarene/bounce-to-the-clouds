--[[
	Spinners: turns scenery that's tagged Spin (the windmill's blades on the Windmill Spur island),
	on each player's device so it costs the server nothing. A Spin model turns about its pivot's
	look axis (its front) at its SpinSpeed attribute, degrees a second. A Swing model (the Sky Swing)
	swings to and fro about its pivot's right axis: SwingAngle degrees each way, SwingPeriod seconds.
	A Sway model (layer 2's scenery kites, string and all) bobs gently about its pivot (the string's
	tether): two slow sines, SwayAngle degrees, phase from SwayPhase. Cheap on phones: updated 20
	times a second, and only within SwayRange studs of the camera. In Studio the update's cost is
	kept in the LocalPlayer attribute KiteSwayMs (a running average, milliseconds).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SWAY_RATE = 1 / 20
local SWAY_RANGE = 450

local Spinners = {}

function Spinners.start()
	local spinning: { [Model]: CFrame } = {}
	local function add(instance: Instance)
		if instance:IsA("Model") then
			spinning[instance] = instance:GetPivot()
		end
	end
	for _, instance in CollectionService:GetTagged("Spin") do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal("Spin"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Spin"):Connect(function(instance)
		spinning[instance :: Model] = nil
	end)
	local swinging: { [Model]: CFrame } = {}
	local function addSwing(instance: Instance)
		if instance:IsA("Model") then
			swinging[instance] = instance:GetPivot()
		end
	end
	for _, instance in CollectionService:GetTagged("Swing") do
		addSwing(instance)
	end
	CollectionService:GetInstanceAddedSignal("Swing"):Connect(addSwing)
	CollectionService:GetInstanceRemovedSignal("Swing"):Connect(function(instance)
		swinging[instance :: Model] = nil
	end)
	local swaying: { [Model]: CFrame } = {}
	local function addSway(instance: Instance)
		if instance:IsA("Model") then
			swaying[instance] = instance:GetPivot()
		end
	end
	for _, instance in CollectionService:GetTagged("Sway") do
		addSway(instance)
	end
	CollectionService:GetInstanceAddedSignal("Sway"):Connect(addSway)
	CollectionService:GetInstanceRemovedSignal("Sway"):Connect(function(instance)
		swaying[instance :: Model] = nil
	end)
	local swayClock, swayCost = 0, 0
	local studio = RunService:IsStudio()
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		angle += dt
		swayClock += dt
		if swayClock >= SWAY_RATE then
			swayClock = 0
			local t0 = os.clock()
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			for model, base in swaying do
				if model.Parent and (base.Position - eye).Magnitude < SWAY_RANGE then
					local a = math.rad(model:GetAttribute("SwayAngle") or 3)
					local phase = model:GetAttribute("SwayPhase") or 0
					model:PivotTo(
						base
							* CFrame.Angles(
								a * math.sin(angle * 0.9 + phase),
								0,
								a * 0.7 * math.sin(angle * 0.6 + phase * 1.7)
							)
					)
				end
			end
			if studio then
				swayCost = swayCost * 0.95 + (os.clock() - t0) * 1000 * 0.05
				local player = Players.LocalPlayer
				if player then
					player:SetAttribute("KiteSwayMs", swayCost)
				end
			end
		end
		for model, base in swinging do
			if model.Parent then
				local amplitude = math.rad(model:GetAttribute("SwingAngle") or 30)
				local period = model:GetAttribute("SwingPeriod") or 4
				model:PivotTo(base * CFrame.Angles(amplitude * math.sin(angle * 2 * math.pi / period), 0, 0))
			end
		end
		for model, base in spinning do
			if model.Parent then
				local speed = math.rad(model:GetAttribute("SpinSpeed") or 20)
				model:PivotTo(base * CFrame.Angles(0, 0, angle * speed))
			end
		end
	end)
end

return Spinners
