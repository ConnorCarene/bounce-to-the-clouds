-- Server entry point. Runs once when the server starts.

local Services = script.Parent.Services

local CarryService = require(Services.CarryService)
local CheckpointService = require(Services.CheckpointService)
local CritterInventory = require(Services.CritterInventory)
local PenService = require(Services.PenService)
local PlotService = require(Services.PlotService)
local PlotTeleportService = require(Services.PlotTeleportService)
local SkySpringService = require(Services.SkySpringService)
local StrayService = require(Services.StrayService)

PlotService.start()
CritterInventory.start()
CarryService.start()
PenService.start(game:GetService("ReplicatedStorage"):WaitForChild("Remotes"))
SkySpringService.start()
PlotTeleportService.start()
CheckpointService.start()
StrayService.start()

print("[Bounce] server started")
