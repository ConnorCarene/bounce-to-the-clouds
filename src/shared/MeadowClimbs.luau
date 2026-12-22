--[[
	MeadowClimbs: floor 1's two cliff climbs, as data (docs/floor1-climbs.md). Layouts.Layer1 calls
	`build` once per cliff; GrayboxBuilder.buildClimbs builds the parts, ClimbDresser their look.

	  Spur    Daisy (100) to Windmill (300): farm bits propped on the cliff. Hay bales and planks, two
	          bounce clouds, then a ride up the mill wheel.
	  Summit  Windmill (300) to Hilltop (500): rock ledges and logs out over the lake, a double cloud
	          toss, pink clouds that give way under you, and castle steps to the top.

	Both go up in three sweeps round the cliff: out one way (A), back across the face and past the
	gate on the other side (B), and home to the terrace on the lip (C).

	Pads lie along the cliff: local X runs round it (toward +angle), local Z points at its middle, so
	`yaw` is set and sx is the length along the climb. Angles are atan2(z, x) round the cliff's middle.

	A sweep is a list of steps, each { kind, rise, ... }:
	  jump    onto a pad `size` = { along, across }, `out` studs off the rock, `look` for ClimbDresser
	  rest    a rest pad: checkpoint
	  beam    a 2-wide beam `length` long, level with the pad it leaves; `walk` steps off its far end
	  cloud   a jump onto a bounce cloud; the `toss` after it is where the cloud throws you
	  puff    a jump onto a cloud that gives way after a moment (Config.PuffStones)
	  wheel   from the pad before it, up the mill wheel, to a rest pad above it
	A toss has no numbers: the climb has to end exactly at its terrace, so all the tosses share the
	height the steps leave over, and the ones marked `free` stretch to take up the slack round the cliff.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObbyKit = require(ReplicatedStorage.Shared.ObbyKit)

local MeadowClimbs = {}

type Step = { [any]: any }

-- The gap each band leaves at a rise: the usual one, less where a higher step needs it.
local function gapFor(band: string, rise: number): number
	local spec = ObbyKit.Bands[band]
	local limit = ObbyKit.maxGapFor(band :: any, rise)
	assert(limit, band .. " can't rise " .. rise)
	return math.max(spec.minGap, math.min(spec.gap, limit - 0.25))
end

-- The mill wheel. Eight platforms ride round it and stay level. You step on low on the near side and
-- off high on the same side: a quarter turn, about 4.5 seconds. The pads stand just outside the
-- circle the platforms sweep.
local WHEEL = {
	radius = 24,
	platforms = 8,
	platform = 7, -- square
	speed = 20, -- degrees a second
	boardAt = 225, -- degrees: where a platform is level with the boarding pad
	exitAt = 150, -- and about where you jump off
	boardGap = 4,
	exitClear = 0.7,
	exitRise = 1, -- the exit pad over a platform at exitAt
}
MeadowClimbs.Wheel = WHEEL

local function wheelNumbers()
	local r, half = WHEEL.radius, WHEEL.platform / 2
	local board, exit = math.rad(WHEEL.boardAt), math.rad(WHEEL.exitAt)
	return {
		-- From the wheel's middle: the boarding pad's near edge and top, the exit pad's near edge and top.
		boardEdge = r * math.cos(board) - half - WHEEL.boardGap,
		boardTop = r * math.sin(board),
		exitEdge = -(r + half + WHEEL.exitClear),
		exitTop = r * math.sin(exit) + WHEEL.exitRise,
	}
end

-- Lays a climb out. `spec`: prefix, zone, cliff { x, z, r }, gate and ledge (pads), sweeps.
-- Returns { pads, wheel?, rests } with `ledge` given its `from` and `band`.
function MeadowClimbs.build(spec)
	local cliff = spec.cliff
	local totalRise = spec.ledge.top - spec.gate.top

	-- What the tosses have to add up to.
	local stepRise, tosses, free = 0, 0, 0
	local wheel = wheelNumbers()
	for _, sweep in spec.sweeps do
		for _, step in sweep do
			if step[1] == "toss" then
				tosses += 1
				free += if step.free then 1 else 0
			elseif step[1] == "wheel" then
				stepRise += wheel.exitTop - wheel.boardTop
			else
				stepRise += step[2] or 0
			end
		end
	end
	local tossRise = (totalRise - stepRise - spec.lastRise) / tosses
	assert(
		tossRise >= 15 and tossRise <= 36,
		string.format("%s: each toss would rise %.1f, change the steps", spec.prefix, tossRise)
	)

	local function angleOf(pad): number
		return math.atan2(pad.z - cliff.z, pad.x - cliff.x)
	end

	-- One go, with the free tosses `slack` radians longer than usual between them.
	local function lay(slack: number)
		local out = { pads = {}, rests = {}, wheel = nil :: any }
		local last = spec.gate
		local angle = angleOf(spec.gate)
		local n = 0

		local function add(kind: string, pad)
			n += 1
			pad.name = string.format("%s%02d_%s", spec.prefix, n, kind)
			pad.from = last.name
			pad.zone = spec.zone
			pad.climb = true
			table.insert(out.pads, pad)
			last = pad
			return pad
		end
		-- A pad at `a` round the cliff, its near side `off` the rock.
		local function at(a: number, size, off: number, top: number)
			local r = cliff.r + off + size[2] / 2
			return {
				x = cliff.x + r * math.cos(a),
				z = cliff.z + r * math.sin(a),
				yaw = math.atan2(-math.cos(a), -math.sin(a)),
				sx = size[1],
				sz = size[2],
				top = top,
			}
		end
		-- The pad `gap` from the last one, going round in `dir`.
		local function beside(dir: number, size, off: number, rise: number, gap: number)
			local near, far = 0, 0.6
			for _ = 1, 30 do
				local mid = (near + far) / 2
				if ObbyKit.gap(last, at(angle + dir * mid, size, off, 0)) < gap then
					near = mid
				else
					far = mid
				end
			end
			angle += dir * far
			return at(angle, size, off, last.top + rise)
		end
		-- The pad straight on from the last one: `along` its length, same yaw.
		local function straight(dir: number, size, gap: number, rise: number, across: number?)
			local d = dir * (last.sx / 2 + gap + size[1] / 2)
			local p = ObbyKit.toWorld(last, d, across or 0)
			return { x = p.X, z = p.Z, yaw = last.yaw, sx = size[1], sz = size[2], top = last.top + rise }
		end

		for s, sweep in spec.sweeps do
			local dir = if s == 2 then 1 else -1
			for _, step in sweep do
				local kind, rise = step[1], step[2] or 0
				local size = step.size or { 6, 6 }
				local off = step.out or 3
				local band = step.band or "Safe"
				local pad
				if kind == "beam" then
					pad = straight(dir, { step.length, 2 }, 0, 0)
					pad.band, pad.beam, pad.look = "Beam", true, step.look or "log"
				elseif kind == "walk" then
					pad = straight(dir, size, 0, 0)
					pad.band, pad.look = "Beam", step.look
				elseif kind == "toss" then
					angle += dir * (math.rad(step.arc) + (if step.free then slack / free else 0))
					pad = at(angle, size, off, last.top + tossRise)
					pad.band, pad.look = "Toss", step.look
					last.hopTo = Vector3.new(pad.x, pad.top, pad.z)
					if step.rest then
						pad.checkpoint = true
					end
					if step.cloud then
						pad.look = "cloud"
					end
				elseif kind == "wheel" then
					-- In the boarding pad's frame, with the wheel on ahead: the sweep that got here went the
					-- other way.
					local ahead = -dir
					local middle = ahead * (last.sx / 2 - wheel.boardEdge)
					local hub = ObbyKit.toWorld(last, middle, 0)
					out.wheel = {
						x = hub.X,
						y = last.top - wheel.boardTop,
						z = hub.Z,
						yaw = last.yaw,
						dir = ahead,
						board = last.name,
					}
					local p = ObbyKit.toWorld(last, middle + ahead * (wheel.exitEdge - size[1] / 2), 0)
					pad = {
						x = p.X,
						z = p.Z,
						yaw = last.yaw,
						sx = size[1],
						sz = size[2],
						top = out.wheel.y + wheel.exitTop,
						band = "Wheel",
						look = "rest",
						checkpoint = true,
					}
				else
					local gap = step.gap or gapFor(band, rise)
					pad = beside(dir, size, off, rise, gap)
					pad.band = band
					pad.look = if kind == "jump" then step.look else kind
					pad.puff = kind == "puff" or nil
					pad.checkpoint = kind == "rest" or nil
				end
				pad.color = pad.look
				-- Wood is thinner than a floating pad's usual 3 studs.
				if pad.look == "plank" or pad.look == "rest" then
					pad.bottom = pad.top - 1.2
				end
				add((string.gsub(pad.look, "^%l", string.upper)), pad)
				if pad.checkpoint then
					table.insert(out.rests, pad)
				end
				if pad.yaw then
					angle = angleOf(pad)
				end
			end
		end
		return out, last, angle
	end

	-- Stretching the free tosses turns everything after them round the cliff by as much, so a few
	-- corrections put the last pad exactly one jump from the terrace.
	local band = spec.lastBand or "Standard"
	local gap = gapFor(band, spec.lastRise)
	local slack = 0
	local best, last
	for _ = 1, 12 do
		local angle
		best, last, angle = lay(slack)
		-- Where the last pad should be: on the C sweep's side of the terrace, `gap` from it.
		local home = angleOf(spec.ledge)
		local near, far = 0, 0.6
		for _ = 1, 30 do
			local mid = (near + far) / 2
			local probe = table.clone(last)
			local r = math.sqrt((last.x - cliff.x) ^ 2 + (last.z - cliff.z) ^ 2)
			probe.x = cliff.x + r * math.cos(home + mid)
			probe.z = cliff.z + r * math.sin(home + mid)
			probe.yaw = math.atan2(-math.cos(home + mid), -math.sin(home + mid))
			if ObbyKit.gap(spec.ledge, probe) < gap then
				near = mid
			else
				far = mid
			end
		end
		local miss = (home + far) - angle
		miss = (miss + math.pi) % (2 * math.pi) - math.pi
		if math.abs(miss) < 1e-5 then
			break
		end
		slack += miss
	end
	spec.ledge.from = last.name
	spec.ledge.band = band
	return best
end

-- The Spur: Daisy to Windmill. Safe with some Standard; nothing here is Tight.
MeadowClimbs.Spur = {
	prefix = "Spur",
	zone = "Spur",
	lastRise = 3,
	sweeps = {
		{ -- A: east along the foot of the cliff
			{ "jump", 3, out = 17, look = "hay" },
			{ "jump", 3, out = 10, look = "hay" },
			{ "jump", 3, out = 5, look = "hay" },
			{ "jump", 2, size = { 10, 5 }, look = "plank" },
			{ "jump", 3.5, look = "hay" },
			{ "jump", 3.5, out = 5, look = "hay" },
			{ "beam", length = 12, look = "log" },
			{ "walk", size = { 7, 6 }, look = "plank" },
			{ "jump", 3.5, look = "hay" },
			{ "jump", 3.5, out = 5, look = "hay" },
			{ "rest", 3, size = { 9, 8 } },
			{ "cloud", 1, size = { 8, 8 }, out = 4 },
		},
		{ -- B: back west across the whole face, over the gate
			{ "toss", size = { 10, 8 }, look = "plank", arc = 17, free = true },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "plank" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, out = 5, look = "hay" },
			{ "jump", 2, band = "Standard", size = { 5, 5 }, look = "plank" },
			{ "beam", length = 14, look = "log" },
			{ "walk", size = { 6, 6 }, look = "plank" },
			{ "jump", 4, look = "hay" },
			{ "jump", 4, out = 5, look = "hay" },
			{ "rest", 2.5, band = "Standard", size = { 9, 8 } },
			{ "cloud", 1, size = { 8, 8 }, out = 4 },
			{ "toss", size = { 10, 8 }, look = "plank", arc = 11 },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, out = 5, look = "hay" },
			{ "jump", 3, band = "Standard", size = { 4, 5 }, look = "plank" },
			{ "jump", 3, band = "Standard", size = { 4, 5 }, out = 5, look = "plank" },
			{ "jump", 3.5, look = "hay" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "hay" },
			{ "jump", 4, size = { 6, 6 }, look = "plank" },
			{ "rest", 3, size = { 10, 8 }, out = 4 },
		},
		{ -- C: up the mill wheel, then home
			{ "wheel", size = { 9, 8 } },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "plank" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, out = 5, look = "hay" },
			{ "jump", 2.5, band = "Standard", size = { 4, 5 }, look = "plank" },
			{ "beam", length = 12, look = "log" },
			{ "walk", size = { 6, 6 }, look = "plank" },
			{ "jump", 3.5, band = "Standard", size = { 5, 5 }, look = "hay" },
			{ "jump", 3, band = "Standard", size = { 4, 5 }, out = 5, look = "plank" },
			{ "jump", 3.5, look = "hay" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "plank" },
			{ "jump", 4, out = 5, look = "hay" },
			{ "jump", 4, look = "plank" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "hay" },
		},
	},
}

