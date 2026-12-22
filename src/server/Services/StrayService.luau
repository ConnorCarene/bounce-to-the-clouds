--[[
	StrayService: stray critters (design-plan.md §4 "Stray critters").

	Now and then a critter wanders onto a stray nook (a part tagged StrayNook: a rest pad, or the
	Loop's wide pad beside the path). It's an ordinary hunt spawn (a CritterSpawn marker that
	CarryService and HuntService pick up), with these differences, set as attributes:
	  Stray = true     no decoys, always a lump on the ground (never a floating wisp), and a delivered
	                   stray is gone for good (CarryService destroys its marker)
	  RollZone         one zone better than where it hides (Loop -> Spur odds, Spur -> Summit odds)
	  LuckBoost        a Summit stray, already at the best odds, gets Config.Hunt.Strays.TopZoneLuckBoost
	                   more mutation luck instead
	A dropped stray goes back to its nook (the normal drop rule), for the rest of its time.

	Timing (Config.Hunt.Strays): each layer rolls every RollSeconds; Chance of those rolls put one
	out, on a random free nook in a zone with no stray that players can climb to (Layouts.openZones).
	At most one stray per zone. One that nobody has caught leaves after StaySeconds (a carried one stays until it's delivered or dropped).

	Signals: a soft light column over the nook; a toast to the players on that layer ("A stray
	critter is hiding on Windmill Spur!"); the layer's zone board shows which zones have one.

	Studio: set the Workspace attribute StrayForce to a zone name ("Loop", "Spur", "Summit") to put
	one out now (it clears itself).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CritterRoll = require(ReplicatedStorage.Shared.CritterRoll)
local Layouts = require(ReplicatedStorage.Shared.Layouts)
local HuntService = require(script.Parent.HuntService)

local StrayService = {}

type Active = { nook: BasePart, marker: BasePart, column: BasePart, expires: number }

local rng = Random.new()
local active: { [BasePart]: Active } = {} -- by nook
local toastRemote: RemoteEvent? = nil

local function nooksOn(layer: number): { BasePart }
	local list = {}
	for _, nook in CollectionService:GetTagged("StrayNook") do
		if nook:IsA("BasePart") and nook:GetAttribute("Layer") == layer and nook:IsDescendantOf(Workspace) then
			table.insert(list, nook)
		end
	end
	return list
end

local function zoneHasStray(layer: number, zone: string): boolean
	for nook in active do
		if nook:GetAttribute("Layer") == layer and nook:GetAttribute("Zone") == zone then
			return true
		end
	end
	return false
end

-- Players whose character is on `layer` (within its slice of the sky column).
local function playersOn(layer: number): { Player }
	local base = Config.World.Layers[layer] and Config.World.Layers[layer].baseY or 0
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and root.Position.Y > base - 100 and root.Position.Y < base + Config.World.LayerSpacing - 100 then
			table.insert(list, player)
		end
	end
	return list
end

local function toastLayer(layer: number, text: string)
	if not toastRemote then
		return
	end
	for _, player in playersOn(layer) do
		toastRemote:FireClient(player, text)
	end
end

-- The zone board's Strays line on `layer`.
local function refreshBoard(layer: number)
	local titles = {}
	for nook in active do
		if nook:GetAttribute("Layer") == layer then
			table.insert(titles, nook:GetAttribute("ZoneTitle") or nook:GetAttribute("Zone"))
		end
	end
	table.sort(titles)
	local text = if #titles == 0 then "No strays out" else "★ Stray out: " .. table.concat(titles, ", ")
	local layout = (Layouts :: any)["Layer" .. layer]
	local graybox = Workspace:FindFirstChild("Graybox")
	local folder = graybox and layout and graybox:FindFirstChild(layout.folder)
	local board = folder and folder:FindFirstChild("ZoneBoard")
	local line = board and board:FindFirstChild("Strays", true)
	if line and line:IsA("TextLabel") then
		line.Text = text
	end
	Workspace:SetAttribute("StraysLayer" .. layer, table.concat(titles, ","))
end

local function remove(nook: BasePart)
	local entry = active[nook]
	if not entry then
		return
	end
	active[nook] = nil
	if entry.column.Parent then
		entry.column:Destroy()
	end
	if entry.marker.Parent then
		HuntService.clear(entry.marker, true)
		HuntService.forget(entry.marker)
		entry.marker:Destroy()
	end
	refreshBoard(nook:GetAttribute("Layer"))
end

-- Puts a stray on `nook`. Returns its spawn marker.
function StrayService.spawnAt(nook: BasePart): BasePart?
	if active[nook] then
		return nil
	end
	local layer = nook:GetAttribute("Layer")
	local zone = nook:GetAttribute("Zone") or "Loop"
	local above = CritterRoll.zoneAbove(zone)

	local marker = Instance.new("Part")
	marker.Name = "Stray_" .. zone
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(2, 2, 2)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker.Transparency = 1
	marker.Position = nook.Position
	marker:SetAttribute("Layer", layer)
	marker:SetAttribute("Species", nook:GetAttribute("Species"))
	marker:SetAttribute("Zone", zone)
	marker:SetAttribute("RollZone", above or zone)
	if not above then
		marker:SetAttribute("LuckBoost", Config.Hunt.Strays.TopZoneLuckBoost)
	end
	marker:SetAttribute("Stray", true)

	-- The light column: a tall, faint, glowing cylinder over the nook, no collision.
	local height = Config.Hunt.Strays.ColumnHeight
	local column = Instance.new("Part")
	column.Name = "StrayColumn"
	column.Shape = Enum.PartType.Cylinder
	column.Size = Vector3.new(height, 5, 5)
	column.CFrame = CFrame.new(nook.Position + Vector3.new(0, height / 2 - 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	column.Anchored = true
	column.CanCollide = false
	column.CanTouch = false
	column.CanQuery = false
	column.CastShadow = false
	column.Material = Enum.Material.Neon
	column.Color = Color3.fromRGB(255, 236, 160)
	column.Transparency = 0.75
	column.Parent = nook

	local entry: Active = {
		nook = nook,
		marker = marker,
		column = column,
		expires = os.clock() + Config.Hunt.Strays.StaySeconds,
	}
	active[nook] = entry
	-- A delivered stray's marker is destroyed by CarryService: clean up the nook.
	marker.Destroying:Connect(function()
		if active[nook] == entry then
			task.defer(remove, nook)
		end
	end)
	marker.Parent = nook.Parent
	CollectionService:AddTag(marker, "CritterSpawn")

	local title = nook:GetAttribute("ZoneTitle") or zone
	toastLayer(layer, string.format("A stray critter is hiding on %s!", title))
	print(string.format("[Stray] out on %s (%s, rolls at %s odds)", nook.Name, zone, above or zone))
	refreshBoard(layer)
	return marker
end

-- Rolls for a stray on `layer`; `zone` forces one into that zone. Returns the marker or nil.
function StrayService.roll(layer: number, zone: string?): BasePart?
	if not zone and rng:NextNumber() >= Config.Hunt.Strays.Chance then
		return nil
	end
	local open = Layouts.openZones(layer)
	local candidates = {}
	for _, nook in nooksOn(layer) do
		local nookZone = nook:GetAttribute("Zone")
		if
			open[nookZone]
			and not active[nook]
			and (zone == nil or nookZone == zone)
			and not zoneHasStray(layer, nookZone)
		then
			table.insert(candidates, nook)
		end
	end
	if #candidates == 0 then
		return nil
	end
	return StrayService.spawnAt(candidates[rng:NextInteger(1, #candidates)])
end

function StrayService.start()
	toastRemote = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("Toast") :: RemoteEvent?

	-- One roll timer per layer that has nooks.
	task.spawn(function()
		while true do
			task.wait(Config.Hunt.Strays.RollSeconds)
			for layer in Config.World.Layers do
				if #nooksOn(layer) > 0 then
					StrayService.roll(layer)
				end
			end
		end
	end)

	-- Expiry: a stray nobody is carrying leaves when its time is up.
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for nook, entry in active do
				if now >= entry.expires and entry.marker:GetAttribute("Available") ~= false then
					print(string.format("[Stray] left %s", nook.Name))
					remove(nook)
				end
			end
		end
	end)

	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("StrayForce"):Connect(function()
			local zone = Workspace:GetAttribute("StrayForce")
			if type(zone) == "string" and zone ~= "" then
				Workspace:SetAttribute("StrayForce", nil)
				local layer = 1
				for _, nook in CollectionService:GetTagged("StrayNook") do
					local nookLayer = nook:GetAttribute("Layer")
					if nook:GetAttribute("Zone") == zone and Layouts.openZones(nookLayer)[zone] then
						layer = nookLayer
						break
					end
				end
				if not StrayService.roll(layer, zone) then
					warn("[Stray] no free nook for " .. zone)
				end
			end
		end)
	end
end

return StrayService
