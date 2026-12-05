-- Server entry point. Runs once when the server starts.

local Services = script.Parent.Services

local CarryService = require(Services.CarryService)
local PlotService = require(Services.PlotService)

PlotService.start()
CarryService.start()

print("[Bounce] server started")