-- The Summit: Windmill to Hilltop. Mostly Standard, smaller pads, longer between rests.
MeadowClimbs.Summit = {
	prefix = "Summit",
	zone = "Summit",
	lastRise = 3,
	sweeps = {
		{ -- A: west, out over the lake
			{ "jump", 3, out = 17, size = { 6, 6 }, look = "rock" },
			{ "jump", 3, band = "Standard", out = 9, size = { 5, 5 }, look = "rock" },
			{ "jump", 3, band = "Standard", out = 4, size = { 5, 5 }, look = "rock" },
			{ "jump", 3.5, band = "Standard", size = { 4, 5 }, look = "rock" },
			{ "beam", length = 14, look = "log" },
			{ "walk", size = { 5, 5 }, look = "rock" },
			{ "jump", 3.5, band = "Standard", size = { 5, 4 }, out = 5, look = "rock" },
			{ "jump", 3, band = "Standard", size = { 4, 4 }, look = "rock" },
			{ "rest", 2.5, band = "Standard", size = { 9, 8 } },
			{ "jump", 3.5, band = "Standard", size = { 5, 4 }, look = "rock" },
			{ "beam", length = 10, look = "log" },
			{ "walk", size = { 4, 5 }, look = "rock" },
			{ "jump", 0, band = "Standard", size = { 4, 5 }, gap = 6.5, look = "rock" },
			{ "beam", length = 10, look = "log" },
			{ "walk", size = { 4, 5 }, look = "rock" },
			{ "jump", 3.5, band = "Standard", size = { 5, 5 }, look = "rock" },
			{ "rest", 3, band = "Standard", size = { 9, 8 } },
			{ "cloud", 1, size = { 8, 8 }, out = 5 },
		},
		{ -- B: two clouds in a row, then the pink clouds back across the face
			{ "toss", size = { 9, 9 }, out = 6, arc = 22, free = true, cloud = true },
			{ "toss", size = { 11, 9 }, out = 5, arc = 22, free = true, look = "rest", rest = true },
			{ "puff", 2.5, size = { 7, 7 }, out = 4 },
			{ "puff", 2.5, size = { 7, 7 }, out = 7 },
			{ "puff", 2.5, size = { 7, 7 }, out = 4 },
			{ "puff", 2.5, size = { 7, 7 }, out = 7 },
			{ "jump", 3, size = { 6, 6 }, look = "rock" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "rock" },
			{ "beam", length = 14, look = "log" },
			{ "walk", size = { 5, 5 }, look = "rock" },
			{ "rest", 3, band = "Standard", size = { 9, 8 } },
			{ "jump", 3, band = "Standard", size = { 4, 5 }, look = "rock" },
			{ "jump", 3.5, band = "Standard", size = { 4, 4 }, out = 5, look = "rock" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "rock" },
			{ "puff", 3, size = { 7, 7 }, out = 6 },
			{ "puff", 3, size = { 7, 7 }, out = 4 },
			{ "puff", 3, size = { 7, 7 }, out = 6 },
			{ "rest", 2, size = { 9, 8 }, out = 4 },
			{ "cloud", 1, size = { 8, 8 }, out = 5 },
		},
		{ -- C: the castle steps
			{ "toss", size = { 10, 8 }, look = "rest", arc = 11, rest = true },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "castle" },
			{ "jump", 3, band = "Standard", size = { 4, 5 }, out = 5, look = "castle" },
			{ "jump", 3.5, band = "Standard", size = { 5, 5 }, look = "castle" },
			{ "jump", 3, band = "Standard", size = { 4, 4 }, out = 5, look = "castle" },
			{ "jump", 0, band = "Standard", size = { 5, 5 }, gap = 6.5, look = "castle" },
			{ "jump", 4, size = { 6, 6 }, look = "castle" },
			{ "jump", 4, size = { 6, 6 }, look = "castle" },
			{ "jump", 4, size = { 6, 6 }, look = "castle" },
			{ "jump", 3, band = "Standard", size = { 5, 5 }, look = "castle" },
		},
	},
}

