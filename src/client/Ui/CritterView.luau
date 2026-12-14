--[[
	CritterView: a critter's 3D model in a ViewportFrame, for the Critters menu's cards, pen
	slots, swap picker and the big rotatable model in the detail panel.

	Models come from ReplicatedStorage.CritterModels (CritterModels on the server shares them);
	a species with no model falls back to Puff. Mutation colours use CritterRoll.applyMutation
	(today it only knows Puff's parts, so other species show their normal colours; the card's
	mutation badge still says which mutation it is). ViewportFrames don't draw particles, so
	there are no sparkles here.

	CritterView.picture(species, mutation, opts?) -> ViewportFrame, Model?
	  opts.yaw: degrees to turn the model (default -20, a three-quarter view)
	  opts.fill: how much of the frame the model's bounding sphere fills (default 0.95)
	  opts.lift: moves the model up the frame, as a fraction of its size (default 0)
	CritterView.setYaw(view, degrees): turns the model in a view made by picture().
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)

local CritterView = {}

type Opts = { yaw: number?, fill: number?, lift: number?, exact: boolean? }

local function template(species: string?): Model?
	local models = ReplicatedStorage:FindFirstChild("CritterModels")
	if not models then
		return nil
	end
	local found = (species and models:FindFirstChild(species)) or models:FindFirstChild("Puff")
	return if found and found:IsA("Model") then found else nil
end

-- view -> { model, base rotation, pivot position }
local turnable: { [ViewportFrame]: { model: Model, base: CFrame, center: Vector3 } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any

function CritterView.picture(species: string?, mutation: string?, opts: Opts?): (ViewportFrame, Model?)
	local o: Opts = opts or {}
	local view = Instance.new("ViewportFrame")
	view.Name = "Model"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(200, 200, 210)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.4, -1, 0.6)

	local source = template(species)
	if not source then
		return view, nil
	end
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif
			d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("ParticleEmitter")
			or d:IsA("Sparkles")
			or d:IsA("LayerCollector") -- name tags: a BillboardGui under PlayerGui still draws
			or d:IsA("ProximityPrompt")
		then
			d:Destroy()
		end
	end
	CritterRoll.applyMutation(model, mutation)

	-- Centre the model's box on the origin, facing the camera (-Z) like CatchReveal places it.
	local base = source:GetPivot().Rotation
	model:PivotTo(base)
	local box, size = model:GetBoundingBox()
	local center = box.Position
	model.Parent = view

	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	-- The bounding sphere of the box, so the model never leaves the frame while it turns.
	local radius = size.Magnitude / 2
	local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) / (o.fill or 0.95)
	local lift = (o.lift or 0) * radius * 2
	local target = center - Vector3.new(0, lift, 0)
	camera.CFrame = CFrame.lookAt(target + Vector3.new(0, radius * 0.35, -distance), target)
	camera.Parent = view
	view.CurrentCamera = camera

	turnable[view] = { model = model, base = base, center = center }
	CritterView.setYaw(view, o.yaw or -20)
	if o.exact then
		local lo, hi = CritterView.bounds(model)
		local mid = (lo + hi) / 2
		camera.FieldOfView = 6
		local dist = ((hi.Y - lo.Y) / 2) / math.tan(math.rad(3))
		camera.CFrame = CFrame.lookAt(mid - Vector3.new(0, 0, dist + (hi.Z - lo.Z) / 2), mid)
	end
	return view, model
end

-- The world-axis box around every part of a model.
function CritterView.bounds(model: Model): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local half = part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = part.CFrame:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						lo = lo:Min(p)
						hi = hi:Max(p)
					end
				end
			end
		end
	end
	return lo, hi
end

function CritterView.extent(species: string?, yaw: number): Vector3
	local view = CritterView.picture(species, nil, { yaw = yaw })
	local entry = turnable[view]
	local size = Vector3.new(3, 3, 3)
	if entry then
		local lo, hi = CritterView.bounds(entry.model)
		size = hi - lo
	end
	view:Destroy()
	return size
end

function CritterView.setYaw(view: ViewportFrame, degrees: number)
	local entry = turnable[view]
	if not entry then
		return
	end
	-- Turn about the box's centre, so the model spins in place.
	local spin = CFrame.new(entry.center) * CFrame.Angles(0, math.rad(degrees), 0) * CFrame.new(-entry.center)
	entry.model:PivotTo(spin * entry.base)
end

return CritterView
