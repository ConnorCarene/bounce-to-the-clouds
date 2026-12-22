--[[
	NpcTalk: talking to the hub's NPCs (GuideConfig.Npcs). Client only.

	- Each NPC in Workspace.NPCShowcase gets a "Talk" prompt. If the player's Climb Log step is that
	  NPC's, it says how to do it; otherwise it says its next bit of chat.
	- While the player is still in a guided chapter, an NPC says hello by itself the first time they
	  walk by, unless someone is already talking.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GuideConfig = require(ReplicatedStorage.Shared.GuideConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local NpcDialogue = require(script.Parent.Parent.Ui.NpcDialogue)
local QuestHud = require(script.Parent.Parent.Ui.QuestHud)

local NpcTalk = {}

local player = Players.LocalPlayer
local main: any = nil -- the Climb Log part of the quest state
local folder: Folder

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function setup(modelName: string, npc: GuideConfig.Npc)
	local showcase = Workspace:WaitForChild("NPCShowcase", 60)
	local model = showcase and showcase:WaitForChild(modelName, 60)
	if not model or not model:IsA("Model") then
		warn("[NpcTalk] no NPC called " .. modelName)
		return
	end
	-- Its parts may still be streaming in.
	while not model:FindFirstChildWhichIsA("BasePart", true) do
		task.wait(1)
	end

	-- The prompt hangs on a part of our own, so it doesn't matter how the model is built, or if it
	-- streams out and back in.
	local anchor = Instance.new("Part")
	anchor.Name = modelName
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = model:GetBoundingBox().Position
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Talk"
	prompt.ObjectText = npc.name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = GuideConfig.TalkRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	anchor.Parent = folder

	local nextChat = 1
	local greeted = false
	prompt.Triggered:Connect(function()
		greeted = true
		local lines = if main and not main.finished and main.giver == npc.name then GuideConfig.Steps[main.id] else nil
		if not lines then
			lines = { npc.chat[nextChat] }
			nextChat = nextChat % #npc.chat + 1
		end
		NpcDialogue.say(npc.name, lines, { clear = true })
	end)

	while not greeted and npc.hello do
		task.wait(0.4)
		local at = rootPosition()
		if
			at
			and main
			and not main.finished
			and GuideConfig.isGuided(main.chapter)
			and SettingsConfig.isOn(player, "GuideArrows")
			and (at - anchor.Position).Magnitude < GuideConfig.HelloRange
			and not NpcDialogue.busy()
		then
			greeted = true
			NpcDialogue.say(npc.name, { npc.hello })
		end
	end
end

function NpcTalk.start()
	folder = Instance.new("Folder")
	folder.Name = "NpcTalk"
	folder.Parent = Workspace
	QuestHud.onState(function(state)
		main = state.main
	end)
	for modelName, npc in GuideConfig.Npcs do
		task.spawn(setup, modelName, npc)
	end
end

return NpcTalk
