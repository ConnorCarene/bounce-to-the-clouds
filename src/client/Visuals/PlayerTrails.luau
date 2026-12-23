--[[
	PlayerTrails: cuts everyone's shop trails (tagged PlayerTrail, made by ShopService) at a teleport,
	so Plot and Spawn don't draw a line across the sky. A Sky Spring launch is fast too, so only a
	jump no launch could make in one frame counts.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local PlayerTrails = {}

local JUMP = 60 -- studs in one frame...
local SPEED = 4000 -- ...and at least this many studs a second

function PlayerTrails.start()
	local last: { [Trail]: Vector3 } = {}
	CollectionService:GetInstanceRemovedSignal("PlayerTrail"):Connect(function(instance)
		last[instance :: Trail] = nil
	end)
	RunService.PreRender:Connect(function(dt)
		for _, trail in CollectionService:GetTagged("PlayerTrail") do
			local at = trail:IsA("Trail") and trail.Attachment0
			if at then
				local now = at.WorldPosition
				local before = last[trail]
				last[trail] = now
				if before then
					local moved = (now - before).Magnitude
					if moved > JUMP and moved / math.max(dt, 1e-3) > SPEED then
						trail:Clear()
					end
				end
			end
		end
	end)
end

return PlayerTrails
