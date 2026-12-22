--[[
	SpringboardMotion: brings the Blender-made springboards to life (docs/springboard-models.md).

	Every plot's board (TrainingService) holds its mesh model as "Look". Its MeshParts carry a
	Group attribute, and this moves them, on this player's screen only:
	  Pad     dips by the board's Drop while the pad is squashed; floats if the board has Float.
	  Spring  squashes towards SpringBottom as the pad dips.
	  Spin    turns round the board's up axis (faster just after a hit).
	  Orbit   circles round the up axis and bobs.
	  Glow    turns slowly and pulses, and flashes on a hit.
	  Needle  swings round NeedlePivot / NeedleAxis with the squash (the Spring Stack's dial).
	The squash comes from TrainingGame, which sets the board's Squash attribute (0..1) while you
	train and HitAt / HitPerfect on every hit. Other players' boards just idle.

	A board the server marks with UpgradedAt (just bought) grows in out of a cloud poof with a
	springy overshoot and confetti, and its sign pops up just after it.

	Particles: the model's "Root" part holds an Attachment per effect point, with a Kind attribute
	(puff, jet, sparkle, trail, motes, glow). Emitters are made here, with Roblox's built-in
	textures, so the model holds no scripts or uploads of its own.

	Cost: parts are only written when they move. A still board (no squash, nothing that spins or
	floats) costs nothing per frame; moving parts go through one BulkMoveTo per board, and sizes
	are only set while a spring squashes or a board grows in.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpringboardMotion = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- Boards farther than this from the camera keep still.
local MAX_DISTANCE = 160
-- The grow-in after an upgrade: seconds, and how late (in server time) it may still start.
local INTRO_TIME = 0.8
local INTRO_WINDOW = 3

type PartRest = {
	part: BasePart,
	cf: CFrame,
	size: Vector3,
	axis: number?,
	transparency: number,
	group: string,
}
type Board = {
	model: Model,
	look: Model,
	pivot: CFrame,
	parts: { PartRest },
	moving: boolean, -- has Spin / Orbit / Glow / Float parts, so moves every frame
	emitters: { { emitter: ParticleEmitter, kind: string } },
	drop: number,
	springBottom: number?,
	springTop: number?,
	float: number,
	needlePivot: Vector3?,
	needleAxis: Vector3?,
	spin: number,
	orbit: number,
	hitAt: number,
	pulse: number,
	phase: number,
	lastSquash: number,
	intro: number?, -- os.clock the grow-in started
	sign: { { part: BasePart, cf: CFrame, size: Vector3 } },
	signOrigin: CFrame, -- the ground point under the sign post, which the sign grows from
}

local boards: { [Model]: Board } = {}

local function num(model: Instance, name: string): number?
	local v = model:GetAttribute(name)
	return if type(v) == "number" then v else nil
end

local function emitterFor(kind: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Board_" .. kind
	e.LightEmission = 0.4
	e.Rate = 0
	e.LockedToPart = false
	if kind == "puff" or kind == "jet" or kind == "poof" then
		e.Texture = SMOKE
		e.Color = if kind == "jet"
			then ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(246, 161, 144))
			else ColorSequence.new(Color3.fromRGB(247, 249, 253))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.5, 0.8)
		e.Speed = NumberRange.new(4, 7)
		e.SpreadAngle = Vector2.new(25, 25)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Drag = 4
		e.LightEmission = 0
		if kind == "poof" then
			-- The cloud a new board grows out of.
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 4.5) })
			e.Lifetime = NumberRange.new(0.6, 1)
			e.Speed = NumberRange.new(6, 10)
			e.SpreadAngle = Vector2.new(180, 180)
			e.EmissionDirection = Enum.NormalId.Top
		end
	else
		e.Texture = SPARKLE
		local color = if kind == "motes" or kind == "glow"
			then Color3.fromRGB(227, 217, 248)
			elseif kind == "trail" then Color3.fromRGB(248, 181, 143)
			else Color3.fromRGB(191, 230, 245)
		e.Color = if kind == "confetti"
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(242, 123, 107)),
				ColorSequenceKeypoint.new(0.33, Color3.fromRGB(159, 227, 201)),
				ColorSequenceKeypoint.new(0.66, Color3.fromRGB(126, 200, 240)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(201, 184, 236)),
			})
			else ColorSequence.new(color)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0.1)
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Speed = NumberRange.new(1, 3)
		e.SpreadAngle = Vector2.new(180, 180)
		e.EmissionDirection = Enum.NormalId.Top
		if kind == "motes" then
			-- Little stars drifting up through the rings, all the time.
			e.Rate = 5
			e.Lifetime = NumberRange.new(2, 3)
			e.Speed = NumberRange.new(1, 2)
			e.SpreadAngle = Vector2.new(35, 35)
		elseif kind == "sparkle" then
			e.Rate = 3
		elseif kind == "confetti" then
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
			e.Speed = NumberRange.new(8, 14)
			e.Acceleration = Vector3.new(0, -20, 0)
			e.SpreadAngle = Vector2.new(50, 50)
		end
	end
	return e
