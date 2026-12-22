--[[
	PrismBridges: layer 3's bridges of light (tag PrismBridge, attribute Phase "A" or "B";
	Config.PrismBridge). Each is solid part of the time. Its state comes from the server's clock, so
	every player sees the same bridge, and each player's own device makes it solid or not (the
	character's physics is the client's).

	  solid      bright, standing on it works
	  warning    the last `Warn` seconds: it flickers faster and faster
	  gone       a faint outline of where it will be, brightening just before it's back
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cfg = require(ReplicatedStorage.Shared.Config).PrismBridge

local PrismBridges = {}

local SOLID, FAINT = 0.15, 0.86
local RETURN = 0.6 -- brightens this long before it's back, seconds

-- Whether a bridge of `phase` is solid at server time `now`, and its transparency.
function PrismBridges.state(phase: string, now: number): (boolean, number)
	local t = (now + (if phase == "B" then Cfg.Period / 2 else 0)) % Cfg.Period
	if t < Cfg.OnFor - Cfg.Warn then
		return true, SOLID
	elseif t < Cfg.OnFor then
		local u = (t - (Cfg.OnFor - Cfg.Warn)) / Cfg.Warn
		-- Three blinks, each deeper than the one before.
		return true, SOLID + (0.25 + 0.3 * u) * (0.5 - 0.5 * math.cos(u * 3 * 2 * math.pi))
	end
	local left = Cfg.Period - t
	return false, if left < RETURN then FAINT - 0.35 * (1 - left / RETURN) else FAINT
end

function PrismBridges.start()
	RunService.PreSimulation:Connect(function()
		local now = Workspace:GetServerTimeNow()
		local solidA, seeA = PrismBridges.state("A", now)
		local solidB, seeB = PrismBridges.state("B", now)
		for _, part in CollectionService:GetTagged("PrismBridge") do
			if part:IsA("BasePart") then
				local b = part:GetAttribute("Phase") == "B"
				part.CanCollide = if b then solidB else solidA
				part.Transparency = if b then seeB else seeA
			end
		end
	end)
end

return PrismBridges
