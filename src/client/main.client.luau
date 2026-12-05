-- Client entry point. Runs once per player in StarterPlayerScripts.

local JumpAssist = require(script.Parent.Movement.JumpAssist)

JumpAssist.start()

print("[Bounce] client started")
