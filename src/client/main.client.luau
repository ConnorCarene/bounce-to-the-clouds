-- Client entry point. Runs once per player in StarterPlayerScripts.

local JumpAssist = require(script.Parent.Movement.JumpAssist)
local SkyFlight = require(script.Parent.Movement.SkyFlight)
local Sprint = require(script.Parent.Movement.Sprint)
local Toast = require(script.Parent.Ui.Toast)
local TeleportButtons = require(script.Parent.Ui.TeleportButtons)
local CritterMenu = require(script.Parent.Ui.CritterMenu)
local CritterIndex = require(script.Parent.Ui.CritterIndex)
local CritterMotion = require(script.Parent.Critters.CritterMotion)
local CloudDisguise = require(script.Parent.Critters.CloudDisguise)
local CatchReveal = require(script.Parent.Critters.CatchReveal)
local PuffPreview = require(script.Parent.Dev.PuffPreview)
local SkyPreview = require(script.Parent.Dev.SkyPreview)
local SkyThemes = require(script.Parent.Visuals.SkyThemes)

JumpAssist.start()
SkyThemes.start()
task.spawn(Sprint.start)
task.spawn(Toast.start)
task.spawn(TeleportButtons.start)
task.spawn(CritterMenu.start)
task.spawn(CritterIndex.start)
task.spawn(SkyFlight.start)
if game:GetService("RunService"):IsStudio() then
	task.spawn(PuffPreview.start)
	task.spawn(SkyPreview.start)
end
CritterMotion.start()
CloudDisguise.start()
task.spawn(CatchReveal.start)

print("[Bounce] client started")
