--[[
	QuestEvents: the few moments QuestService can't read from saved data or attributes, fired by
	the services where they happen. It requires nothing, so any service can fire it without a
	require loop.

	  QuestEvents.fire(player, "catch", { layer = 2, zone = "Spur", stray = false })  CarryService
	  QuestEvents.fire(player, "perfect", {})                                           TrainingService
	  QuestEvents.fire(player, "launchTry", { layer = 2 })                              SkySpringService

	Banking a critter comes from CritterInventory.Added instead.
]]

local QuestEvents = {}

local event = Instance.new("BindableEvent")

-- Fires (player, kind, info).
QuestEvents.Fired = event.Event

function QuestEvents.fire(player: Player, kind: string, info: { [string]: any }?)
	event:Fire(player, kind, info or {})
end

return QuestEvents
