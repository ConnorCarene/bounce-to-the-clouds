--[[
	CatchReveal: the cloud bursts and the critter inside is revealed (visual and sound only).

	Remotes.CloudPoof (position, scale): any cloud puffing away, seen by everyone.
	Remotes.CatchReveal (info): someone caught a critter (see HuntService.catch).
	  - The catcher gets the full reveal. Their controls pause while the critter pops out of the
	    cloud and its size "rolls" through the sizes the cloud hinted at, slowing down, ticking up
	    in pitch, until it lands on the real size. A surprise lands on the top of the hint first,
	    hesitates, then jumps one size more: "Bigger than it looked!". A mutation then flashes on
	    with its colours and a callout. Finally the critter hops up onto the player's head, where
	    the server's carried copy takes over.
	  - Everyone else sees a rare catch named above the catcher's head.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)

local CatchReveal = {}

local player = Players.LocalPlayer

-- Timing, seconds
local POP_OUT = 0.25 -- critter pops out of the burst
local TICKS = 7 -- size ticks before the final one
local TICK_FIRST = 0.07
local TICK_LAST = 0.26
local SURPRISE_PAUSE = 0.55
local LAND_HOLD = 0.55
local MUTATION_HOLD = 0.9
local FLY_TIME = 0.35

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("FF6B6B")),
	ColorSequenceKeypoint.new(0.25, Color3.fromHex("FFD93D")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("6BCB77")),
	ColorSequenceKeypoint.new(0.75, Color3.fromHex("4D96FF")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("C77DFF")),
})

local gui: ScreenGui
local sizeLabel: TextLabel
local calloutLabel: TextLabel
local revealing = false

local function playSound(name: string, pitch: number?, at: Vector3?)
	local spec = Config.Hunt.Sounds[name]
	if not spec or spec.id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = spec.id
	sound.Volume = spec.volume
	sound.PlaybackSpeed = spec.pitch * (pitch or 1)
	local holder: Instance = SoundService
	if at then
		local attachment = Instance.new("Attachment")
		attachment.WorldPosition = at
		attachment.Parent = workspace.Terrain
		holder = attachment
		sound.RollOffMaxDistance = 120
	end
	sound.Parent = holder
	sound:Play()
	task.delay(4, function()
		(if holder == SoundService then sound else holder):Destroy()
	end)
end

-- A cloud bursting: a ring of puffs that fly out, swell and fade.
local function poof(position: Vector3, scale: number)
	playSound("Poof", 0.9 + math.random() * 0.2, position)
	local count = 7
	for i = 1, count do
		local angle = (i / count) * 2 * math.pi + math.random() * 0.4
		local d = (1.1 + math.random() * 0.5) * scale
		local ball = Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		ball.Anchored = true
		ball.CanCollide = false
		ball.CanTouch = false
		ball.CanQuery = false
		ball.CastShadow = false
		ball.Material = Enum.Material.SmoothPlastic
		ball.Color = Color3.fromHex("F4F7FC")
		ball.Size = Vector3.new(d, d, d)
		ball.Position = position
		ball.Parent = workspace.Terrain
		local out = Vector3.new(math.cos(angle), 0.35 + math.random() * 0.5, math.sin(angle)) * 2.4 * scale
		local tween = TweenService:Create(
			ball,
			TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = position + out, Size = ball.Size * 1.6, Transparency = 1 }
		)
		tween.Completed:Connect(function()
			ball:Destroy()
		end)
		tween:Play()
	end
end

local function flash(position: Vector3, color: Color3, size: number)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanTouch = false
	ball.CanQuery = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Transparency = 0.2
	ball.Size = Vector3.one * size * 0.5
	ball.Position = position
	ball.Parent = workspace.Terrain
	local tween = TweenService:Create(
		ball,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * size * 2.2, Transparency = 1 }
	)
	tween.Completed:Connect(function()
		ball:Destroy()
	end)
	tween:Play()
end

local function popLabel(label: TextLabel, text: string, color: Color3, big: boolean)
	label.Text = text
	label.TextColor3 = color
	label.Visible = true
	local scale = label:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = if big then 1.6 else 1.25
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

local function setGradient(label: TextLabel, mutation: string?)
	local gradient = label:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient:Destroy()
	end
	if mutation == "Rainbow" or mutation == "Galaxy" then
		local g = Instance.new("UIGradient")
		g.Color = if mutation == "Rainbow"
			then RAINBOW
			else ColorSequence.new(Color3.fromHex("B98CFF"), Color3.fromHex("5DD9FF"))
		g.Parent = label
	end
