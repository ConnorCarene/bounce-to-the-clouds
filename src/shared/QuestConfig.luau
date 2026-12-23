--[[
	QuestConfig: every quest, as data (design: "Quests that drive progression", 2026-12-18).

	- Chapters: the Climb Log, the main chain. One chapter per layer; its steps run in order and
	  each one's last step leads to the next layer. Only Chapters 1-4 exist, because only layers
	  1-4 are built. A new chapter is a new table here.
	- Daily: the pool the three daily quests are rolled from, and the bonus for finishing all three.

	Step kinds (QuestService checks them):
	  catch     { layer?, zone? (string or list), stray? }  grabbing a critter. Counts critters
	            already in the collection that match, so a returning player never redoes it.
	  deliver   { layer? }       a critter banked home (nest or deposit box).
	  perfect   {}               Perfect taps on the Springboard.
	  launchTry { layer }        any launch from that layer's Sky Spring pad, short or not.
	  pen       { full? }        critters in the pen (count), or every slot filled (full).
	  board     { tier }         springboard tier owned (TrainingConfig.Boards).
	  bounce    {}               Bounce reached (count = the Bounce).
	  reach     { layer }        highest layer reached.

	Rewards: coins (fixed), incomeMinutes (that many minutes of the player's pen income, at least
	MinIncomeReward, so it stays worth having at any income), feathers.

	The rules: quests never give Bounce and never need luck (no "catch a Rainbow"), never need
	Robux, and progress that already happened counts.
]]

local QuestConfig = {}

export type Reward = { coins: number?, incomeMinutes: number?, feathers: number? }

export type Step = {
	id: string,
	giver: string,
	text: string,
	kind: string,
	count: number?,
	layer: number?,
	zone: (string | { string })?,
	stray: boolean?,
	full: boolean?,
	tier: number?,
	reward: Reward,
}

export type Chapter = {
	name: string,
	-- Shown once the chapter's steps are all done and the next chapter isn't built yet.
	nextText: string?,
	steps: { Step },
}

export type Daily = {
	id: string,
	text: string,
	kind: string,
	count: number,
	minLayer: number?, -- only rolled for players who reached this layer
	layer: number?,
	zone: (string | { string })?,
	stray: boolean?,
	reward: Reward,
}

-- An incomeMinutes reward pays at least this many Coins.
QuestConfig.MinIncomeReward = 100

QuestConfig.Chapters = {
	{
		name = "Meadow Hills",
		steps = {
			{
				id = "c1_catch",
				giver = "Puff",
				text = "Catch a critter on Daisy Loop",
				kind = "catch",
				layer = 1,
				zone = "Loop",
				reward = { coins = 25 },
			},
			{
				id = "c1_home",
				giver = "Puff",
				text = "Bring a critter home",
				kind = "deliver",
				reward = { coins = 25 },
			},
			{
				id = "c1_perfect",
				giver = "Coach Boing",
				text = "Land 3 Perfect bounces on the Springboard",
				kind = "perfect",
				count = 3,
				reward = { coins = 50 },
			},
			{
				id = "c1_pen3",
				giver = "Puff",
				text = "Have 3 critters in your pen",
				kind = "pen",
				count = 3,
				reward = { coins = 50 },
			},
			{
				id = "c1_coil",
				giver = "Coach Boing",
				text = "Buy the Coil Spring",
				kind = "board",
				tier = 2,
				reward = { feathers = 2 },
			},
			{
				id = "c1_try",
				giver = "Launchmaster Pip",
				text = "Try the Kite Cliffs Sky Spring (falling short counts!)",
				kind = "launchTry",
				layer = 2,
				reward = { feathers = 1 },
			},
			{
				id = "c1_reach",
				giver = "Launchmaster Pip",
				text = "Reach 1,000 Bounce and launch to Kite Cliffs",
				kind = "reach",
				layer = 2,
				reward = { feathers = 5 },
			},
		},
	},
	{
		name = "Kite Cliffs",
		steps = {
			{
				id = "c2_kite",
				giver = "Spindle",
				text = "Catch a kite critter on Kite Cliffs",
				kind = "catch",
				layer = 2,
				reward = { feathers = 2 },
			},
			{
				id = "c2_bank",
				giver = "Spindle",
				text = "Bank a critter from Kite Cliffs",
				kind = "deliver",
				layer = 2,
				reward = { incomeMinutes = 1 },
			},
			{
				id = "c2_spur",
				giver = "Spindle",
				text = "Catch a critter on Rooftop Strings Spur",
				kind = "catch",
				layer = 2,
				zone = "Spur",
				reward = { feathers = 2 },
			},
			{
				id = "c2_penfull",
				giver = "Puff",
				text = "Fill every slot in your pen",
				kind = "pen",
				full = true,
				reward = { incomeMinutes = 1 },
			},
			{
				id = "c2_summit",
				giver = "Spindle",
				text = "Catch a critter on Crow's Nest Summit",
				kind = "catch",
				layer = 2,
				zone = "Summit",
				reward = { feathers = 3 },
			},
			{
				id = "c2_trampoline",
				giver = "Coach Boing",
				text = "Buy the Trampoline",
				kind = "board",
				tier = 3,
				reward = { feathers = 3 },
			},
			{
				id = "c2_bounce",
				giver = "Launchmaster Pip",
				text = "Reach 5,000 Bounce",
				kind = "bounce",
				count = 5000,
				reward = { feathers = 5 },
			},
		},
	},
	{
		name = "Rainbow Rafters",
		steps = {
			{
				id = "c3_reach",
				giver = "Launchmaster Pip",
				text = "Launch to Rainbow Rafters",
				kind = "reach",
				layer = 3,
				reward = { feathers = 5 },
			},
			{
				id = "c3_catch",
				giver = "Marlow",
				text = "Catch a critter by the Mirror Lake",
				kind = "catch",
				layer = 3,
				zone = "Loop",
				reward = { feathers = 2 },
			},
			{
				id = "c3_bank",
				giver = "Puff",
				text = "Bank a critter from Rainbow Rafters",
				kind = "deliver",
				layer = 3,
				reward = { incomeMinutes = 1 },
			},
			{
				id = "c3_spur",
				giver = "Marlow",
				text = "Catch a critter in the Prism Garden",
				kind = "catch",
				layer = 3,
				zone = "Spur",
				reward = { feathers = 3 },
			},
			{
				id = "c3_summit",
				giver = "Marlow",
				text = "Climb the rainbow and catch a critter on the Cloud Loft",
				kind = "catch",
				layer = 3,
				zone = "Summit",
				reward = { feathers = 5 },
			},
			{
				id = "c3_bounce",
				giver = "Launchmaster Pip",
				text = "Reach 22,000 Bounce",
				kind = "bounce",
				count = 22000,
				reward = { feathers = 5 },
			},
		},
	},
	{
		name = "Thunder Shelf",
		nextText = "The next floor opens soon. Keep training!",
		steps = {
			{
				id = "c4_reach",
				giver = "Launchmaster Pip",
				text = "Launch to Thunder Shelf",
				kind = "reach",
				layer = 4,
				reward = { feathers = 5 },
			},
			{
				id = "c4_catch",
				giver = "Thump",
				text = "Catch a critter in the Kettle Meadow",
				kind = "catch",
				layer = 4,
				zone = "Loop",
				reward = { feathers = 2 },
			},
			{
				id = "c4_bank",
				giver = "Puff",
				text = "Bank a critter from Thunder Shelf",
				kind = "deliver",
				layer = 4,
				reward = { incomeMinutes = 1 },
			},
			{
				id = "c4_spur",
				giver = "Thump",
				text = "Catch a critter in the Jar Garden",
				kind = "catch",
				layer = 4,
				zone = "Spur",
				reward = { feathers = 3 },
			},
			{
				id = "c4_summit",
				giver = "Thump",
				text = "Climb the steam and catch a critter on the Thunderhead",
				kind = "catch",
				layer = 4,
				zone = "Summit",
				reward = { feathers = 5 },
			},
		},
	},
} :: { Chapter }

