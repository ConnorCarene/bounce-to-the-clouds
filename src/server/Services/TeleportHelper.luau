--[[
	TeleportHelper: the shared part of the HUD teleport buttons (PlotTeleportService for the Plot
	button, SpawnTeleportService for the Spawn button).

	- getRoot: a living character's HumanoidRootPart, or nil.
	- moveTo: stops any Sky Spring flight, streams the destination in, then moves the character with
	  PivotTo. Drop-immune from the start of the stream until `immuneSeconds` after the arrival.
	- runCheckLoop: refreshes a "<Name>Ready" player attribute a few times a second for a button.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CarryService = require(script.Parent.CarryService)
local SkySpringService = require(script.Parent.SkySpringService)

local TeleportHelper = {}

function TeleportHelper.getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Moves the player to `target`. `stillValid`, if given, is asked again after the stream wait (the
-- target may have gone meanwhile). Returns true if the character was moved.
function TeleportHelper.moveTo(
	player: Player,
	target: CFrame,
	immuneSeconds: number,
	tag: string,
	stillValid: (() -> boolean)?
): boolean
	-- Stop a Home Cloud ride (or a launch still waiting to start) before moving the character, so
	-- the client stops playing it. The drop rule is off from here until after the arrival.
	SkySpringService.cancelFlight(player)
	CarryService.setDropImmune(player, immuneSeconds + Config.SkySpring.StreamTimeout)
	if Workspace.StreamingEnabled then
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(target.Position, Config.SkySpring.StreamTimeout)
		end)
		if not ok then
			warn(string.format("[%s] stream request failed: %s", tag, tostring(err)))
		end
	end

	local character = player.Character
	local root = TeleportHelper.getRoot(player)
	if not root or not character or (stillValid and not stillValid()) then
		return false
	end
	-- Again: while the destination streamed in, a character dropped off a cancelled Home Cloud ride
	-- can land back on the cloud and start a new ride, which would carry it off after the move.
	SkySpringService.cancelFlight(player)
	CarryService.setDropImmune(player, immuneSeconds)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(target)
	SkySpringService.placeClient(player, target)
	return true
end

-- Calls `canUse(player)` CheckRate times a second for every player and keeps the attribute
-- `attribute` in step with it. `beforeCheck(player, root)`, if given, runs first (floor tracking).
function TeleportHelper.runCheckLoop(
	attribute: string,
	checkRate: number,
	canUse: (Player) -> boolean,
	beforeCheck: ((Player, BasePart) -> ())?
)
	local interval = 1 / checkRate
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated < interval then
			return
		end
		accumulated = 0
		for _, player in Players:GetPlayers() do
			if beforeCheck then
				local root = TeleportHelper.getRoot(player)
				if root then
					beforeCheck(player, root)
				end
			end
			local ready = canUse(player)
			if player:GetAttribute(attribute) ~= ready then
				player:SetAttribute(attribute, ready)
			end
		end
	end)
end

return TeleportHelper
