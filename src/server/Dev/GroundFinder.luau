--[[
	GroundFinder: finds open, flat ground and walkable routes on the built map, for the builders that put
	things on finished islands (Playground, SecretsBuilder). Studio-only developer tool.

	Call GroundFinder.ignore(list) first with what doesn't count: the builder's own folder, characters.
]]

local Workspace = game:GetService("Workspace")

local GroundFinder = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

function GroundFinder.ignore(list: { Instance })
	params.FilterDescendantsInstances = list
	overlap.FilterDescendantsInstances = list
end

-- The ground at x, z if it's within `slack` of height y, else nil.
function GroundFinder.groundAt(x: number, z: number, y: number, slack: number): Vector3?
	-- Start just over the tallest allowed ground, so caves work; anything overhead is the open check's job.
	local hit = Workspace:Raycast(Vector3.new(x, y + slack + 1, z), Vector3.new(0, -(2 * slack + 2), 0), params)
	return if hit and hit.Normal.Y > 0.8 and hit.Material ~= Enum.Material.Water then hit.Position else nil
end

-- The nearest place to (x, z) with `radius` of flat, open ground, at most `reach` studs away, `gap`
-- clear of every point in `avoid`, with nothing overhead for `height` studs (default 6).
function GroundFinder.findSpot(
	x: number,
	z: number,
	y: number,
	slack: number,
	radius: number,
	reach: number,
	avoid: { { at: Vector3, gap: number } },
	height: number?
): Vector3?
	local tall = height or 6
	for ring = 0, reach, 2 do
		local steps = if ring == 0 then 1 else math.ceil(ring * math.pi)
		for k = 1, steps do
			local a = k / steps * 2 * math.pi
			local px, pz = x + math.cos(a) * ring, z + math.sin(a) * ring
			local ground = GroundFinder.groundAt(px, pz, y, slack)
			local ok = ground ~= nil
			for i = 1, 6 do
				if not ok then
					break
				end
				local e = i / 6 * 2 * math.pi
				local edge = GroundFinder.groundAt(px + math.cos(e) * radius, pz + math.sin(e) * radius, y, slack)
				ok = edge ~= nil and math.abs(edge.Y - (ground :: Vector3).Y) < 1.6
			end
			if ok and ground then
				for _, other in avoid do
					if ((other.at - ground) * Vector3.new(1, 0, 1)).Magnitude < other.gap then
						ok = false
						break
					end
				end
				local box = CFrame.new(ground + Vector3.new(0, 2.2 + tall / 2, 0))
				if
					ok
					and #Workspace:GetPartBoundsInBox(box, Vector3.new(radius * 2, tall, radius * 2), overlap) == 0
				then
					return ground
				end
			end
		end
	end
	return nil
end

local CELL = 4 -- studs between the points a route is searched on
local MAX_STEP = 2.6 -- the most the ground may rise or fall between two of them
local MARGIN = 90 -- how far outside the box round its two ends a route may go
local BODY = Vector3.new(4, 4, 4)

-- A walkable route from `from` to `to` (ground points), as ground points CELL apart, or nil. It keeps to
-- ground within `slack` of height y with room for a character, `gap` clear of every point in `avoid`, and
-- never needs a jump.
function GroundFinder.route(
	from: Vector3,
	to: Vector3,
	y: number,
	slack: number,
	avoid: { { at: Vector3, gap: number } }?
): { Vector3 }?
	local cells: { [string]: Vector3 | false } = {}
	local lowX, highX = math.min(from.X, to.X) - MARGIN, math.max(from.X, to.X) + MARGIN
	local lowZ, highZ = math.min(from.Z, to.Z) - MARGIN, math.max(from.Z, to.Z) + MARGIN
	local function key(i: number, k: number): string
		return i .. "," .. k
	end
	local function cell(i: number, k: number): Vector3 | false
		local name = key(i, k)
		local known = cells[name]
		if known ~= nil then
			return known
		end
		local x, z = from.X + i * CELL, from.Z + k * CELL
		local result: Vector3 | false = false
		if x > lowX and x < highX and z > lowZ and z < highZ then
			local ground = GroundFinder.groundAt(x, z, y, slack)
			for _, other in avoid or {} do
				if ground and (other.at - ground).Magnitude < other.gap then
					ground = nil
				end
			end
			if ground then
				local box = CFrame.new(ground + Vector3.new(0, 1.8 + BODY.Y / 2, 0))
				if #Workspace:GetPartBoundsInBox(box, BODY, overlap) == 0 then
					result = ground
				end
			end
		end
		cells[name] = result
		return result
	end

	-- A* with a binary heap.
	type Node = { i: number, k: number, cost: number, guess: number, back: Node?, at: Vector3 }
	local heap: { Node } = {}
	local function push(node: Node)
		table.insert(heap, node)
		local n = #heap
		while n > 1 and heap[n // 2].guess > heap[n].guess do
			heap[n], heap[n // 2] = heap[n // 2], heap[n]
			n //= 2
		end
	end
	local function pop(): Node?
		local top = heap[1]
		local last = table.remove(heap)
		if #heap > 0 and last then
			heap[1] = last
			local n = 1
			while true do
				local least = n
				for child = 2 * n, 2 * n + 1 do
					if heap[child] and heap[child].guess < heap[least].guess then
						least = child
					end
				end
				if least == n then
					break
				end
				heap[n], heap[least] = heap[least], heap[n]
				n = least
			end
		end
		return top
	end

	local best: { [string]: number } = { [key(0, 0)] = 0 }
	push({ i = 0, k = 0, cost = 0, guess = 0, at = from })
	while true do
		local node = pop()
		if not node then
			return nil
		end
		if ((node.at - to) * Vector3.new(1, 0, 1)).Magnitude <= CELL then
			local points = { to }
			local walk: Node? = node
			while walk do
				table.insert(points, 1, walk.at)
				walk = walk.back
			end
			return points
		end
		if node.cost > (best[key(node.i, node.k)] or math.huge) then
			continue
		end
		for di = -1, 1 do
			for dk = -1, 1 do
				if di == 0 and dk == 0 then
					continue
				end
				local i, k = node.i + di, node.k + dk
				local at = cell(i, k)
				if not at or math.abs(at.Y - node.at.Y) > MAX_STEP then
					continue
				end
				-- Diagonals mustn't cut a corner.
				if di ~= 0 and dk ~= 0 and not (cell(node.i + di, node.k) and cell(node.i, node.k + dk)) then
					continue
				end
				local cost = node.cost + (at - node.at).Magnitude
				local name = key(i, k)
				if cost < (best[name] or math.huge) then
					best[name] = cost
					local guess = cost + ((at - to) * Vector3.new(1, 0, 1)).Magnitude
					push({ i = i, k = k, cost = cost, guess = guess, back = node, at = at })
				end
			end
		end
	end
end

return GroundFinder