end

-- Which of a part's own axes (1 X, 2 Y, 3 Z) points most along `up`.
local function upAxis(cf: CFrame, up: Vector3): number
	local v = cf:VectorToObjectSpace(up)
	local a = Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
	if a.X >= a.Y and a.X >= a.Z then
		return 1
	end
	return if a.Y >= a.Z then 2 else 3
end

-- A springy 0 -> 1 with one overshoot (ease-out-back).
local function backOut(x: number): number
	local c1 = 1.9
	local y = math.clamp(x, 0, 1) - 1
	return 1 + (c1 + 1) * y * y * y + c1 * y * y
end

local function burst(at: CFrame, kind: string, count: number)
	local holder = Instance.new("Part")
	holder.Name = "BoardBurst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = at
	local e = emitterFor(kind)
	e.Parent = holder
	holder.Parent = Workspace
	e:Emit(count)
	task.delay(2, function()
		holder:Destroy()
	end)
end

local function register(model: Model, look: Model)
	local pivot = model:GetPivot()
	local b: Board = {
		model = model,
		look = look,
		pivot = pivot,
		parts = {},
		moving = (num(look, "Float") or 0) > 0,
		emitters = {},
		drop = num(look, "Drop") or 0,
		springBottom = num(look, "SpringBottom"),
		springTop = num(look, "SpringTop"),
		float = num(look, "Float") or 0,
		needlePivot = look:GetAttribute("NeedlePivot") :: Vector3?,
		needleAxis = look:GetAttribute("NeedleAxis") :: Vector3?,
		spin = 0,
		orbit = 0,
		hitAt = num(model, "HitAt") or 0,
		pulse = 0,
		phase = math.random() * 10,
		lastSquash = 0,
		intro = nil,
		sign = {},
		signOrigin = pivot,
	}
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			local group = d:GetAttribute("Group")
			local name = if type(group) == "string" then group else "Base"
			if name == "Spin" or name == "Orbit" or name == "Glow" then
				b.moving = true
			end
			table.insert(b.parts, {
				part = d,
				cf = d.CFrame,
				size = d.Size,
				axis = if name == "Spring" then upAxis(d.CFrame, pivot.UpVector) else nil,
				transparency = d.Transparency,
				group = name,
			})
		elseif d:IsA("Attachment") then
			local kind = d:GetAttribute("Kind")
			if type(kind) == "string" then
				local e = emitterFor(kind)
				e.Parent = d
				table.insert(b.emitters, { emitter = e, kind = kind })
			end
		end
	end
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Sign" then
			table.insert(b.sign, { part = d, cf = d.CFrame, size = d.Size })
			if d.Name == "SignPost" then
				local at = pivot:PointToObjectSpace(d.Position)
				b.signOrigin = pivot * CFrame.new(at.X, 0, at.Z)
			end
		end
	end
	-- Just bought? Grow in out of a cloud.
	local upgradedAt = num(model, "UpgradedAt")
	if upgradedAt and Workspace:GetServerTimeNow() - upgradedAt < INTRO_WINDOW then
		b.intro = os.clock()
		burst(pivot * CFrame.new(0, 1.5, 0), "poof", 14)
		burst(pivot * CFrame.new(0, 2.5, 0), "confetti", 30)
	end
	boards[model] = b
end

local function consider(model: Instance)
	if not model:IsA("Model") or model.Name ~= "Springboard" then
		return
	end
	local look = model:FindFirstChild("Look")
	if look and look:IsA("Model") then
		local b = boards[model]
		if not b or b.look ~= look then
			register(model, look)
		end
	end
end

local function scan()
	for model, b in boards do
		if not model.Parent or not b.look.Parent then
			boards[model] = nil
		end
	end
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	local plots = hub and hub:FindFirstChild("NestPlots")
	if plots then
		for _, plot in plots:GetChildren() do
			local model = plot:FindFirstChild("Springboard")
			if model then
				consider(model)
			end
		end
	end
end

