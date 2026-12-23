--[[
	DashTrack: the rules of a hoop dash (docs/secrets.md), run by the server to judge a run and by the
	player's own device to show it. Positions in, events out.

	  local run = DashTrack.new(track)
	  local event = run:step(position, now)

	Stand on the start pad: "ready". Leave it: "go", and the clock starts. Then every hoop in order:
	"hoop", and "done" at the last. "lost" if you run out of time or wander off. Going back to the pad
	gets you ready again. `run.next` is the hoop to go for and `run.seconds` the time of the last finish.
]]

local DashTrack = {}
DashTrack.__index = DashTrack

export type Track = {
	start: Vector3, -- the pad's middle, on the ground
	hoops: { Vector3 },
	padRadius: number,
	reach: number,
	limit: number, -- seconds
	lostDistance: number,
}

-- Distance from `p` to the segment a-b: a fast runner can cross a hoop between two checks.
local function segmentDistance(p, a, b): number
	local dx, dy, dz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
	local px, py, pz = p.X - a.X, p.Y - a.Y, p.Z - a.Z
	local length2 = dx * dx + dy * dy + dz * dz
	local t = if length2 > 0 then math.clamp((px * dx + py * dy + pz * dz) / length2, 0, 1) else 0
	local ex, ey, ez = px - dx * t, py - dy * t, pz - dz * t
	return math.sqrt(ex * ex + ey * ey + ez * ez)
end

local function onPad(track: Track, p): boolean
	local dx, dz = p.X - track.start.X, p.Z - track.start.Z
	local up = p.Y - track.start.Y
	return dx * dx + dz * dz <= track.padRadius ^ 2 and up > -2 and up < 9
end

-- The track of a built HoopDash model (SecretsBuilder), or nil if it isn't whole. `cfg` is
-- SecretsConfig.Dash.
function DashTrack.fromModel(model: Model, cfg: any, reach: number): Track?
	local pad = model:FindFirstChild("StartPad")
	local count = model:GetAttribute("Hoops")
	if not pad or not pad:IsA("BasePart") or type(count) ~= "number" or count < 1 then
		return nil
	end
	local hoops = {}
	for i = 1, count do
		local hoop = model:FindFirstChild(string.format("Hoop%02d", i))
		if not hoop or not hoop:IsA("BasePart") then
			return nil
		end
		table.insert(hoops, hoop.Position)
	end
	return {
		start = pad.Position,
		hoops = hoops,
		padRadius = cfg.PadRadius,
		reach = reach,
		limit = (model:GetAttribute("Bronze") or 60) * cfg.Grace,
		lostDistance = cfg.LostDistance,
	}
end

function DashTrack.new(track: Track)
	return setmetatable({
		track = track,
		state = "idle", -- "idle", "ready" or "running"
		next = 1,
		startedAt = 0,
		seconds = 0,
		last = nil :: Vector3?,
	}, DashTrack)
end

function DashTrack.stop(self)
	self.state = "idle"
	self.next = 1
end

function DashTrack.step(self, p: Vector3, now: number): string?
	local track: Track = self.track
	local from = self.last or p
	self.last = p
	if onPad(track, p) then
		if self.state ~= "ready" then
			self.state = "ready"
			self.next = 1
			return "ready"
		end
		return nil
	end
	if self.state == "ready" then
		self.state = "running"
		self.startedAt = now
		return "go"
	elseif self.state ~= "running" then
		return nil
	end
	local hoop = track.hoops[self.next]
	if segmentDistance(hoop, from, p) <= track.reach then
		if self.next == #track.hoops then
			self.seconds = now - self.startedAt
			self:stop()
			return "done"
		end
		self.next += 1
		return "hoop"
	end
	if now - self.startedAt > track.limit or segmentDistance(hoop, p, p) > track.lostDistance then
		self:stop()
		return "lost"
	end
	return nil
end

return DashTrack
