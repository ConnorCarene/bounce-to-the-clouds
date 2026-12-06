-- Server entry point. Runs once when the server starts.

local Services = script.Parent.Services

local CarryService = require(Services.CarryService)
local PlotService = require(Services.PlotService)
local PlotTeleportService = require(Services.PlotTeleportService)
local SkySpringService = require(Services.SkySpringService)

PlotService.start()
CarryService.start()
SkySpringService.start()
PlotTeleportService.start()

print("[Bounce] server started")
