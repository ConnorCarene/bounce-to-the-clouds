-- Client entry point. Runs once per player in StarterPlayerScripts.

local JumpAssist = require(script.Parent.Movement.JumpAssist)
local SkyFlight = require(script.Parent.Movement.SkyFlight)
local Toast = require(script.Parent.Ui.Toast)

JumpAssist.start()
task.spawn(Toast.start)
task.spawn(SkyFlight.start)

print("[Bounce] client started")
