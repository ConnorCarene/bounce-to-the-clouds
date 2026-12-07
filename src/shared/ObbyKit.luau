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

	Directions are compass words: N is -Z (away from the plaza), S is +Z, E is +X, W is -X.
]]

local ObbyKit = {}

export type Band = "Safe" | "Standard" | "Tight"

export type Pad = {
	name: string,
	x: number,
	z: number,
	sx: number,
	sz: number,
	top: number,
	color: string?,
	band: Band?, -- the band of the jump that lands on this pad
	from: string?, -- the pad that jump starts from
	checkpoint: boolean?,
	nook: boolean?,
	zone: string?,
}

ObbyKit.Bands = {
	Safe = { gap = 4, landing = 6, maxRise = 4.5, minGap = 2, maxGap = 5, minLanding = 5 },
	Standard = { gap = 5.5, landing = 4, maxRise = 2.5, minGap = 5, maxGap = 7, minLanding = 4 },
	Tight = { gap = 7.5, landing = 3, maxRise = 2, minGap = 7, maxGap = 8.5, minLanding = 3 },
}

-- The largest rise each band allows for a given flat gap (jump-measurements.md table: the Up +2 /
-- +4 / +5 columns), used by the audit. A gap under the band's limit at that rise passes.
ObbyKit.MaxGapAtRise = {
	Safe = { { 0, 5 }, { 2, 4.5 }, { 4, 4 } },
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
