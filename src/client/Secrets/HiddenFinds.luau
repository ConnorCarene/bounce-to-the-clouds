--[[
	HiddenFinds: the small oddity hidden on each floor (tag HiddenFind, docs/secrets.md). Using its
	prompt makes it wobble and shows its line beside it, every time; the first time also counts as a secret
	(SecretService).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SecretsConfig = require(ReplicatedStorage.Shared.SecretsConfig)
local UiKit = require(script.Parent.Parent.Ui.UiKit)
local Chime = require(script.Parent.Chime)
local Found = require(script.Parent.Found)

local HiddenFinds = {}

local SAY_SECONDS = 4.5
local WOBBLE_SECONDS = 0.9

local function bubble(core: BasePart, line: string): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "FindLine"
	gui.Adornee = core
	gui.Size = UDim2.fromOffset(270, 74)
	-- Beside the find: above it, the quest card would cover the line from close up.
	gui.StudsOffset = Vector3.new(3, 0.5, 0)
	gui.SizeOffset = Vector2.new(0.5, 0)
	gui.AlwaysOnTop = true
	gui.ResetOnSpawn = false
	local plate = UiKit.make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiKit.CREAM,
		Parent = gui,
	})
	UiKit.corner(plate, 16)
	UiKit.stroke(plate, 3, UiKit.GOLD)
	UiKit.text({
		Text = line,
		TextSize = 17,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 1, -12),
		Parent = plate,
	})
	return gui
end

local function add(instance: Instance)
	local model = instance :: Model
	local floor = SecretsConfig.floor(model:GetAttribute("Layer") or 0)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	local core = model.PrimaryPart
	if not floor or not prompt or not core or model:GetAttribute("Watched") then
		return
	end
	model:SetAttribute("Watched", true)
	local home = model:GetPivot()
	local shown: BillboardGui? = nil
	local uses = 0
	prompt.Triggered:Connect(function()
		uses += 1
		local mine = uses
		if shown then
			shown:Destroy()
		end
		local gui = bubble(core, floor.find.line)
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		shown = gui
		Chime.note(12, 0.6)
		task.delay(SAY_SECONDS, function()
			gui:Destroy()
		end)
		if UiKit.reducedMotion() then
			return
		end
		local start = os.clock()
		while uses == mine and model.Parent and os.clock() - start < WOBBLE_SECONDS do
			local t = (os.clock() - start) / WOBBLE_SECONDS
			local lean = math.sin(t * 6 * math.pi) * (1 - t) * 0.3
			local hop = math.abs(math.sin(t * 3 * math.pi)) * (1 - t) * 0.8
			model:PivotTo(home * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, lean))
			RunService.RenderStepped:Wait()
		end
		if uses == mine and model.Parent then
			model:PivotTo(home)
		end
	end)
end

function HiddenFinds.start()
	Found.watch("HiddenFind", add)
end

return HiddenFinds
