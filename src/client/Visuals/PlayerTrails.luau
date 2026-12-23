--[[
	PlayerTrails: cuts everyone's shop trails (tagged PlayerTrail, made by ShopService) at a teleport,
	so Plot and Spawn don't draw a line across the sky. A Sky Spring launch is fast too, but its body's
	velocity says so; a teleport moves the body much further than its velocity could, at any frame rate.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local PlayerTrails = {}

local JUMP = 40 -- studs in one frame...
local TIMES = 3 -- ...and at least this many times what its velocity explains

function PlayerTrails.start()
	local last: { [Trail]: Vector3 } = {}
	CollectionService:GetInstanceRemovedSignal("PlayerTrail"):Connect(function(instance)
		last[instance :: Trail] = nil
	end)
	RunService.PreRender:Connect(function(dt)
		for _, trail in CollectionService:GetTagged("PlayerTrail") do
			local at = trail:IsA("Trail") and trail.Attachment0
			local root = at and at.Parent
			if at and root and root:IsA("BasePart") then
				local now = at.WorldPosition
				local before = last[trail]
				last[trail] = now
				if before then
					local moved = (now - before).Magnitude
					if moved > JUMP and moved > TIMES * root.AssemblyLinearVelocity.Magnitude * dt then
						trail:Clear()
					end
				end
			end
		end
	end)
end

return PlayerTrails
