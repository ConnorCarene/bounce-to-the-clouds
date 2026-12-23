-- Starts the JumpLab measurement runs in Studio playtests. Never runs in a live game.
-- JumpTrials runs once the JumpLab course exists if Config.Dev.JumpLab is on (off by default), or
-- whenever the LocalPlayer attribute "JumpLabRun" is set to true during a playtest.
-- JumpAssistTests runs whenever the LocalPlayer attribute "JumpAssistTestRun" is set to true.
-- CarryTests runs whenever the LocalPlayer attribute "CarryTestRun" is set to true.
-- SkySpringTests runs whenever "SkySpringTestRun" is set to true ("SkySpringTestOnly" = "a,b" runs
-- only those tests).
-- CourseTests runs whenever "CourseTestRun" is set to true ("CourseTestOnly" = "a,b" runs only those).
-- PlotTeleportTests runs whenever "PlotTestRun" is set to true ("PlotTestOnly" = "a,b" runs only those).
-- SpawnTeleportTests runs whenever "SpawnTestRun" is set to true ("SpawnTestOnly" = "a,b" runs only those).
-- SprintTests runs whenever "SprintTestRun" is set to true ("SprintTestOnly" = "a,b" runs only those).
-- RaftersTests runs whenever "RaftersTestRun" is set to true ("RaftersTestOnly" = "a,b" runs only those).
-- ThunderTests runs whenever "ThunderTestRun" is set to true ("ThunderTestOnly" = "a,b" runs only those).
-- SecretsTests runs whenever "SecretsTestRun" is set to true ("SecretsTestOnly" = "a,b" runs only those).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

if not RunService:IsStudio() then
	return
end

local CarryTests = require(script.Parent.CarryTests)
local CourseTests = require(script.Parent.CourseTests)
local JumpAssistTests = require(script.Parent.JumpAssistTests)
local JumpTrials = require(script.Parent.JumpTrials)
local PlotTeleportTests = require(script.Parent.PlotTeleportTests)
local RaftersTests = require(script.Parent.RaftersTests)
local SecretsTests = require(script.Parent.SecretsTests)
local ThunderTests = require(script.Parent.ThunderTests)
local SkySpringTests = require(script.Parent.SkySpringTests)
local SpawnTeleportTests = require(script.Parent.SpawnTeleportTests)
local SprintTests = require(script.Parent.SprintTests)
local player = Players.LocalPlayer

local function run()
	local reps = player:GetAttribute("JumpLabReps") or 3
	JumpTrials.runAll({ reps = reps })
end

if Config.Dev.JumpLab then
	task.spawn(function()
		Workspace:WaitForChild("JumpLab")
		run()
	end)
end

-- Polled from this script's own thread (not an attribute-changed handler), so the run has this
-- script's permissions (it needs the PlayerModule) even when started from the command bar.
while true do
	task.wait(0.5)
	if player:GetAttribute("JumpLabRun") then
		player:SetAttribute("JumpLabRun", false)
		run()
	end
	if player:GetAttribute("JumpAssistTestRun") then
		player:SetAttribute("JumpAssistTestRun", false)
		local only = player:GetAttribute("JumpAssistBatches") -- e.g. "coyoteReach,double"
		JumpAssistTests.runAll(if only then string.split(only, ",") else nil)
	end
	-- The carry tests grab critters and move on at once, so they skip the catch reveal's pause.
	if
		player:GetAttribute("CarryTestRun")
		or player:GetAttribute("SkySpringTestRun")
		or player:GetAttribute("CourseTestRun")
		or player:GetAttribute("PlotTestRun")
		or player:GetAttribute("SpawnTestRun")
	then
		player:SetAttribute("DevSkipReveal", true)
	end
	if player:GetAttribute("CarryTestRun") then
		player:SetAttribute("CarryTestRun", false)
		CarryTests.runAll()
	end
	if player:GetAttribute("SkySpringTestRun") then
		player:SetAttribute("SkySpringTestRun", false)
		local only = player:GetAttribute("SkySpringTestOnly")
		SkySpringTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("CourseTestRun") then
		player:SetAttribute("CourseTestRun", false)
		local only = player:GetAttribute("CourseTestOnly")
		CourseTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("PlotTestRun") then
		player:SetAttribute("PlotTestRun", false)
		local only = player:GetAttribute("PlotTestOnly")
		PlotTeleportTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("SpawnTestRun") then
		player:SetAttribute("SpawnTestRun", false)
		local only = player:GetAttribute("SpawnTestOnly")
		SpawnTeleportTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("SprintTestRun") then
		player:SetAttribute("SprintTestRun", false)
		local only = player:GetAttribute("SprintTestOnly")
		SprintTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("RaftersTestRun") then
		player:SetAttribute("RaftersTestRun", false)
		local only = player:GetAttribute("RaftersTestOnly")
		RaftersTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("ThunderTestRun") then
		player:SetAttribute("ThunderTestRun", false)
		local only = player:GetAttribute("ThunderTestOnly")
		ThunderTests.runAll(if only then string.split(only, ",") else nil)
	end
	if player:GetAttribute("SecretsTestRun") then
		player:SetAttribute("SecretsTestRun", false)
		local only = player:GetAttribute("SecretsTestOnly")
		SecretsTests.runAll(if only then string.split(only, ",") else nil)
	end
end
