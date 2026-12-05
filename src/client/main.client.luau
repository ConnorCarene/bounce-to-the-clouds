-- Client entry point. Runs once per player in StarterPlayerScripts.

local JumpAssist = require(script.Parent.Movement.JumpAssist)
local Toast = require(script.Parent.Ui.Toast)

JumpAssist.start()
task.spawn(Toast.start)

print("[Bounce] client started")
