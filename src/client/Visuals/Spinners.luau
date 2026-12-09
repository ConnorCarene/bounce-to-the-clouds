--[[
	Spinners: turns scenery that's tagged Spin (the windmill's blades on the Windmill Spur island),
	on each player's device so it costs the server nothing. A Spin model turns about its pivot's
	look axis (its front) at its SpinSpeed attribute, degrees a second.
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
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		angle += dt
		for model, base in spinning do
			if model.Parent then
				local speed = math.rad(model:GetAttribute("SpinSpeed") or 20)
				model:PivotTo(base * CFrame.Angles(0, 0, angle * speed))
			end
		end
	end)
end

return Spinners