QuestConfig.Daily = {
	-- How many daily quests a player gets, and how many free rerolls a day.
	Count = 3,
	Rerolls = 1,
	-- Paid once all of the day's quests are done.
	Bonus = { feathers = 3 } :: Reward,
	Pool = {
		{ id = "catch5", text = "Catch 5 critters", kind = "catch", count = 5, reward = { feathers = 2 } },
		{ id = "bank5", text = "Bank 5 critters", kind = "deliver", count = 5, reward = { feathers = 2 } },
		{
			id = "perfect20",
			text = "Land 20 Perfect bounces",
			kind = "perfect",
			count = 20,
			reward = { incomeMinutes = 5 },
		},
		{
			id = "hard2",
			text = "Catch 2 critters on a Spur or Summit",
			kind = "catch",
			count = 2,
			zone = { "Spur", "Summit" },
			reward = { feathers = 2 },
		},
		{
			id = "summit1",
			text = "Catch a critter on any Summit",
			kind = "catch",
			count = 1,
			zone = "Summit",
			reward = { feathers = 3 },
		},
		{
			id = "stray1",
			text = "Catch a stray critter",
			kind = "catch",
			count = 1,
			stray = true,
			reward = { feathers = 3 },
		},
		{
			id = "kite3",
			text = "Catch 3 critters on Kite Cliffs",
			kind = "catch",
			count = 3,
			layer = 2,
			minLayer = 2,
			reward = { incomeMinutes = 5 },
		},
		{
			id = "launch3",
			text = "Launch from a Sky Spring 3 times",
			kind = "launchTry",
			count = 3,
			minLayer = 2,
			reward = { incomeMinutes = 5 },
		},
	} :: { Daily },
}

local byId: { [string]: Daily } = {}
for _, daily in QuestConfig.Daily.Pool do
	byId[daily.id] = daily
end

function QuestConfig.daily(id: string): Daily?
	return byId[id]
end

-- The day number dailies reset on: midnight UTC, the same clock for every server.
function QuestConfig.dayOf(time: number): number
	return time // 86400
end

-- Where step `id` sits: chapter index and step index, or nil.
function QuestConfig.find(id: string): (number?, number?)
	for c, chapter in QuestConfig.Chapters do
		for s, step in chapter.steps do
			if step.id == id then
				return c, s
			end
		end
	end
	return nil, nil
end

-- The step after (chapter, step), or nil at the end of the last chapter.
function QuestConfig.nextOf(chapter: number, step: number): (number?, number?)
	local current = QuestConfig.Chapters[chapter]
	if current and current.steps[step + 1] then
		return chapter, step + 1
	end
	local following = QuestConfig.Chapters[chapter + 1]
	if following and following.steps[1] then
		return chapter + 1, 1
	end
	return nil, nil
end

-- How a reward reads ("25 Coins", "2 Feathers", "1 min of income").
function QuestConfig.rewardText(reward: Reward): string
	local parts = {}
	if reward.coins then
		table.insert(parts, string.format("%d Coins", reward.coins))
	end
	if reward.incomeMinutes then
		table.insert(parts, string.format("%d min of income", reward.incomeMinutes))
	end
	if reward.feathers then
		table.insert(parts, string.format("%d Feather%s", reward.feathers, if reward.feathers == 1 then "" else "s"))
	end
	return table.concat(parts, " + ")
end

return QuestConfig
