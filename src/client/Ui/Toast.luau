--[[
	Toast: a short placeholder message in the middle of the screen ("+1 Puff", "Dropped!").
	Listens to ReplicatedStorage.Remotes.Toast. Placeholder until the real HUD (week 7).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Toast = {}

local SHOW_SECONDS = 1.6

function Toast.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Toast"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local label = Instance.new("TextLabel")
	label.Name = "Message"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.35)
	label.Size = UDim2.fromScale(0.5, 0.08)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Visible = false
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local shownAt = 0
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Toast") :: RemoteEvent
	remote.OnClientEvent:Connect(function(text: string)
		label.Text = text
		label.Visible = true
		local myShow = os.clock()
		shownAt = myShow
		task.delay(SHOW_SECONDS, function()
			if shownAt == myShow then
				label.Visible = false
			end
		end)
	end)
end

return Toast
