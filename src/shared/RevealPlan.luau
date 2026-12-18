--[[
	RevealPlan: the beat sheet for one catch reveal (docs/catch-reveal.md), worked out before any of
	it plays. Pure data, no instances, so it can be tested on its own.

	The server has already rolled the critter (CritterRoll); the reveal only performs that result.
	The critter always comes out Tiny and climbs one size at a time. Each climb is a "charge": the
	critter shakes harder and harder, then either pops into the next size or fizzles out.

	  - Before each real pop there may be a fake-out: a charge that looks the same but fizzles.
	  - Once the critter is at its real size, one last charge fizzles: that's the end. (The biggest
	    size, Titanic, has nowhere left to go, so it lands straight after its pop.)
	  - A fake-out is followed straight away by another charge; the final fizzle by the landing. So
	    until a fizzle is over, nobody can tell which one it was.

	RevealPlan.make(info, rng) returns:
	  {
	    target = size index (1..5),
	    surpriseAt = size index of the pop that goes past what the cloud hinted, or nil,
	    steps = { Step, ... } in order,
	  }
	  Step = {
	    from = size index it shakes at,
	    pops = true if it grows into from + 1, false if it fizzles,
	    final = true on the last fizzle (or nil),
	    hold = seconds of shaking,
	    intensity = 0..1, how hard it shakes at the peak,
	    drama = true for pops into Config.Reveal.DramaFrom and up (camera push, silence, big shake),
	  }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local RevealPlan = {}

export type Step = {
	from: number,
	pops: boolean,
	final: boolean?,
	hold: number,
	intensity: number,
	drama: boolean,
}

export type Plan = {
	target: number,
	surpriseAt: number?,
	steps: { Step },
}

local MAX_SIZE = #Config.Hunt.SizeWeights -- one weight per size

-- The largest size the cloud hinted at (its bucket), or nil if unknown.
local function hintedTop(bucketName: string?): number?
	local bucket = bucketName and Config.Hunt.Buckets[bucketName]
	return bucket and bucket.sizes[#bucket.sizes] or nil
end

local function holdFor(rng: Random, from: number, drama: boolean): number
	local r = Config.Reveal
	local base = r.Hold[math.clamp(from, 1, #r.Hold)]
	local hold = base + (rng:NextNumber() * 2 - 1) * r.HoldJitter
	if drama then
		hold += r.DramaHoldExtra
	end
	return math.max(0.2, hold)
end

-- A charge out of size `from`. Fake-outs and real pops share the same hold and intensity, so the
-- shaking gives nothing away.
local function charge(rng: Random, from: number, pops: boolean): Step
	local drama = from + 1 >= Config.Reveal.DramaFrom
	return {
		from = from,
		pops = pops,
		hold = holdFor(rng, from, drama),
		intensity = math.clamp(0.35 + 0.16 * from, 0, 1),
		drama = drama,
	}
end

function RevealPlan.make(info: { size: number, bucket: string?, surprise: boolean? }, rng: Random): Plan
	local r = Config.Reveal
	local target = math.clamp(info.size, 1, MAX_SIZE)
	local steps: { Step } = {}
	local fakeOuts = 0

	for from = 1, target - 1 do
		local chance = r.FakeOutChance[math.clamp(from, 1, #r.FakeOutChance)]
		if fakeOuts < r.MaxFakeOuts and rng:NextNumber() < chance then
			fakeOuts += 1
			table.insert(steps, charge(rng, from, false))
		end
		table.insert(steps, charge(rng, from, true))
	end

	if target < MAX_SIZE then
		local last = charge(rng, target, false)
		last.final = true
		-- the last fizzle never gets the drama treatment: drama means "something big is coming"
		last.drama = false
		last.hold = holdFor(rng, target, false)
		table.insert(steps, last)
	end

	local surpriseAt: number? = nil
	local top = hintedTop(info.bucket)
	if info.surprise and top and target > top then
		surpriseAt = top + 1
	end

	return { target = target, surpriseAt = surpriseAt, steps = steps }
end

-- Rough length of the whole reveal, seconds (for tests and tuning; the player's own timing also
-- has frame waits and the mutation beat's own length).
function RevealPlan.duration(plan: Plan, mutation: string?): number
	local r = Config.Reveal
	local total = r.Burst + r.Appear
	for i, step in plan.steps do
		total += step.hold
		if step.drama and step.pops then
			total += r.Silence
		end
		total += if step.pops then r.Pop else r.Fizzle
		if i < #plan.steps then
			total += r.Gap
		end
	end
	total += 0.28 + r.LandHold -- landing bounce, then the hold
	if mutation then
		total += r.MutationPause + (r.MutationLength[mutation] or 1) + r.MutationHold
	end
	return total + r.Fly
end

return RevealPlan
