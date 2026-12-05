-- Starts the JumpTrials measurement run in Studio playtests. Never runs in a live game.
-- It runs once the JumpLab course exists if Config.Dev.JumpLab is on (off by default), or whenever
-- the LocalPlayer attribute "JumpLabRun" is set to true during a playtest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

if not RunService:IsStudio() then
	return
end

local JumpTrials = require(script.Parent.JumpTrials)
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
end
