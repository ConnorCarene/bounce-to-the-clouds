--[[
	Toast: a short placeholder message in the middle of the screen ("+1 Puff", "Dropped!").
	Listens to ReplicatedStorage.Remotes.Toast; client code can call Toast.show too. Placeholder
	until the real HUD (week 7).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Toast = {}

local SHOW_SECONDS = 1.6

local label: TextLabel?
local shownAt = 0

-- Shows `text` for SHOW_SECONDS (once start has made the label).
function Toast.show(text: string)
	local current = label
	if not current then
		return
	end
	current.Text = text
	current.Visible = true
	local myShow = os.clock()
	shownAt = myShow
	task.delay(SHOW_SECONDS, function()
		if shownAt == myShow then
			current.Visible = false
		end
	end)
end

function Toast.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Toast"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local message = Instance.new("TextLabel")
	message.Name = "Message"
	message.AnchorPoint = Vector2.new(0.5, 0.5)
	message.Position = UDim2.fromScale(0.5, 0.35)
	message.Size = UDim2.fromScale(0.5, 0.08)
	message.BackgroundTransparency = 1
	message.TextScaled = true
	message.Font = Enum.Font.GothamBlack
	message.TextColor3 = Color3.new(1, 1, 1)
	message.TextStrokeTransparency = 0.2
	message.Visible = false
	message.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	label = message

	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Toast") :: RemoteEvent
	remote.OnClientEvent:Connect(Toast.show)
end

return Toast