-- Scales `cf` and `size` towards `origin` by `k` (the grow-in).
local function grown(origin: CFrame, cf: CFrame, size: Vector3, k: number): (CFrame, Vector3)
	local rel = origin:ToObjectSpace(cf)
	return origin * (rel.Rotation + rel.Position * k), size * k
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function animate(b: Board, now: number, dt: number)
	local pivot = b.pivot
	local up = pivot.UpVector

	-- A hit: everything pops, and effects fire.
	local hitAt = num(b.model, "HitAt") or 0
	if hitAt ~= b.hitAt then
		b.hitAt = hitAt
		b.pulse = 1
		local perfect = b.model:GetAttribute("HitPerfect") == true
		for _, e in b.emitters do
			local n = if e.kind == "puff" then 4 elseif e.kind == "jet" then 8 else 10
			e.emitter:Emit(if perfect then n * 2 else n)
		end
	end
	local squash = num(b.model, "Squash") or 0

	-- The grow-in: board then sign, each with a springy overshoot.
	local grow, signGrow, introDone = 1, 1, false
	if b.intro then
		local x = (now - (b.intro :: number)) / INTRO_TIME
		if x >= 1.3 then
			b.intro = nil
			introDone = true
		else
			grow = math.max(backOut(x), 0.02)
			signGrow = math.max(backOut((x - 0.3) / 1), 0.02)
		end
	end
	local growing = b.intro ~= nil or introDone

	-- Nothing moves: leave the parts alone.
	if not b.moving and b.pulse <= 0 and squash == b.lastSquash and not growing then
		return
	end
	local squashChanged = squash ~= b.lastSquash
	b.lastSquash = squash
	b.pulse = math.max(0, b.pulse - dt * 2.5)
	local t = now + b.phase
	b.spin += dt * (0.9 + 5 * b.pulse)
	b.orbit += dt * (0.5 + 2.5 * b.pulse)

	local bottom, top = b.springBottom, b.springTop
	local k = if bottom and top then 1 - b.drop * squash / math.max(top - bottom, 0.1) else 1
	table.clear(parts)
	table.clear(cframes)
	for _, r in b.parts do
		local cf, size, group = r.cf, r.size, r.group
		local resize = false
		if group == "Pad" then
			cf = cf + up * (-b.drop * squash + math.sin(t * 1.8) * b.float)
		elseif group == "Spring" and bottom and top then
			local rel = pivot:PointToObjectSpace(cf.Position).Y
			if r.axis == 1 then
				size = Vector3.new(size.X * k, size.Y, size.Z)
			elseif r.axis == 2 then
				size = Vector3.new(size.X, size.Y * k, size.Z)
			else
				size = Vector3.new(size.X, size.Y, size.Z * k)
			end
			cf = cf + up * ((bottom + (rel - bottom) * k) - rel)
			resize = squashChanged
		elseif group == "Spin" or group == "Orbit" or group == "Glow" then
			local angle = if group == "Spin" then b.spin elseif group == "Orbit" then b.orbit else -t * 0.35
			cf = pivot * CFrame.fromAxisAngle(Vector3.yAxis, angle) * pivot:ToObjectSpace(cf)
			if group == "Orbit" then
				cf = cf + up * (math.sin(t * 2.2) * 0.15)
			else
				r.part.Transparency = math.clamp(r.transparency + 0.12 + 0.12 * math.sin(t * 2.4) - 0.3 * b.pulse, 0, 1)
			end
		elseif group == "Needle" and b.needlePivot and b.needleAxis then
			local at = pivot:PointToWorldSpace(b.needlePivot :: Vector3)
			local axis = pivot:VectorToWorldSpace((b.needleAxis :: Vector3).Unit)
			local angle = math.rad(-40 + 110 * math.max(squash, b.pulse) + 6 * math.sin(t * 9))
			cf = CFrame.new(at) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-at) * cf
		elseif not growing then
			continue -- still Base parts only move while growing in
		end
		if growing then
			cf, size = grown(pivot, cf, size, grow)
			resize = true
		end
		if resize then
			r.part.Size = size
		end
		table.insert(parts, r.part)
		table.insert(cframes, cf)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if growing then
		for _, s in b.sign do
			local cf, size = grown(b.signOrigin, s.cf, s.size, signGrow)
			s.part.Size = size
			s.part.CFrame = cf
		end
	end
end

function SpringboardMotion.start()
	local camera = Workspace.CurrentCamera
	local lastScan = 0
	-- New boards (an upgrade) are picked up the moment they arrive, so the grow-in starts at once.
	Workspace.DescendantAdded:Connect(function(d)
		if d.Name == "Springboard" then
			consider(d)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		if now - lastScan > 0.5 then
			lastScan = now
			scan()
		end
		camera = Workspace.CurrentCamera or camera
		local eye = camera and camera.CFrame.Position
		for _, b in boards do
			if eye and (b.pivot.Position - eye).Magnitude < MAX_DISTANCE then
				animate(b, now, dt)
			end
		end
	end)
end

return SpringboardMotion
