--[[
	NpcDialogue: a small pop-up at the bottom of the screen with an NPC's face, name and a short line.

	  NpcDialogue.say("Coach Boing", { "Line one", "Line two" })
	  NpcDialogue.say("Puff", lines, { clear = true })   -- drops whatever was showing or waiting
	  NpcDialogue.busy()                                  -- something is showing or waiting
	  NpcDialogue.talking()                               -- who is speaking, for NpcMotion

	It never stops the player: each line types itself out, stays long enough to read
	(GuideConfig.ReadBase) and moves on by itself. A tap finishes the line, then shows the next.
	The speaker makes a blip every few letters (NpcVoice). With reduced motion the whole line shows at
	once, and the voice still speaks it.
	It waits, hidden, while a catch reveal has the camera, while you train and while you fly.

	Speakers are the GuideConfig.Npcs (their model in Workspace.NPCShowcase makes the portrait) and
	Puff, the critter.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GuideConfig = require(ReplicatedStorage.Shared.GuideConfig)
local VoiceConfig = require(ReplicatedStorage.Shared.VoiceConfig)
local NpcVoice = require(script.Parent.Parent.Guide.NpcVoice)
local CritterView = require(script.Parent.CritterView)
local UiKit = require(script.Parent.UiKit)

local NpcDialogue = {}

type Item = { speaker: string, line: string, last: boolean }

local WIDTH, HEIGHT = 400, 92
local PORTRAIT = 72
local POP = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PUFF_COLOR = Color3.fromHex("2A80D2")

local player = Players.LocalPlayer
local queue: { Item } = {}
local current: Item? = nil
local shownFor = 0 -- seconds the current line has been up
local letters: { string } = {} -- the current line, letter by letter
local spoken = 0 -- how many of them have been said
local nextLetter = 0 -- when the next one comes, on shownFor's clock
local typed = false -- the whole line has been said
local typedAt = 0
local portraitOf: string? = nil

local holder: Frame
local scale: UIScale
local portrait: Frame
local nameLabel: TextLabel
local lineLabel: TextLabel
local more: Frame

local function npcOf(name: string): (string?, GuideConfig.Npc?)
	for model, npc in GuideConfig.Npcs do
		if npc.name == name then
			return model, npc
		end
	end
	return nil, nil
end

-- A head-and-shoulders picture of an NPC from its model in the world, or nil if it isn't loaded.
local function npcPicture(modelName: string, npc: GuideConfig.Npc): ViewportFrame?
	local showcase = Workspace:FindFirstChild("NPCShowcase")
	local source = showcase and showcase:FindFirstChild(modelName)
	if not source or not source:IsA("Model") or not source:FindFirstChildWhichIsA("BasePart", true) then
		return nil
	end
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			-- The copy may be taken in the middle of a blink: back to its resting face (NpcMotion).
			local resting = d:GetAttribute("RestTransparency")
			if resting then
				d.Transparency = resting
			end
		elseif d:IsA("LuaSourceContainer") or d:IsA("LayerCollector") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(200, 200, 210)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.4, -1, 0.6)
	model.Parent = view

	-- The camera aims at the eyes ("Eyes_Open", "Eyes_Wink"...): props, tails and raised arms pull the
	-- model's own middle away from its face. Without them, head height over the middle.
	local face: Vector3? = nil
	for _, d in model:GetDescendants() do
		if
			d:IsA("BasePart")
			and string.find(d.Name, "^Eyes_")
			and not string.find(d.Name, "Highlights")
			and d.Transparency < 1
		then
			face = d.Position
			break
		end
	end
	local box, size = source:GetBoundingBox()
	local target = face or box.Position + Vector3.new(0, size.Y * 0.28, 0)
	local shot = npc.portrait or { yaw = 20, span = 3.4, forward = 0 }
	local front = source:GetPivot().LookVector
	target += front * shot.forward
	local eye = target + CFrame.Angles(0, math.rad(shot.yaw), 0) * front * 9 + Vector3.new(0, 0.6, 0)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 2 * math.deg(math.atan(shot.span / 2 / 9))
	camera.CFrame = CFrame.lookAt(eye, target)
	camera.Parent = view
	view.CurrentCamera = camera
	return view
end

local function setPortrait(speaker: string)
	if portraitOf == speaker then
		return
	end
	portrait:ClearAllChildren()
	UiKit.corner(portrait)
	UiKit.stroke(portrait, 3, UiKit.WHITE)
	local modelName, npc = npcOf(speaker)
	local color = if npc then npc.color else PUFF_COLOR
	portrait.BackgroundColor3 = color:Lerp(UiKit.WHITE, 0.6)
	nameLabel.TextColor3 = color:Lerp(UiKit.INK, 0.25)
	local view: ViewportFrame? = nil
	if modelName and npc then
		view = npcPicture(modelName, npc)
	else
		local picture, model = CritterView.picture(speaker, nil, { fill = 1.1 })
		view = if model then picture else nil
	end
	if view then
		UiKit.corner(view)
		view.Parent = portrait
		portraitOf = speaker
	else
		-- Not loaded yet: its initial, and another try next time.
		UiKit.text({
			Text = string.sub(speaker, 1, 1),
			FontFace = UiKit.TITLE,
			TextSize = 34,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = portrait,
		})
		portraitOf = nil
	end
end

local function show(item: Item)
	current = item
	shownFor = 0
	table.clear(letters)
	for first, last in utf8.graphemes(item.line) do
		table.insert(letters, string.sub(item.line, first, last))
	end
	spoken = 0
	nextLetter = 0
	typed = false
	NpcVoice.newLine()
	setPortrait(item.speaker)
	nameLabel.Text = item.speaker
	lineLabel.Text = item.line
	lineLabel.MaxVisibleGraphemes = if UiKit.reducedMotion() then -1 else 0
	more.Visible = not item.last
end

local function finishLine()
	typed = true
	typedAt = shownFor
	lineLabel.MaxVisibleGraphemes = -1
end

-- Says the letters that are due by now, resting at the end of a sentence or after a comma.
local function speak(speaker: string)
	local voice = VoiceConfig.Voices[speaker]
	local gap = 1 / (GuideConfig.LettersPerSecond * (if voice then voice.pace else 1))
	while spoken < #letters and shownFor >= nextLetter do
		spoken += 1
		local letter = letters[spoken]
		NpcVoice.letter(speaker, letter)
		nextLetter += gap
		if letters[spoken + 1] == " " then
			if string.find(letter, "^[%.!%?]$") then
				nextLetter += GuideConfig.PauseLong
			elseif string.find(letter, "^[,:;]$") then
				nextLetter += GuideConfig.PauseShort
			end
		end
	end
	if spoken >= #letters then
		finishLine()
	elseif not UiKit.reducedMotion() then
		lineLabel.MaxVisibleGraphemes = spoken
	end
end

local function advance()
	local nextItem = table.remove(queue, 1)
	if nextItem then
		show(nextItem)
	else
		current = nil
	end
end

-- Something else has the screen: wait for it.
local function blocked(): boolean
	local camera = Workspace.CurrentCamera
	return player:GetAttribute("Training") == true
		or player:GetAttribute("InFlight") ~= nil
		or (camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable)
end

local function update(dt: number)
	if blocked() then
		holder.Visible = false
		return
	end
	if not current then
		advance()
	end
	local item = current
	if not item then
		holder.Visible = false
		return
	end
	if not holder.Visible then
		holder.Visible = true
		if not UiKit.reducedMotion() then
			local full = scale:GetAttribute("Fit") or 1
			scale.Scale = full * 0.8
			TweenService:Create(scale, POP, { Scale = full }):Play()
		end
	end
	shownFor += dt
	if not typed then
		speak(item.speaker)
	end
	local read = GuideConfig.ReadBase + GuideConfig.ReadPerLetter * #letters
	if typed and shownFor >= math.max(read, typedAt + GuideConfig.ReadAfter) then
		advance()
	end
end

function NpcDialogue.say(speaker: string, lines: { string }, opts: { clear: boolean? }?)
	if opts and opts.clear then
		table.clear(queue)
		current = nil
	end
	for i, line in lines do
		table.insert(queue, { speaker = speaker, line = line, last = i == #lines })
	end
end

-- Who is talking right now (its words are still appearing), or nil.
function NpcDialogue.talking(): string?
	return if current and not typed and holder.Visible then current.speaker else nil
end

function NpcDialogue.busy(): boolean
	return current ~= nil or #queue > 0
end

function NpcDialogue.clear()
	table.clear(queue)
	current = nil
end

-- Takes these lines back: the one showing, and any still waiting.
function NpcDialogue.drop(lines: { string })
	for i = #queue, 1, -1 do
		if table.find(lines, queue[i].line) then
			table.remove(queue, i)
		end
	end
	if current and table.find(lines, current.line) then
		current = nil
	end
end

function NpcDialogue.start()
	NpcVoice.start()
	-- Under the menus (6 and up), over the rest of the HUD.
	local gui = UiKit.screen("NpcDialogue", { DisplayOrder = 4 })
	local plate
	holder, plate = UiKit.plate({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Visible = false,
		Parent = gui,
	}, 20)
	scale = UiKit.make("UIScale", { Parent = holder })
	portrait = UiKit.make("Frame", {
		Name = "Portrait",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(PORTRAIT, PORTRAIT),
		BackgroundColor3 = UiKit.PILL,
		Parent = plate,
	})
	nameLabel = UiKit.text({
		Name = "Speaker",
		FontFace = UiKit.TITLE,
		TextSize = 17,
		Position = UDim2.fromOffset(PORTRAIT + 22, 9),
		Size = UDim2.new(1, -PORTRAIT - 50, 0, 20),
		Parent = plate,
	})
	lineLabel = UiKit.text({
		Name = "Line",
		TextSize = 16,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(PORTRAIT + 22, 31),
		Size = UDim2.new(1, -PORTRAIT - 36, 1, -36),
		Parent = plate,
	})
	more = UiKit.icon("chevronDown", 20, UiKit.SOFT, nil, {
		Name = "More",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Parent = plate,
	})
	local tap = UiKit.make("TextButton", {
		Name = "Tap",
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Parent = plate,
	})
	tap.Activated:Connect(function()
		if not current then
			return
		end
		if typed or lineLabel.MaxVisibleGraphemes == -1 then
			advance()
		else
			finishLine()
		end
	end)

	UiKit.onViewport(function(view: Vector2)
		-- Between the thumbstick and the jump button. A phone held upright has no room there, so the
		-- card goes above them.
		local upright = view.X < view.Y and view.X < 700
		local fit = math.min(UiKit.hudScale(view), view.X * 0.92 / WIDTH, if upright then 1 else view.X * 0.42 / WIDTH)
		fit = math.max(fit, 0.75)
		scale:SetAttribute("Fit", fit)
		scale.Scale = fit
		holder.Position = UDim2.new(0.5, 0, 1, if upright then -210 else -16)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	RunService.Heartbeat:Connect(update)
end

return NpcDialogue
