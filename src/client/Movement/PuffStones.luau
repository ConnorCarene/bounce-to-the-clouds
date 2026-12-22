--[[
	PuffStones: the Summit's pink clouds on floor 1 (tag PuffStone; Config.PuffStones). Stand on one and
	it holds for a moment, flickers, and gives way; a little later it's back. Each player's own device
	does it for them alone (the character's physics is the client's).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cfg = require(ReplicatedStorage.Shared.Config).PuffStones

local PuffStones = {}

local GONE = 0.88 -- how see-through it is while it's gone
local RETURN = 0.4 -- fades back in over this long, seconds

-- When each stone was first stood on. Off the list, it's whole.
local steppedAt: { [BasePart]: number } = {}

-- Whether a stone stepped on `t` seconds ago is solid, and how see-through. nil once it's whole again.
function PuffStones.state(t: number): (boolean?, number)
	if t < Cfg.Hold - Cfg.Warn then
		return true, 0
	elseif t < Cfg.Hold then
		local u = (t - (Cfg.Hold - Cfg.Warn)) / Cfg.Warn
		return true, (0.3 + 0.3 * u) * (0.5 - 0.5 * math.cos(u * 3 * 2 * math.pi))
	end
	local left = Cfg.Hold + Cfg.Back - t
	if left <= 0 then
		return nil, 0
	end
	return false, if left < RETURN then GONE * left / RETURN else GONE
end

local function show(stone: BasePart, solid: boolean, see: number)
	stone.CanCollide = solid
	stone.LocalTransparencyModifier = see
	for _, puff in stone:GetChildren() do
		if puff:IsA("BasePart") then
			puff.LocalTransparencyModifier = see
		end
	end
end

-- Makes a stone whole again (Studio tests).
function PuffStones.reset(stone: BasePart)
	steppedAt[stone] = nil
	show(stone, true, 0)
end

function PuffStones.start()
	local player = Players.LocalPlayer
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid then
			params.FilterDescendantsInstances = { character }
			local reach = humanoid.HipHeight + root.Size.Y / 2 + 0.6
			local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params)
			local stone = hit and hit.Instance
			if stone and CollectionService:HasTag(stone, "PuffStone") and not steppedAt[stone] then
				steppedAt[stone] = now
			end
		end
		for stone, at in steppedAt do
			local solid, see = PuffStones.state(now - at)
			show(stone, solid ~= false, see)
			if solid == nil or not stone.Parent then
				steppedAt[stone] = nil
			end
		end
	end)
end

return PuffStones
