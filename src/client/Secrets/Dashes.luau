--[[
	Dashes: the hoop dash on the player's own device (docs/secrets.md): the next two hoops, a line to the
	next one, and the clock. It follows the same rules as the server (DashTrack), which has the final say
	on the time and the medal (Remotes.DashResult).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DashTrack = require(ReplicatedStorage.Shared.DashTrack)
local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local Toast = require(script.Parent.Parent.Ui.Toast)
local UiKit = require(script.Parent.Parent.Ui.UiKit)
local Chime = require(script.Parent.Chime)
local Found = require(script.Parent.Found)

local Dashes = {}

local BALLS = 14
local HOOP_RADIUS = 4.6
local NEXT = Color3.fromRGB(255, 205, 70)
local AFTER = Color3.fromRGB(150, 206, 255)
local LAST = Color3.fromRGB(120, 226, 150)

type Dash = { model: Model, run: any, hoops: { CFrame } }
local dashes: { [Model]: Dash } = {}

local function clock(seconds: number): string
	return string.format("%d:%04.1f", seconds // 60, seconds % 60)
end

local function makeHoop(name: string, transparency: number): Model
	local model = Instance.new("Model")
	model.Name = name
	for i = 1, BALLS do
		local a = i / BALLS * 2 * math.pi
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Transparency = transparency
		p.Size = Vector3.one * 1.1
		p.CFrame = CFrame.new(math.cos(a) * HOOP_RADIUS, math.sin(a) * HOOP_RADIUS, 0)
		p.Parent = model
	end
	model.WorldPivot = CFrame.identity
	return model
end

local function setHoop(hoop: Model, at: CFrame?, color: Color3)
	if not at then
		hoop.Parent = nil
		return
	end
	for _, p in hoop:GetChildren() do
		(p :: BasePart).Color = color
	end
	hoop:PivotTo(at)
	hoop.Parent = Workspace
end

local function add(instance: Instance)
	local model = instance :: Model
	if dashes[model] then
		return
	end
	local cfg = SecretsConfig.Dash
	local track = DashTrack.fromModel(model, cfg, cfg.Reach)
	if not track then
		warn("[Dashes] " .. model:GetFullName() .. " isn't whole")
		return
	end
	local hoops = {}
	for i = 1, #track.hoops do
		hoops[i] = (model:FindFirstChild(string.format("Hoop%02d", i)) :: BasePart).CFrame
	end
	dashes[model] = { model = model, run = DashTrack.new(track), hoops = hoops }
end

local function makeTimer(): (Frame, TextLabel, TextLabel)
	local gui = UiKit.screen("DashTimer", { DisplayOrder = 5 })
	local holder, plate =
		UiKit.plate({ Name = "Timer", Size = UDim2.fromOffset(210, 58), Visible = false, Parent = gui }, 18)
	local big = UiKit.text({
		Name = "Clock",
		FontFace = UiKit.TITLE,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 5),
		Size = UDim2.new(1, 0, 0, 28),
		Parent = plate,
	})
	local small = UiKit.text({
		Name = "Goal",
		TextSize = 14,
		TextColor3 = UiKit.SOFT,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 33),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = plate,
	})
	-- Low in the middle, between a phone's thumbs: higher up it would hide the hoop you're running for.
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -16)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return holder, big, small
end

-- The best medal still in reach at `seconds`, as a line of text.
local function goal(model: Model, seconds: number): string
	for i = 3, 1, -1 do
		local name = SecretsConfig.Medals[i]
		local limit = model:GetAttribute(name) or 0
		if seconds <= limit then
			return string.format("%s: %s", name, clock(limit))
		end
	end
	return "Keep going!"
end

local racing = false

-- True from stepping on a dash's start pad until it's over.
function Dashes.running(): boolean
	return racing
end

function Dashes.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local result = remotes:WaitForChild("DashResult") :: RemoteEvent
	local holder, big, small = makeTimer()
	local nextHoop, afterHoop = makeHoop("NextHoop", 0), makeHoop("AfterHoop", 0.55)
	local active: Dash? = nil

	local function show(dash: Dash?)
		active = dash
		racing = dash ~= nil
		holder.Visible = dash ~= nil
		local run = dash and dash.run
		local hoops = dash and dash.hoops
		local count = if hoops then #hoops else 0
		setHoop(nextHoop, if hoops then hoops[run.next] else nil, if run and run.next == count then LAST else NEXT)
		setHoop(
			afterHoop,
			if hoops then hoops[run.next + 1] else nil,
			if run and run.next + 1 == count then LAST else AFTER
		)
	end

	Found.watch("HoopDash", add)
	CollectionService:GetInstanceRemovedSignal("HoopDash"):Connect(function(model)
		if active and active.model == model then
			show(nil)
		end
		dashes[model :: any] = nil
	end)

	RunService.Heartbeat:Connect(function()
		local root = Found.root()
		if not root then
			if active then
				active.run:stop()
				show(nil)
			end
			return
		end
		local now = os.clock()
		for _, dash in dashes do
			local event = dash.run:step(root.Position, now)
			if event == "ready" then
				show(dash)
				Chime.note(0, 0.7)
			elseif event == "go" then
				Chime.note(7, 0.7)
			elseif event == "hoop" then
				show(dash)
				-- Up the scale as you go.
				local n = dash.run.next - 2
				local scale = SecretsConfig.Scale
				Chime.note(scale[n % #scale + 1] + 12 * math.min(n // #scale, 1), 0.8)
			elseif event == "done" then
				show(nil)
				Chime.note(12)
			elseif event == "lost" then
				show(nil)
				Toast.show("Dash over. Back to the start pad to try again")
			end
		end
		local dash = active
		if dash then
			if dash.run.state == "ready" then
				big.Text = "Ready?"
				small.Text = goal(dash.model, 0)
			else
				local seconds = now - dash.run.startedAt
				big.Text = clock(seconds)
				small.Text = goal(dash.model, seconds)
			end
		end
	end)

	result.OnClientEvent:Connect(function(_, seconds: number, medal: number, best: number, feathers: number)
		local text = clock(seconds)
		if medal > 0 then
			text ..= " " .. SecretsConfig.Medals[medal] .. "!"
		end
		if feathers > 0 then
			text ..= string.format(" +%d Feathers", feathers)
			Chime.fanfare()
		elseif seconds > best then
			text ..= " Your best is " .. clock(best)
		end
		Toast.show(text)
	end)
end

return Dashes
