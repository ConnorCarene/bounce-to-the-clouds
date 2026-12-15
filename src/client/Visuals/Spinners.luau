--[[
	Spinners: turns scenery that's tagged Spin (the windmill's blades on the Windmill Spur island),
	on each player's device so it costs the server nothing. A Spin model turns about its pivot's
	look axis (its front) at its SpinSpeed attribute, degrees a second. A Swing model (the Sky Swing)
	swings to and fro about its pivot's right axis: SwingAngle degrees each way, SwingPeriod seconds.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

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
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		angle += dt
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