end

local function makeLabel(name: string, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.6, height)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromHex("2A2F45")
	label.Visible = false
	Instance.new("UIScale").Parent = label
	label.Parent = gui
	return label
end

local function groundUnder(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position, Vector3.new(0, -10, 0), params)
	return if hit then hit.Position else position - Vector3.new(0, 1, 0)
end

-- The size ticks, ending on `target`: steps backwards through the hinted sizes from the target.
local function tickSequence(sizes: { number }, target: number): { number }
	local index = table.find(sizes, target) or #sizes
	local seq = { target }
	for _ = 1, TICKS do
		index = if index == 1 then #sizes else index - 1
		table.insert(seq, 1, sizes[index])
	end
	return seq
end

-- Pause the player's walking and jumping (the default controls are core scripts, so this goes
-- through the Humanoid). Returns a function that restores them.
local function freeze(): () -> ()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return function() end
	end
	local walk, jumpHeight, jumpPower = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	return function()
		if humanoid.Parent then
			humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = walk, jumpHeight, jumpPower
		end
	end
end

-- Hide (or show again) the server's carried critter on this screen while the reveal plays. Set on
-- this device only (it doesn't replicate). LocalTransparencyModifier can't be used: the camera
-- resets it on every part in the character.
local hiddenParts: { [BasePart]: number } = {}
local function setCarriedHidden(hidden: boolean)
	if not hidden then
		for part, transparency in hiddenParts do
			part.Transparency = transparency
		end
		table.clear(hiddenParts)
	end
	local character = player.Character
	local carried = character and character:FindFirstChild("CarriedCritter")
	if not carried then
		return
	end
	for _, d in carried:GetDescendants() do
		if d:IsA("BasePart") and hidden then
			hiddenParts[d] = d.Transparency
			d.Transparency = 1
		elseif d:IsA("BillboardGui") or d:IsA("Sparkles") then
			d.Enabled = not hidden
		end
	end
end

local function playReveal(info)
	if revealing then
		return
	end
	revealing = true
	local unfreeze = freeze()
	local character = player.Character
	-- the carried copy is made right after the reveal is sent; wait for it so it can be hidden
	if character and not character:FindFirstChild("CarriedCritter") then
		character:WaitForChild("CarriedCritter", 1)
	end
	setCarriedHidden(true)

	local models = ReplicatedStorage:FindFirstChild("CritterModels")
	local template = models and models:FindFirstChild(info.species) or (models and models:FindFirstChild("Puff"))
	local model: Model? = nil
	local baseScale = 1
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ground = groundUnder(info.position)
	local place = CFrame.new(ground)
	-- face the camera, so the face is seen whichever side of the cloud the player stands
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position elseif root then root.Position else nil
	if eye then
		local to = (eye - ground) * Vector3.new(1, 0, 1)
		if to.Magnitude > 0.1 then
			place = CFrame.lookAt(ground, ground + to)
		end
	end
	if template and template:IsA("Model") then
		model = template:Clone()
		baseScale = template:GetScale()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		model:PivotTo(place * template:GetPivot().Rotation)
		model:ScaleTo(baseScale * 0.05)
		model.Parent = workspace
	end

	local function setSize(size: number, squash: number?)
		if model then
			model:ScaleTo(baseScale * CritterRoll.SIZES[size].scale * (squash or 1))
		end
	end

	local bucket = Config.Hunt.Buckets[info.bucket]
	local hinted = if bucket then bucket.sizes else { info.size }
	local landOn = if info.surprise then hinted[#hinted] else info.size
	local seq = tickSequence(hinted, landOn)

	-- 1. Pop out of the burst, growing to the first size it tries.
	local start = os.clock()
	while model do
		local t = math.min(1, (os.clock() - start) / POP_OUT)
		local overshoot = 1 + math.sin(t * math.pi) * 0.25
		model:ScaleTo(baseScale * math.max(0.05, CritterRoll.SIZES[seq[1]].scale * t * overshoot))
		if t >= 1 then
			break
		end
		task.wait()
	end

	-- 2. Roll through the hinted sizes.
	for i, size in seq do
		setSize(size)
		playSound("Tick", 0.8 + 0.12 * size)
		popLabel(sizeLabel, CritterRoll.SIZES[size].name .. "?", Color3.new(1, 1, 1), false)
		local t = (i - 1) / math.max(1, #seq - 1)
		task.wait(TICK_FIRST + (TICK_LAST - TICK_FIRST) * t * t)
	end

	-- 3. Surprise: hesitate on the top of the hint, then go one bigger.
	if info.surprise then
		popLabel(sizeLabel, CritterRoll.SIZES[landOn].name .. "...?", Color3.new(1, 1, 1), false)
		task.wait(SURPRISE_PAUSE)
		popLabel(calloutLabel, "Bigger than it looked!", Color3.fromHex("FFD23F"), true)
		playSound("Rare", 1)
	end

	-- 4. Land on the real size with a squash.
	local sizeName = string.upper(CritterRoll.SIZES[info.size].name)
	setSize(info.size, 1.18)
	playSound("Land", 1)
	popLabel(
		sizeLabel,
		sizeName .. " " .. info.species .. "!",
		Color3.new(1, 1, 1),
		info.size >= Config.Hunt.RareSizeFrom
	)
	task.wait(0.08)
	setSize(info.size, 0.92)
	task.wait(0.08)
	setSize(info.size)
	task.wait(LAND_HOLD)

	-- 5. Mutation.
	if info.mutation then
		local look = CritterRoll.MUTATIONS[info.mutation]
		local color = Color3.fromHex(look.callout)
		local position = ground + Vector3.new(0, 1.5 * CritterRoll.SIZES[info.size].scale, 0)
		flash(position, color, 4 * CritterRoll.SIZES[info.size].scale)
		if model then
			CritterRoll.applyMutation(model, info.mutation)
		end
		playSound("Rare", 1.2)
		setGradient(calloutLabel, info.mutation)
		popLabel(calloutLabel, "✨ " .. string.upper(info.mutation) .. " ✨", color, true)
		task.wait(MUTATION_HOLD)
	end

	-- 6. Hop up onto the player's head, shrinking to the carried size.
	if model then
		local from = model:GetPivot()
		local fromScale = model:GetScale()
		local toScale = baseScale * CritterRoll.SIZES[info.size].scale * Config.Hunt.CarryScale
		start = os.clock()
		while true do
			local t = math.min(1, (os.clock() - start) / FLY_TIME)
			local head = if root then root.CFrame * CFrame.new(0, root.Size.Y / 2 + 2.4, 0) else from
			local target = head * CFrame.Angles(0, math.pi, 0) * (template :: Model):GetPivot().Rotation
			local arc = CFrame.new(0, math.sin(t * math.pi) * 3, 0)
			model:PivotTo(arc * from:Lerp(target, t))
			model:ScaleTo(fromScale + (toScale - fromScale) * t)
			if t >= 1 then
				break
			end
			task.wait()
		end
		model:Destroy()
	end

	setCarriedHidden(false)
	sizeLabel.Visible = false
	calloutLabel.Visible = false
	setGradient(calloutLabel, nil)
	unfreeze()
	revealing = false
end

-- Others' rare catches: a callout above the catcher's head.
local function showOthersCatch(info)
	local character = info.catcher and info.catcher.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(240, 44)
	billboard.StudsOffset = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 200
	billboard.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = info.label .. "!"
	label.TextColor3 = if info.mutation
		then Color3.fromHex(CritterRoll.MUTATIONS[info.mutation].callout)
		else Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Parent = billboard
	billboard.Parent = gui
	task.delay(3, function()
		billboard:Destroy()
	end)
end

function CatchReveal.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "CatchReveal"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	sizeLabel = makeLabel("Size", 0.24, 0.09)
	calloutLabel = makeLabel("Callout", 0.34, 0.08)
	gui.Parent = player:WaitForChild("PlayerGui")

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local poofRemote = remotes:WaitForChild("CloudPoof") :: RemoteEvent
	local revealRemote = remotes:WaitForChild("CatchReveal") :: RemoteEvent
	poofRemote.OnClientEvent:Connect(poof)
	revealRemote.OnClientEvent:Connect(function(info)
		if info.catcher == player then
			-- Studio test runs (RunJumpTrials) skip the reveal, which pauses the controls.
			if RunService:IsStudio() and player:GetAttribute("DevSkipReveal") then
				return
			end
			task.spawn(playReveal, info)
		elseif info.rare then
			showOthersCatch(info)
		end
	end)
end

return CatchReveal
