--[[
	ObbyKit: the reusable obby pieces zones are assembled from (design-plan.md §4 "Building zones:
	the obby piece kit"). This first version is data only: it lays pads out from a band name, so a
	zone made of kit pieces gets harder by swapping a piece's band, not by re-placing parts by hand.
	Layouts uses it; GrayboxBuilder builds the parts and audits every jump against the band it was
	declared with (GrayboxBuilder.auditZones).

	Bands (docs/jump-measurements.md "Recommended gap bands"). Each band sets the gap the kit uses
	(the middle of the band's range, edge to edge), the landing size, and the largest rise allowed
	at that gap:

	  Safe      gap 4,   landing 6x6 (5x5 or bigger), rise at most 4.5 at this gap
	  Standard  gap 5.5, landing 4x4,                  rise at most 2.5 (at +4 the band allows 5.5)
	  Tight     gap 7.5, landing 3x3,                  rise at most 2

	Pieces so far (the rest of the plan's ~10 come with the layers that need them):
	  jump    - one jump in a direction, onto a landing of the band's size
	  rest    - a rest pad (checkpoint, 6x6 or bigger), usually also a stray nook
	  ledge   - a spawn ledge (checkpoint) where a zone ends and the next one starts
	  nook    - a stray nook beside the path (Loop: a wide Safe pad, no detour)
	  wayDown - a one-way walkway off a spawn ledge that ends in a drop onto the ledge below
	            (GrayboxBuilder.buildWayDown). The drop is 9+ studs, higher than any jump, so
	            nobody can walk it back up as a shortcut.

	Sprint bands (layer 2 on, where sprint unlocks): a flat gap you clear with a sprinting run-up.
	Each needs a run-up of at least RunUp studs on the take-off pad along the jump, and the landing
	no higher than the take-off (down is fine). Reach: Safe up to 7, Standard 7-9.5, Tight 9.5-11.5.

	  SprintSafe      gap 6.5,  landing 6x6
	  SprintStandard  gap 8.5,  landing 4x4
	  SprintTight     gap 10.5, landing 3x3

	Beams (layer 2's string bridges): a 2-stud-wide plank you walk across between two rooftops,
	flush with both (no gap, no step). `cursor.beam` lays one and `cursor.walk` steps off it onto
	the next roof; both are band "Beam", which the audit checks as a walk (touching, level).

	Double-jump bands (layer 3 on, where double jump unlocks): a gap or a rise no single jump clears
	(a walking jump ends at 8.7 flat and 7.2 up). Walking reach with one air jump at the top of the
	first is ~14.8 flat, 13.9 at +4, 12.8 at +8 and 12 at +10 (theory, docs/layer3-rainbow-rafters.md);
	each band keeps 2.5+ under that. DoubleSafe doubles as the "high step": a short gap with +8 or so.

	  DoubleSafe      gap 8.5,  landing 6x6, rise at most 9
	  DoubleStandard  gap 10,   landing 5x5, rise at most 10
	  DoubleTight     gap 12.5, landing 4x4, rise at most 10

	Prism bridges (layer 3): a beam of light laid with `cursor.prism`, crossed like a string bridge
	but only solid part of the time. Pads carry `prism` = "A" or "B"; the two groups blink in turn
	(Config.PrismBridge, src/client/Movement/PrismBridges).

	Rides (floor 1's climbs, src/shared/MeadowClimbs; layer 4's drums, `cursor.toss`): something carries
	you to the pad. "Toss" is where a bounce cloud or a drum throws you, "Wheel" the pad you jump to off the mill wheel. The audit checks
	their numbers, not a gap.

	Pads can be turned (`yaw`, radians about the vertical; MeadowClimbs lays pads round a cliff). `gap`,
	`toLocal`, `toWorld` and `bounds` below allow for that.

	Directions are compass words: N is -Z (away from the plaza), S is +Z, E is +X, W is -X.
]]

local ObbyKit = {}

export type Band =
	"Safe"
	| "Standard"
	| "Tight"
	| "SprintSafe"
	| "SprintStandard"
	| "SprintTight"
	| "Beam"
	| "DoubleSafe"
	| "DoubleStandard"
	| "DoubleTight"
	| "Toss"
	| "Wheel"

export type Pad = {
	name: string,
	x: number,
	z: number,
	sx: number,
	sz: number,
	yaw: number?,
	top: number,
	color: string?,
	band: Band?, -- the band of the jump that lands on this pad
	from: string?, -- the pad that jump starts from
	checkpoint: boolean?,
	nook: boolean?,
	zone: string?,
	bottom: number?, -- a rooftop: a solid block down to this height (its street)
	beam: boolean?, -- a string bridge
	prism: string?, -- a prism bridge: which group it blinks with, "A" or "B"
	look: string?, -- layers 3 and 4: how RafterBuilder and ThunderBuilder dress it
	hopTo: Vector3?, -- it throws you to this point, the top middle of the next pad (band Toss)
}

ObbyKit.Bands = {
	Safe = { gap = 4, landing = 6, maxRise = 4.5, minGap = 2, maxGap = 5, minLanding = 5 },
	Standard = { gap = 5.5, landing = 4, maxRise = 2.5, minGap = 5, maxGap = 7, minLanding = 4 },
	Tight = { gap = 7.5, landing = 3, maxRise = 2, minGap = 7, maxGap = 8.5, minLanding = 3 },
	SprintSafe = { gap = 6.5, landing = 6, maxRise = 0, minGap = 5, maxGap = 7, minLanding = 5, sprint = true },
	SprintStandard = { gap = 8.5, landing = 4, maxRise = 0, minGap = 7, maxGap = 9.5, minLanding = 4, sprint = true },
	SprintTight = { gap = 10.5, landing = 3, maxRise = 0, minGap = 9.5, maxGap = 11.5, minLanding = 3, sprint = true },
	DoubleSafe = { gap = 8.5, landing = 6, maxRise = 9, minGap = 2, maxGap = 9.5, minLanding = 6, double = true },
	DoubleStandard = { gap = 10, landing = 5, maxRise = 10, minGap = 2, maxGap = 12, minLanding = 5, double = true },
	DoubleTight = { gap = 12.5, landing = 4, maxRise = 10, minGap = 2, maxGap = 14, minLanding = 4, double = true },
	-- A walk, not a jump: onto or off a string bridge.
	Beam = { gap = 0, landing = 2, maxRise = 0, minGap = 0, maxGap = 0, minLanding = 2, walk = true },
	Toss = { gap = 0, landing = 8, maxRise = 36, minGap = 15, maxGap = 80, minLanding = 8, ride = true },
	Wheel = { gap = 0, landing = 8, maxRise = 36, minGap = 0, maxGap = 80, minLanding = 8, ride = true },
}

-- Sprint gaps need this much run-up (studs) on the take-off pad, along the jump.
ObbyKit.RunUp = 6

-- The largest rise each band allows for a given flat gap (jump-measurements.md table: the Up +2 /
-- +4 / +5 columns), used by the audit. A gap under the band's limit at that rise passes.
--
-- Safe's +4.5 row (layer 2's half-storey rooftop steps) keeps the band's own margin: the measured
-- edge-jump limit there is ~7.75 (between +4's 8.0 and +5's 7.5), and Safe keeps 4.5 under it.
-- Sprint bands are flat (a sprint gap never climbs); a jump down is fine.
ObbyKit.MaxGapAtRise = {
	Safe = { { 0, 5 }, { 2, 4.5 }, { 4, 4 }, { 4.5, 3.25 } },
	SprintSafe = { { 0, 7 }, { 0.05, 7 } },
	SprintStandard = { { 0, 9.5 }, { 0.05, 9.5 } },
	SprintTight = { { 0, 11.5 }, { 0.05, 11.5 } },
	DoubleSafe = { { 0, 9.5 }, { 4, 8.5 }, { 8, 6.5 }, { 9, 5.5 } },
	DoubleStandard = { { 0, 12 }, { 4, 11 }, { 8, 9.5 }, { 10, 8.5 } },
	DoubleTight = { { 0, 13 }, { 4, 12.5 }, { 8, 11 }, { 10, 10 } },
	Beam = { { 0, 0.05 }, { 0.05, 0.05 } },
	Standard = { { 0, 7 }, { 2, 6 }, { 4, 5.5 }, { 5, 4.5 } },
	Tight = { { 0, 8.5 }, { 2, 7 }, { 4, 6.5 }, { 5, 6 } },
}

local DIRS = {
	N = Vector3.new(0, 0, -1),
	S = Vector3.new(0, 0, 1),
	E = Vector3.new(1, 0, 0),
	W = Vector3.new(-1, 0, 0),
}
ObbyKit.Dirs = DIRS

-- World x, z (as a Vector3 at y 0) of a point `along` and `across` a pad's own axes from its middle.
function ObbyKit.toWorld(pad, along: number, across: number): Vector3
	local yaw = pad.yaw or 0
	local c, s = math.cos(yaw), math.sin(yaw)
	return Vector3.new(pad.x + along * c + across * s, 0, pad.z - along * s + across * c)
end

-- The other way: how far along and across the pad world x, z is from its middle.
function ObbyKit.toLocal(pad, x: number, z: number): (number, number)
	local yaw = pad.yaw or 0
	local c, s = math.cos(yaw), math.sin(yaw)
	local dx, dz = x - pad.x, z - pad.z
	return dx * c - dz * s, dx * s + dz * c
end

local function corners(pad): { Vector3 }
	local hx, hz = pad.sx / 2, pad.sz / 2
	return {
		ObbyKit.toWorld(pad, -hx, -hz),
		ObbyKit.toWorld(pad, hx, -hz),
		ObbyKit.toWorld(pad, hx, hz),
		ObbyKit.toWorld(pad, -hx, hz),
	}
end

-- The straight box round a pad, seen from above.
function ObbyKit.bounds(pad): { minX: number, maxX: number, minZ: number, maxZ: number }
	local b = { minX = math.huge, maxX = -math.huge, minZ = math.huge, maxZ = -math.huge }
	for _, p in corners(pad) do
		b.minX, b.maxX = math.min(b.minX, p.X), math.max(b.maxX, p.X)
		b.minZ, b.maxZ = math.min(b.minZ, p.Z), math.max(b.maxZ, p.Z)
	end
	return b
end

-- The gap between two pads seen from above, either of them turned. 0 if they touch or overlap (a
-- corner of one inside the other; pads never cross without that).
function ObbyKit.gap(a, b): number
	local best = math.huge
	for _, pair in { { a, b }, { b, a } } do
		local pad = pair[1]
		for _, p in corners(pair[2]) do
			local x, z = ObbyKit.toLocal(pad, p.X, p.Z)
			local dx, dz = math.max(math.abs(x) - pad.sx / 2, 0), math.max(math.abs(z) - pad.sz / 2, 0)
			best = math.min(best, math.sqrt(dx * dx + dz * dz))
		end
	end
	return best
end

-- The largest gap `band` allows at `rise` (linear between the table's rows; nil above its last row).
function ObbyKit.maxGapFor(band: Band, rise: number): number?
	local rows = ObbyKit.MaxGapAtRise[band]
	if rise <= rows[1][1] then
		return rows[1][2]
	end
	for i = 1, #rows - 1 do
		local a, b = rows[i], rows[i + 1]
		if rise <= b[1] then
			return a[2] + (b[2] - a[2]) * (rise - a[1]) / (b[1] - a[1])
		end
	end
	return nil
end

--[[
	A course cursor: starts on a pad and places each next pad one band-gap away in a direction.

	options (all optional):
	  size   = { sx, sz }  the landing's footprint (default: the band's landing, square)
	  gap    = number      override the band's gap
	  cross  = number      the landing's center on the cross axis (default: lined up with the pad
	                       the jump starts from)
	  color  = string      GrayboxBuilder color key
]]
function ObbyKit.course(start: Pad, zone: string?)
	local cursor = { pads = {} :: { Pad }, last = start, zone = zone }

	local function place(name: string, dir: string, band: Band, rise: number, options: { [string]: any }?): Pad
		local opts = options or {}
		local spec = ObbyKit.Bands[band]
		local d = DIRS[dir]
		assert(d, "unknown direction " .. tostring(dir))
		local size = opts.size or { spec.landing, spec.landing }
		local gap = opts.gap or spec.gap
		if spec.walk then
			gap = 0
			rise = 0
		end
		local from = cursor.last
		local pad: Pad = {
			name = name,
			x = from.x,
			z = from.z,
			sx = size[1],
			sz = size[2],
			top = from.top + rise,
			color = opts.color,
			band = band,
			from = from.name,
			zone = cursor.zone,
			bottom = opts.bottom,
			beam = opts.beam,
			prism = opts.prism,
			look = opts.look,
		}
		if d.X ~= 0 then
			pad.x = from.x + d.X * (from.sx / 2 + gap + pad.sx / 2)
			pad.z = opts.cross or from.z
		else
			pad.z = from.z + d.Z * (from.sz / 2 + gap + pad.sz / 2)
			pad.x = opts.cross or from.x
		end
		table.insert(cursor.pads, pad)
		cursor.last = pad
		return pad
	end

	-- One jump onto a landing of the band's size.
	function cursor.jump(name: string, dir: string, band: Band, rise: number, options: { [string]: any }?): Pad
		local opts = table.clone(options or {})
		opts.color = opts.color or "climb"
		return place(name, dir, band, rise, opts)
	end

	-- A string bridge: a 2-stud-wide beam `length` long, flush with the pad it leaves (band Beam).
	function cursor.beam(name: string, dir: string, length: number, options: { [string]: any }?): Pad
		local opts = table.clone(options or {})
		opts.size = if DIRS[dir].X ~= 0 then { length, 2 } else { 2, length }
		opts.color = opts.color or "beam"
		opts.beam = true
		return place(name, dir, "Beam", 0, opts)
	end

	-- A prism bridge: a beam of light 4 wide, in blink group "A" or "B" (band Beam). Step off it with
	-- `walk`, like a string bridge.
	function cursor.prism(name: string, dir: string, length: number, group: string): Pad
		return place(name, dir, "Beam", 0, {
			size = if DIRS[dir].X ~= 0 then { length, 4 } else { 4, length },
			color = "prism",
			beam = true,
			prism = group,
		})
	end

	-- Off a string bridge onto the next pad, level with it (band Beam).
	function cursor.walk(name: string, dir: string, options: { [string]: any }?): Pad
		local opts = table.clone(options or {})
		opts.color = opts.color or "climb"
		return place(name, dir, "Beam", 0, opts)
	end

	-- Thrown from the pad the cursor is on (it becomes a Bouncer: `hopTo`) onto one `gap` studs away and
	-- `rise` higher (band Toss). `checkpoint = true` makes the landing one.
	function cursor.toss(name: string, dir: string, gap: number, rise: number, options: { [string]: any }?): Pad
		local opts = table.clone(options or {})
		opts.gap = gap
		opts.color = opts.color or "climb"
		local from = cursor.last
		local pad = place(name, dir, "Toss", rise, opts)
		from.hopTo = Vector3.new(pad.x, pad.top, pad.z)
		pad.checkpoint = opts.checkpoint
		return pad
	end

	-- A rest pad: a checkpoint, 6x6 or bigger, and a stray nook unless `nook = false`.
	function cursor.rest(name: string, dir: string, band: Band, rise: number, options: { [string]: any }?): Pad
		local opts = table.clone(options or {})
		opts.size = opts.size or { 8, 8 }
		opts.color = opts.color or "rest"
		assert(opts.size[1] >= 6 and opts.size[2] >= 6, "rest pads are 6x6 or bigger")
		local pad = place(name, dir, band, rise, opts)
		pad.checkpoint = true
		pad.nook = opts.nook ~= false
		return pad
	end

	-- A spawn ledge: a checkpoint where the zone ends.
	function cursor.ledge(name: string, dir: string, band: Band, rise: number, options: { [string]: any }?): Pad
		local opts = table.clone(options or {})
		opts.size = opts.size or { 14, 12 }
		opts.color = opts.color or "ledge"
		local pad = place(name, dir, band, rise, opts)
		pad.checkpoint = true
		return pad
	end

	return cursor
end

-- A stray nook beside `pad` (not on the route): a wide Safe-band pad at the same height, `gap`
-- studs off its side in `dir`.
function ObbyKit.nook(name: string, pad: Pad, dir: string, zone: string, options: { [string]: any }?): Pad
	local opts = options or {}
	local d = DIRS[dir]
	local size = opts.size or { 6, 6 }
	local gap = opts.gap or 2
	local nook: Pad = {
		name = name,
		x = pad.x,
		z = pad.z,
		sx = size[1],
		sz = size[2],
		top = pad.top + (opts.rise or 0),
		color = "nook",
		band = "Safe",
		from = pad.name,
		nook = true,
		zone = zone,
	}
	if d.X ~= 0 then
		nook.x = pad.x + d.X * (pad.sx / 2 + gap + nook.sx / 2)
	else
		nook.z = pad.z + d.Z * (pad.sz / 2 + gap + nook.sz / 2)
	end
	return nook
end

return ObbyKit
