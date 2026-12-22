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

	Particles: the model's "Root" part holds an Attachment per effect point, with a Kind attribute
	(puff, jet, sparkle, trail, motes, glow). Emitters are made here, with Roblox's built-in
	textures, so the model holds no scripts or uploads of its own.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpringboardMotion = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- Boards farther than this from the camera keep still.
local MAX_DISTANCE = 160

type PartRest = { part: BasePart, cf: CFrame, size: Vector3, axis: number?, transparency: number }
type Board = {
	model: Model,
	look: Model,
	pivot: CFrame,
	groups: { [string]: { PartRest } },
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
	if kind == "puff" or kind == "jet" then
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
	else
		e.Texture = SPARKLE
		local color = if kind == "motes" or kind == "glow"
			then Color3.fromRGB(227, 217, 248)
			elseif kind == "trail" then Color3.fromRGB(248, 181, 143)
			else Color3.fromRGB(191, 230, 245)
		e.Color = ColorSequence.new(color)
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

local function register(model: Model, look: Model)
	local pivot = model:GetPivot()
	local b: Board = {
		model = model,
		look = look,
		pivot = pivot,
		groups = {},
		emitters = {},
		drop = num(look, "Drop") or 0,
		springBottom = num(look, "SpringBottom"),
		springTop = num(look, "SpringTop"),
		float = num(look, "Float") or 0,
		needlePivot = look:GetAttribute("NeedlePivot") :: Vector3?,
		needleAxis = look:GetAttribute("NeedleAxis") :: Vector3?,
		spin = 0,
		orbit = 0,
		hitAt = 0,
		pulse = 0,
		phase = math.random() * 10,
	}
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			local group = d:GetAttribute("Group")
			if type(group) == "string" and group ~= "Base" then
				local list = b.groups[group] or {}
				b.groups[group] = list
				table.insert(list, {
					part = d,
					cf = d.CFrame,
					size = d.Size,
					axis = if group == "Spring" then upAxis(d.CFrame, pivot.UpVector) else nil,
					transparency = d.Transparency,
				})
			end
		elseif d:IsA("Attachment") then
			local kind = d:GetAttribute("Kind")
			if type(kind) == "string" then
				local e = emitterFor(kind)
				e.Parent = d
				table.insert(b.emitters, { emitter = e, kind = kind })
			end
		end
	end
	boards[model] = b
end

local function scan()
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	local plots = hub and hub:FindFirstChild("NestPlots")
	for model, b in boards do
		if not model.Parent or not b.look.Parent then
			boards[model] = nil
		end
	end
	if not plots then
		return
	end
	for _, plot in plots:GetChildren() do
		local model = plot:FindFirstChild("Springboard")
		local look = model and model:FindFirstChild("Look")
		if model and model:IsA("Model") and look and look:IsA("Model") then
			local b = boards[model]
			if not b or b.look ~= look then
				register(model, look)
			end
		end
	end
end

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
	b.pulse = math.max(0, b.pulse - dt * 2.5)
	local squash = num(b.model, "Squash") or 0
	local t = now + b.phase

	for group, list in b.groups do
		if group == "Pad" then
			local y = -b.drop * squash + math.sin(t * 1.8) * b.float
			for _, r in list do
				r.part.CFrame = r.cf + up * y
			end
		elseif group == "Spring" and b.springBottom and b.springTop then
			local bottom, top = b.springBottom :: number, b.springTop :: number
			local k = 1 - b.drop * squash / math.max(top - bottom, 0.1)
			for _, r in list do
				local rel = pivot:PointToObjectSpace(r.cf.Position).Y
				local size = r.size
				if r.axis == 1 then
					size = Vector3.new(size.X * k, size.Y, size.Z)
				elseif r.axis == 2 then
					size = Vector3.new(size.X, size.Y * k, size.Z)
				else
					size = Vector3.new(size.X, size.Y, size.Z * k)
				end
				r.part.Size = size
				r.part.CFrame = r.cf + up * ((bottom + (rel - bottom) * k) - rel)
			end
		elseif group == "Spin" or group == "Orbit" or group == "Glow" then
			local angle
			if group == "Spin" then
				b.spin += dt * (0.9 + 5 * b.pulse)
				angle = b.spin
			elseif group == "Orbit" then
				b.orbit += dt * (0.5 + 2.5 * b.pulse)
				angle = b.orbit
			else
				angle = -t * 0.35
			end
			local turn = pivot * CFrame.fromAxisAngle(Vector3.yAxis, angle) * pivot:Inverse()
			local lift = if group == "Orbit" then math.sin(t * 2.2) * 0.15 else 0
			for _, r in list do
				r.part.CFrame = (turn * r.cf) + up * lift
				if group == "Glow" then
					r.part.Transparency =
						math.clamp(r.transparency + 0.12 + 0.12 * math.sin(t * 2.4) - 0.3 * b.pulse, 0, 1)
				end
			end
		elseif group == "Needle" and b.needlePivot and b.needleAxis then
			local at = pivot:PointToWorldSpace(b.needlePivot :: Vector3)
			local axis = pivot:VectorToWorldSpace((b.needleAxis :: Vector3).Unit)
			local angle = math.rad(-40 + 110 * math.max(squash, b.pulse) + 6 * math.sin(t * 9))
			local swing = CFrame.new(at) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-at)
			for _, r in list do
				r.part.CFrame = swing * r.cf
			end
		end
	end
end

function SpringboardMotion.start()
	local camera = Workspace.CurrentCamera
	local lastScan = 0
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
