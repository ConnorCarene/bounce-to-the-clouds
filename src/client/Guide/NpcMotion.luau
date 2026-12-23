--[[
	NpcMotion: brings the NPCs to life (docs/npcs.md). Client only and visual only.

	Every NPC in GuideConfig.Npcs breathes, shifts about, sways its tail and blinks. One you come
	close to turns its head to you. While its line types itself out in the pop-up card (NpcDialogue)
	its mouth moves and it talks with one arm. What differs between them is GuideConfig.Npcs.motion.

	The models (Workspace.NPCShowcase) are skinned meshes on Bones, posed in Bone.CFrame, so the
	motion goes in Bone.Transform, on top of the pose. Turns are given about the model's own axes
	(X right, Y up, facing -Z) whatever way the bone itself points. Things that aren't on a bone
	follow the nearest hand or jaw (sub-models: a stopwatch, an abacus) or the head (the sub-model
	"Faces": blink and talk faces). Face parts go by name:
	  Eyes_Closed                       shown for a blink; every other Eyes_* is hidden meanwhile
	  Mouth_Talk, Tongue_Talk, Beak_Talk  shown with the mouth open; other Mouth_/Tongue_/Beak_ hidden
	The ones that start hidden are saved with Transparency 1.

	Floors stream in and out, so parts may come and go: each rig is rebuilt when its model changes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GuideConfig = require(ReplicatedStorage.Shared.GuideConfig)
local NpcDialogue = require(script.Parent.Parent.Ui.NpcDialogue)
local UiKit = require(script.Parent.Parent.Ui.UiKit)

local NpcMotion = {}

local RANGE = 140 -- no motion further than this from the camera, studs
local CHECK_EVERY = 1 -- how often a model is checked for parts that streamed in or out, seconds

local HEAD_YAW, HEAD_PITCH = 55, 20 -- how far the head turns, degrees
local LOOK_LIMIT = 115 -- someone further round than this is behind it: it doesn't try
local TURN_RATE, TALK_RATE = 5, 6 -- how fast it turns to you, and starts and stops talking
local BLINK_EVERY = NumberRange.new(2.2, 5.5)
local BLINK_TIME = 0.13
local MOUTH_HZ = 4.5

type Joint = { bone: Bone, parent: number?, rest: CFrame, turn: CFrame }
type Rider = { part: BasePart, joint: number, offset: CFrame }
type Rig = {
	npc: GuideConfig.Npc,
	model: Model,
	root: BasePart?,
	count: number,
	joints: { Joint }, -- parents before children
	byName: { [string]: number },
	riders: { Rider },
	eyes: { BasePart },
	closed: { BasePart },
	mouth: { BasePart },
	talk: { BasePart },
	yaw: number,
	pitch: number,
	talking: number,
	blinkAt: number,
	shut: boolean,
	open: boolean,
	phase: number,
}

local player = Players.LocalPlayer
local rng = Random.new()
local rigs: { Rig } = {}
-- Where a loose part sits on its joint, from the first time it was seen: once it has been moved,
-- its CFrame no longer says.
local offsets: { [BasePart]: { joint: string, offset: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Reads a model's bones and faces again.
local function bind(rig: Rig)
	rig.root = nil
	rig.joints, rig.byName, rig.riders = {}, {}, {}
	rig.eyes, rig.closed, rig.mouth, rig.talk = {}, {}, {}, {}
	rig.shut, rig.open = false, false
	local root = rig.model:FindFirstChild("RootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local rests: { CFrame } = {}
	local function add(bone: Bone, parent: number?)
		local rest = (if parent then rests[parent] else CFrame.identity) * bone.CFrame
		table.insert(rests, rest)
		table.insert(rig.joints, { bone = bone, parent = parent, rest = rest, turn = rest.Rotation })
		local index = #rig.joints
		rig.byName[bone.Name] = index
		for _, child in bone:GetChildren() do
			if child:IsA("Bone") then
				add(child, index)
			end
		end
	end
	for _, child in root:GetChildren() do
		if child:IsA("Bone") then
			add(child, nil)
		end
	end
	if #rig.joints == 0 then
		return
	end
	rig.root = root

	for _, d in rig.model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local kind, which = string.match(d.Name, "^(%a+)_(.+)$")
		local list = if kind == "Eyes"
			then if which == "Closed" then rig.closed else rig.eyes
			elseif kind == "Mouth" or kind == "Tongue" or kind == "Beak" then if which == "Talk"
				then rig.talk
				else rig.mouth
			else nil
		if list then
			if not d:GetAttribute("RestTransparency") then
				d:SetAttribute("RestTransparency", d.Transparency)
			end
			d.Transparency = d:GetAttribute("RestTransparency") :: number
			table.insert(list, d)
		end
	end

	for _, group in rig.model:GetChildren() do
		if not group:IsA("Model") then
			continue
		end
		for _, part in group:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local known = offsets[part]
			if not known then
				local at = root.CFrame:ToObjectSpace(part.CFrame)
				local best, nearest = "Head", math.huge
				if group.Name ~= "Faces" then
					-- The whole prop goes with one hand, so measure from its middle.
					local middle = root.CFrame:PointToObjectSpace(group:GetBoundingBox().Position)
					for _, name in { "LeftHand", "RightHand", "Jaw" } do
						local index = rig.byName[name]
						local away = if index then (rests[index].Position - middle).Magnitude else math.huge
						if away < nearest then
							best, nearest = name, away
						end
					end
				end
				local index = rig.byName[best]
				if not index then
					continue
				end
				known = { joint = best, offset = rests[index]:ToObjectSpace(at) }
				offsets[part] = known
			end
			local index = rig.byName[known.joint]
			if index then
				table.insert(rig.riders, { part = part, joint = index, offset = known.offset })
			end
		end
	end
end

local function show(parts: { BasePart }, visible: boolean, hidden: boolean)
	for _, part in parts do
		-- hidden: these are the ones that rest at Transparency 1
		part.Transparency = if not visible then 1 elseif hidden then 0 else part:GetAttribute("RestTransparency") or 0
	end
end

local function setFace(rig: Rig, shut: boolean, open: boolean)
	if shut ~= rig.shut and #rig.closed > 0 then
		rig.shut = shut
		show(rig.eyes, not shut, false)
		show(rig.closed, shut, true)
	end
	if open ~= rig.open and #rig.talk > 0 then
		rig.open = open
		show(rig.mouth, not open, false)
		show(rig.talk, open, true)
	end
end

local function step(rig: Rig, root: BasePart, now: number, dt: number, still: boolean)
	local motion: GuideConfig.Motion = rig.npc.motion or {}
	local pace = motion.pace or 1
	local t = now * pace + rig.phase
	local speaking = NpcDialogue.talking() == rig.npc.name

	-- Look at the player when they're near and not behind it; otherwise gaze about.
	local yaw = 14 * math.sin(t * 0.37) + 8 * math.sin(t * 0.83 + 1)
	local pitch = 3 * math.sin(t * 0.51)
	local character = player.Character
	local face = character and character:FindFirstChild("Head")
	if face and face:IsA("BasePart") then
		local v = root.CFrame:PointToObjectSpace(face.Position)
		local flat = Vector2.new(v.X, v.Z).Magnitude
		local round = math.deg(math.atan2(-v.X, -v.Z))
		if flat < GuideConfig.LookRange and flat > 0.5 and math.abs(round) < LOOK_LIMIT then
			yaw = math.clamp(round, -HEAD_YAW, HEAD_YAW)
			pitch = math.clamp(math.deg(math.atan2(v.Y - 3.5, flat)), -HEAD_PITCH, HEAD_PITCH)
		end
	end
	rig.yaw += (yaw - rig.yaw) * math.min(1, TURN_RATE * dt)
	rig.pitch += (pitch - rig.pitch) * math.min(1, TURN_RATE * dt)
	rig.talking += ((if speaking then 1 else 0) - rig.talking) * math.min(1, TALK_RATE * dt)
	local talk = rig.talking
	local life = if still then 0 else 1 -- reduced motion: it still looks at you and talks

	-- Turns about the model's axes, by bone.
	local turns: { [string]: CFrame } = {}
	local breath = math.sin(t * 2.1) * life
	turns.UpperTorso = CFrame.new(0, 0.025 * breath, 0)
		* angles(1.2 * breath, rig.yaw * 0.25, 1.5 * math.sin(t * 1.05) * life)
	turns.Head = angles(
		rig.pitch + talk * 3 * math.sin(now * 9) * life,
		rig.yaw * 0.75,
		(2 * math.sin(t * 0.7 + 2) + talk * 3 * math.sin(now * 3.3)) * life
	)
	turns.LeftUpperArm = angles(1.5 * breath, 0, -2 * breath)
	turns.RightUpperArm = angles(1.5 * breath, 0, 2 * breath)
	local arm = motion.arm or "Left"
	local out = if arm == "Left" then -1 else 1
	local beat = math.sin(now * 6) * life
	turns[arm .. "UpperArm"] = angles(
		talk * ((motion.forward or 20) + 5 * beat),
		0,
		out * (2 * breath + talk * ((motion.lift or 18) + 4 * beat))
	)
	turns[arm .. "LowerArm"] = angles(talk * (12 + 10 * beat), 0, 0)
	-- An ear flicks now and then.
	local flick = math.max(0, math.sin(t * 1.3) - 0.93) * 200 * math.sin(now * 28) * life
	turns.LeftEar = angles(0, 0, flick)
	turns.RightEar = angles(0, 0, if math.sin(t * 0.31) > 0 then -flick else 0)
	for i = 1, 5 do
		turns["Tail" .. i] = angles(0, 4.5 * math.sin(t * 1.7 - i * 0.55) * life, 0)
		turns["ScarfTail" .. i] = angles(2 * math.sin(t * 3 - i) * life, 7 * math.sin(t * 2.6 - i * 0.8) * life, 0)
	end
	turns.Jaw = angles(if speaking then -9 * math.abs(math.sin(now * MOUTH_HZ * math.pi)) else 0, 0, 0)
	if motion.hop then
		turns.HumanoidRootPart = CFrame.new(0, motion.hop * math.abs(math.sin(t * 2.6)) * life, 0)
	end

	local poses: { CFrame } = table.create(#rig.joints)
	for i, joint in rig.joints do
		local base = (if joint.parent then poses[joint.parent] else CFrame.identity) * joint.bone.CFrame
		local turn = turns[joint.bone.Name]
		if turn then
			local transform = joint.turn:Inverse() * turn * joint.turn
			joint.bone.Transform = transform
			base *= transform
		end
		poses[i] = base
	end
	if #rig.riders > 0 then
		local parts, frames = table.create(#rig.riders), table.create(#rig.riders)
		for i, rider in rig.riders do
			parts[i] = rider.part
			frames[i] = root.CFrame * poses[rider.joint] * rider.offset
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	if now >= rig.blinkAt + BLINK_TIME then
		rig.blinkAt = now + rng:NextNumber(BLINK_EVERY.Min, BLINK_EVERY.Max)
	end
	setFace(rig, now >= rig.blinkAt, speaking and (now * MOUTH_HZ) % 1 < 0.55)
end

local function watch(modelName: string, npc: GuideConfig.Npc)
	local showcase = Workspace:WaitForChild("NPCShowcase")
	local model: Instance? = nil
	while not model do
		model = showcase:FindFirstChild(modelName)
		if not model then
			task.wait(1)
		end
	end
	local rig: Rig = {
		npc = npc,
		model = model :: Model,
		root = nil,
		count = -1,
		joints = {},
		byName = {},
		riders = {},
		eyes = {},
		closed = {},
		mouth = {},
		talk = {},
		yaw = 0,
		pitch = 0,
		talking = 0,
		blinkAt = os.clock() + rng:NextNumber(1, 4),
		shut = false,
		open = false,
		phase = rng:NextNumber(0, 60),
	}
	table.insert(rigs, rig)
	while true do
		local count = #rig.model:GetDescendants()
		if count ~= rig.count then
			rig.count = count
			bind(rig)
		end
		task.wait(CHECK_EVERY)
	end
end

function NpcMotion.start()
	for modelName, npc in GuideConfig.Npcs do
		task.spawn(watch, modelName, npc)
	end
	RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local now = os.clock()
		local still = UiKit.reducedMotion()
		for _, rig in rigs do
			local root = rig.root
			if root and root.Parent then
				if (root.Position - eye).Magnitude < RANGE then
					step(rig, root, now, dt, still)
				else
					-- Left in the middle of a word or a blink: not frozen like that.
					setFace(rig, false, false)
				end
			end
		end
	end)
end

return NpcMotion
