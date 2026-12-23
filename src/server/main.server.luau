-- Server entry point. Runs once when the server starts.

local Services = script.Parent.Services

local AbilityService = require(Services.AbilityService)
local CarryService = require(Services.CarryService)
local CheckpointService = require(Services.CheckpointService)
local CloudEdgeService = require(Services.CloudEdgeService)
local CritterInventory = require(Services.CritterInventory)
local CritterModels = require(Services.CritterModels)
local EconomyService = require(Services.EconomyService)
local FeatherService = require(Services.FeatherService)
local IndexService = require(Services.IndexService)
local PenService = require(Services.PenService)
local PlayerData = require(Services.PlayerData)
local PlotService = require(Services.PlotService)
local PlotTeleportService = require(Services.PlotTeleportService)
local QuestService = require(Services.QuestService)
local SecretService = require(Services.SecretService)
local ShopService = require(Services.ShopService)
local SkyShowerService = require(Services.SkyShowerService)
local SkySpringService = require(Services.SkySpringService)
local SpawnTeleportService = require(Services.SpawnTeleportService)
local StrayService = require(Services.StrayService)
local SettingsService = require(Services.SettingsService)
local TrainingService = require(Services.TrainingService)

PlotService.start()
CritterInventory.start()
CarryService.start()
-- After CarryService (its HuntService shares Puff): every other species' model for the clients.
CritterModels.share()
PenService.start(game:GetService("ReplicatedStorage"):WaitForChild("Remotes"))
IndexService.start(game:GetService("ReplicatedStorage"):WaitForChild("Remotes"))
SkySpringService.start()
-- After CritterInventory: income reads the inventory, so it must have loaded first.
EconomyService.start()
AbilityService.start()
PlotTeleportService.start()
SpawnTeleportService.start()
CheckpointService.start()
CloudEdgeService.start()
StrayService.start()
-- After SkySpringService (Bounce) and EconomyService (Coins).
TrainingService.start()
SettingsService.start()
-- After EconomyService (rewards pay Coins) and CritterInventory (catch steps read the collection).
QuestService.start(game:GetService("ReplicatedStorage"):WaitForChild("Remotes"))
-- After QuestService (it pays Feathers).
FeatherService.start()
SecretService.start()
-- After EconomyService, PenService and QuestService (Feathers): a purchase uses all three.
ShopService.start(game:GetService("ReplicatedStorage"):WaitForChild("Remotes"))
SkyShowerService.start()
-- Last: every service has registered PlayerData.onLoaded by now, so none misses a player's load.
PlayerData.start()

print("[Bounce] server started")