-- Checks ----------------------------------------------------------------------------------------------

local GRAVITY = 196.2
local STAND = 3.4 -- the root over the feet
local HEAD = 5.5 -- the top of the head over the feet
local JUMP = 7.2

-- How fast a bounce cloud throws you up to reach `rise` higher (client Bouncers.arc's own minimum).
function MeadowClimbs.tossSpeed(rise: number): number
	return math.sqrt(2 * GRAVITY * rise) + 8
end

-- Problems in a laid-out climb, as text:
--   - a pad low over another (no headroom to stand and jump), or in the rock
--   - a toss whose arc runs into the rock or a pad
--   - a jump that skips three or more pads and that a Standard jump could make
function MeadowClimbs.check(climb, cliff, gate, ledge): { string }
	local problems = {}
	local all = { gate, table.unpack(climb.pads) }
	table.insert(all, ledge)
	local index = {}
	for i, pad in all do
		index[pad.name] = i
	end
	-- The space the mill wheel's seats sweep, with a rider's height over them.
	local w = climb.wheel
	for _, pad in if w then all else {} do
		local u, across = ObbyKit.toLocal({ x = w.x, z = w.z, yaw = w.yaw }, pad.x, pad.z)
		local half = WHEEL.platform / 2
		local beside = math.max(math.abs(u) - pad.sx / 2, 0)
		-- The highest and lowest a seat gets while it's over or under the pad.
		local reach = WHEEL.radius ^ 2 - math.max(beside - half, 0) ^ 2
		if
			reach > 0
			and beside < WHEEL.radius + half
			and math.abs(across) < (pad.sz + WHEEL.platform) / 2 + 1
			and pad.top > w.y - math.sqrt(reach) - 1
			and pad.top - 3 < w.y + math.sqrt(reach) + HEAD
			and pad.name ~= w.board
		then
			table.insert(problems, pad.name .. " is in the mill wheel's way")
		end
	end
	for i, a in all do
		if a.climb and math.sqrt((a.x - cliff.x) ^ 2 + (a.z - cliff.z) ^ 2) - a.sz / 2 < cliff.r + 2.4 then
			table.insert(problems, a.name .. " is in the rock")
		end
		for j = i + 1, #all do
			local b = all[j]
			local gap, up = ObbyKit.gap(a, b), b.top - a.top
			-- (3 is a pad's thickness.)
			if j > i + 1 and gap < 1 and math.abs(up) < JUMP + HEAD + 3 then
				table.insert(problems, string.format("%s is %.1f from under %s", a.name, up, b.name))
			end
			local reach = up <= JUMP and ObbyKit.maxGapFor("Standard", math.min(up, 5))
			if j >= i + 3 and reach and gap <= reach then
				table.insert(problems, string.format("%s to %s skips %d pads", a.name, b.name, j - i - 1))
			end
		end
		if a.hopTo then
			local b = all[i + 1]
			local rise = b.top - a.top
			local up = MeadowClimbs.tossSpeed(rise)
			local time = (up + math.sqrt(up * up - 2 * GRAVITY * rise)) / GRAVITY
			for k = 1, 60 do
				local t = time * k / 60
				local x, z = a.x + (b.x - a.x) * k / 60, a.z + (b.z - a.z) * k / 60
				local feet = a.top + up * t - GRAVITY * t * t / 2
				if math.sqrt((x - cliff.x) ^ 2 + (z - cliff.z) ^ 2) < cliff.r + 4 then
					table.insert(problems, a.name .. " tosses you into the rock")
					break
				end
				local hit
				for _, pad in all do
					local px, pz = ObbyKit.toLocal(pad, x, z)
					if
						pad ~= a
						and math.abs(px) < pad.sx / 2 + 1.2
						and math.abs(pz) < pad.sz / 2 + 1.2
						and feet < pad.top - 0.3
						and feet + HEAD > pad.top - 3
					then
						hit = pad
					end
				end
				if hit then
					table.insert(problems, string.format("%s tosses you into %s", a.name, hit.name))
					break
				end
			end
		end
	end
	return problems
end

return MeadowClimbs
