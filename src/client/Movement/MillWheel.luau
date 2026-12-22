--[[
	MillWheel: turns the Spur's mill wheel (tag MillWheel; GrayboxBuilder.buildWheel) on each player's
	device. Where it is comes from the server's clock, so everyone sees the same wheel.

	Its seats ride round level, with their floors `Radius` from the middle. A seat's floor is given its
	real velocity too: that's what makes a character standing on an anchored part ride along with it.
	The rest of the wheel (`Rim`, from ClimbDresser) just turns.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MillWheel = {}

local RANGE = 700 -- not turned further from the camera than this, studs

-- A seat's angle on the wheel at server time `now`, in radians (0 = level with the middle on the
-- frame's right, a quarter turn = the top). It falls, so seats rise on the left.
function MillWheel.angle(wheel: Model, seat: Instance, now: number): number
	local degrees = (seat:GetAttribute("Angle") or 0) - (wheel:GetAttribute("Speed") or 0) * now
	return math.rad(degrees % 360)
end

local function turn(wheel: Model, now: number)
	local frame = wheel:GetAttribute("Frame")
	if typeof(frame) ~= "CFrame" then
		return
	end
	local radius = wheel:GetAttribute("Radius") or 0
	local spin = math.rad(wheel:GetAttribute("Speed") or 0)
	for _, seat in wheel:GetChildren() do
		if seat.Name == "Rim" and seat:IsA("Model") then
			seat:PivotTo(frame * CFrame.Angles(0, 0, -(spin * now) % (2 * math.pi)))
		elseif seat:IsA("Model") and seat.PrimaryPart then
			local a = MillWheel.angle(wheel, seat, now)
			local c, s = math.cos(a), math.sin(a)
			seat:PivotTo(frame * CFrame.new(radius * c, radius * s - 0.5, 0))
			seat.PrimaryPart.AssemblyLinearVelocity =
				frame:VectorToWorldSpace(Vector3.new(radius * spin * s, -radius * spin * c, 0))
		end
	end
end

function MillWheel.start()
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		for _, wheel in CollectionService:GetTagged("MillWheel") do
			if wheel:IsA("Model") and wheel:IsDescendantOf(Workspace) then
				local frame = wheel:GetAttribute("Frame")
				if typeof(frame) == "CFrame" and (frame.Position - eye).Magnitude < RANGE then
					turn(wheel, Workspace:GetServerTimeNow())
				end
			end
		end
	end)
end

return MillWheel
