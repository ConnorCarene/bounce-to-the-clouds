-- Builds the JumpLab test course in Studio playtests. Never runs in a live server.
-- It builds when the playtest starts if Config.Dev.JumpLab is on (off by default), or whenever
-- the Workspace attribute "JumpLabBuild" is set to true during a playtest.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

if not RunService:IsStudio() then
	return
end

local JumpLab = require(script.Parent.JumpLab)

local function build()
	JumpLab.build()
	print(
		string.format(
			"[JumpLab] built. gravity=%.1f jumpHeight=%.2f walkSpeed=%d",
			Workspace.Gravity,
			StarterPlayer.CharacterJumpHeight,
			StarterPlayer.CharacterWalkSpeed
		)
	)
end

if Config.Dev.JumpLab then
	build()
end

-- Polled from this script's own thread (not an attribute-changed handler), so the build runs with
-- this script's permissions even when the attribute is set from the command bar or a plugin.
while true do
	task.wait(0.5)
	if Workspace:GetAttribute("JumpLabBuild") then
		Workspace:SetAttribute("JumpLabBuild", false)
		build()
	end
end
