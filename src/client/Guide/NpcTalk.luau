--[[
	NpcTalk: talking to the NPCs, in the hub and on the floors (GuideConfig.Npcs). Client only.

	- Each NPC in Workspace.NPCShowcase gets a "Talk" prompt. If the player's Climb Log step is that
	  NPC's, it says how to do it; otherwise it says its next bit of chat.
	- Some have a second prompt that opens the menu they look after (`opens`).
	- A gold "!" floats over the NPC whose step you're on until you've talked to it about it.
	- An NPC says hello by itself the first time the player walks by, unless someone is already
	  talking: the hub's only while the player is still in a guided chapter, the floors' (`greets`)
	  once every visit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GuideConfig = require(ReplicatedStorage.Shared.GuideConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local CritterIndex = require(script.Parent.Parent.Ui.CritterIndex)
local CritterMenu = require(script.Parent.Parent.Ui.CritterMenu)
local NpcDialogue = require(script.Parent.Parent.Ui.NpcDialogue)
local QuestHud = require(script.Parent.Parent.Ui.QuestHud)
local UiKit = require(script.Parent.Parent.Ui.UiKit)

local NpcTalk = {}

local PROMPT_STEP = 78 -- from Talk down to the second prompt, pixels
local SHORT_DROP, SHORT_SIDE = 50, 112 -- on a short screen: how far down, and to each side

local player = Players.LocalPlayer
local main: any = nil -- the Climb Log part of the quest state
local folder: Folder

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local MENUS: { [string]: () -> () } = {
	climbLog = function()
		QuestHud.open("main")
	end,
	daily = function()
		QuestHud.open("daily")
	end,
	index = function()
		CritterIndex.open()
	end,
	critters = function()
		CritterMenu.setOpen(true)
	end,
}

local function addPrompt(anchor: BasePart, npc: GuideConfig.Npc, action: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = npc.name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = GuideConfig.TalkRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	return prompt
end

-- Where the prompts sit on the screen, in pixels from the NPC's chest (up is positive). The second one
-- goes under Talk. On a phone held sideways the quest card would cover Talk and the pop-up card
-- the second one, so they go side by side between the two.
local function placePrompts(talk: ProximityPrompt, second: ProximityPrompt?)
	UiKit.onViewport(function(view: Vector2)
		local short = view.Y < 500
		local down = if short then -SHORT_DROP else 0
		talk.UIOffset = Vector2.new(if short and second then -SHORT_SIDE else 0, down)
		if second then
			second.UIOffset = if short then Vector2.new(SHORT_SIDE, down) else Vector2.new(0, -PROMPT_STEP)
		end
	end)
end

-- A gold "!" over the name of the NPC whose step you're on, until you've talked to it.
local function addMark(anchor: BasePart): BillboardGui
	local mark = Instance.new("BillboardGui")
	mark.Name = "StepMark"
	mark.Size = UDim2.fromScale(1.6, 1.9)
	mark.StudsOffsetWorldSpace = Vector3.new(0, 6.6, 0)
	mark.MaxDistance = 160
	mark.LightInfluence = 0
	mark.Enabled = false
	local label = UiKit.text({
		Text = "!",
		FontFace = UiKit.TITLE,
		TextColor3 = GuideConfig.Trail.Color,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = mark,
	})
	UiKit.stroke(label, 3, UiKit.WHITE).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual -- round the letter
	mark.Parent = anchor
	return mark
end

local function setup(modelName: string, npc: GuideConfig.Npc)
	local showcase = Workspace:WaitForChild("NPCShowcase")
	-- Its parts stream in when the player gets near: floor 3's NPC may take an hour.
	local root: Instance? = nil
	local waited = 0
	while not root do
		local model = showcase:FindFirstChild(modelName)
		root = model and model:FindFirstChild("RootPart")
		if not root then
			task.wait(1)
			waited += 1
			if waited == 60 and not model then
				warn("[NpcTalk] no NPC called " .. modelName)
			end
		end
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
	anchor.Position = (root :: BasePart).Position + Vector3.new(0, 2.5, 0)
	local prompt = addPrompt(anchor, npc, "Talk")
	local opens = npc.opens
	if opens then
		local second = addPrompt(anchor, npc, opens.label)
		second.KeyboardKeyCode = Enum.KeyCode.F
		second.GamepadKeyCode = Enum.KeyCode.ButtonY
		second.Triggered:Connect(MENUS[opens.menu])
		placePrompts(prompt, second)
	else
		placePrompts(prompt, nil)
	end
	local mark = addMark(anchor)
	anchor.Parent = folder

	local nextChat = 1
	local greeted = false
	local talkedAbout: string? = nil -- the step it has already explained
	prompt.Triggered:Connect(function()
		greeted = true
		local lines = if main and not main.finished and main.giver == npc.name then GuideConfig.Steps[main.id] else nil
		if lines then
			talkedAbout = main.id
		else
			lines = { npc.chat[nextChat] }
			nextChat = nextChat % #npc.chat + 1
		end
		NpcDialogue.say(npc.name, lines, { clear = true })
	end)

	while true do
		task.wait(0.4)
		mark.Enabled = main ~= nil and not main.finished and main.giver == npc.name and talkedAbout ~= main.id
		local at = rootPosition()
		if
			npc.hello
			and not greeted
			and at
			and main
			and (npc.greets or (not main.finished and GuideConfig.isGuided(main.chapter) and SettingsConfig.isOn(
				player,
				"GuideArrows"
			)))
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
