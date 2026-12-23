--[[
	SongStones: rings of coloured stones that each hold a note (tag SongStones, docs/secrets.md). Walk
	up and they play their tune, stone by stone; step on them in the same order to play it back. The bell
	in the middle plays it again. A wrong stone starts you over. The server counts too (SecretService).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local Toast = require(script.Parent.Parent.Ui.Toast)
local Chime = require(script.Parent.Chime)
local Found = require(script.Parent.Found)

local SongStones = {}

local HEAR_RANGE = 24 -- it plays by itself the first time you're this close
local ON_STONE = 2.6
local BEAT = 0.55 -- seconds a note
local FADE = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Song = {
	model: Model,
	id: string,
	tune: { number },
	stones: { BasePart },
	colors: { Color3 },
	progress: number,
	on: number, -- the stone stood on, 0 = none
	heard: boolean,
	playing: number, -- counts up, so a new playing stops the last
	busy: boolean,
}
local songs: { [Model]: Song } = {}

local function ring(song: Song, i: number)
	local stone = song.stones[i]
	Chime.note(SecretsConfig.Scale[i])
	stone.Material = Enum.Material.Neon
	stone.Color = song.colors[i]:Lerp(Color3.new(1, 1, 1), 0.5)
	TweenService:Create(stone, FADE, { Color = song.colors[i] }):Play()
	task.delay(FADE.Time, function()
		stone.Material = Enum.Material.SmoothPlastic
	end)
end

local function playTune(song: Song)
	song.playing += 1
	local mine = song.playing
	song.heard = true
	song.progress = 0
	song.busy = true
	for _, i in song.tune do
		if song.playing ~= mine or not song.model.Parent then
			return
		end
		ring(song, i)
		task.wait(BEAT)
	end
	if song.playing == mine then
		song.busy = false
	end
end

local function add(instance: Instance)
	local model = instance :: Model
	local floor = SecretsConfig.floor(model:GetAttribute("Layer") or 0)
	local id = model:GetAttribute("SecretId")
	local post = model.PrimaryPart
	if songs[model] or not floor or type(id) ~= "string" or not post then
		return
	end
	local song: Song = {
		model = model,
		id = id,
		tune = floor.song.tune,
		stones = {},
		colors = {},
		progress = 0,
		on = 0,
		heard = false,
		playing = 0,
		busy = false,
	}
	for i = 1, floor.song.stones do
		local stone = model:WaitForChild("Stone" .. i, 10)
		if not stone or not stone:IsA("BasePart") then
			return
		end
		song.stones[i] = stone
		song.colors[i] = stone.Color
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Listen"
	prompt.ObjectText = "Song stones"
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = post
	prompt.Triggered:Connect(function()
		playTune(song)
	end)
	songs[model] = song
end

local function step(song: Song, i: number, remote: RemoteEvent)
	-- Playing it yourself stops the recital.
	song.playing += 1
	song.busy = false
	ring(song, i)
	remote:FireServer(song.id, i)
	local before = song.progress
	local progress, done = SecretsConfig.press(song.tune, before, i)
	song.progress = if done then 0 else progress
	if done and Found.has(song.id) then
		Toast.show("Lovely playing!")
	elseif before > 1 and progress <= 1 and not done then
		Toast.show("Wrong note! Start again, or ring the bell to listen")
	end
end

function SongStones.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SongStone") :: RemoteEvent
	Found.watch("SongStones", add)
	CollectionService:GetInstanceRemovedSignal("SongStones"):Connect(function(model)
		songs[model :: any] = nil
	end)
	RunService.Heartbeat:Connect(function()
		local root = Found.root()
		if not root then
			return
		end
		for _, song in songs do
			local post = song.model.PrimaryPart
			local away = if post then (post.Position - root.Position).Magnitude else math.huge
			if away > HEAR_RANGE then
				song.on = 0
				-- Walking off and coming back plays it again, until it's solved.
				if away > HEAR_RANGE * 3 then
					song.heard = false
				end
				continue
			end
			local on = 0
			for i, stone in song.stones do
				local d = root.Position - stone.Position
				if Vector2.new(d.X, d.Z).Magnitude <= ON_STONE and d.Y > 0 and d.Y < 4.6 then
					on = i
				end
			end
			if on ~= song.on then
				song.on = on
				if on > 0 then
					song.heard = true
					step(song, on, remote)
				end
			elseif not song.heard and not Found.has(song.id) then
				song.heard = true
				task.spawn(playTune, song)
			end
		end
	end)
end

return SongStones
