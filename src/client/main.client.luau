-- Client entry point. Runs once per player in StarterPlayerScripts.

local JumpAssist = require(script.Parent.Movement.JumpAssist)
local SkyFlight = require(script.Parent.Movement.SkyFlight)
local Toast = require(script.Parent.Ui.Toast)
local CritterMotion = require(script.Parent.Critters.CritterMotion)
local CloudDisguise = require(script.Parent.Critters.CloudDisguise)
local CatchReveal = require(script.Parent.Critters.CatchReveal)
local PuffPreview = require(script.Parent.Dev.PuffPreview)

JumpAssist.start()
task.spawn(Toast.start)
task.spawn(SkyFlight.start)
if game:GetService("RunService"):IsStudio() then
	task.spawn(PuffPreview.start)
end
CritterMotion.start()
CloudDisguise.start()
task.spawn(CatchReveal.start)

print("[Bounce] client started")
