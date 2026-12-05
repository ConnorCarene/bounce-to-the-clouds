-- Rebuilds the graybox at the start of a Studio playtest when Config.Dev.Graybox is on (off by
-- default). Never runs in a live server. The normal way to build it is once in Edit mode from the
-- command bar: require(game.ServerScriptService.Server.Dev.GrayboxBuilder).build()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

if not (RunService:IsStudio() and Config.Dev.Graybox) then
	return
end

local GrayboxBuilder = require(script.Parent.GrayboxBuilder)

GrayboxBuilder.build()
local jumps, allSafe = GrayboxBuilder.audit()
for _, jump in jumps do
	print(
		string.format(
			"[Graybox] %s -> %s: gap %.1f, rise %+.1f, landing %.0f %s",
			jump.from,
			jump.to,
			jump.gap,
			jump.rise,
			jump.landing,
			if jump.safe then "ok" else "OUTSIDE SAFE BAND"
		)
	)
end
print("[Graybox] built; all jumps in the Safe band: " .. tostring(allSafe))
