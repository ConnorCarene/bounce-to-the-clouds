--[[
	Toast: a short message on a cream pill, a little above the middle of the screen (low on a
	phone): "+1 Puff", "Dropped!". Listens to ReplicatedStorage.Remotes.Toast; client code can call Toast.show too.
	Shows over open menus.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)

local Toast = {}

local SHOW_SECONDS = 1.6
local SECONDS_PER_LETTER = 0.06 -- a longer message stays for this times its letters
local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local label: TextLabel?
local pill: Frame?
local popScale: UIScale?
local shownAt = 0

-- Shows `text` for SHOW_SECONDS, or longer if it takes longer to read (once start has made the label).
function Toast.show(text: string)
	local current = label
	local holder, scale = pill, popScale
	if not current or not holder or not scale then
		return
	end
	current.Text = text
	holder.Visible = true
	scale.Scale = 0.8
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
	local myShow = os.clock()
	shownAt = myShow
	task.delay(math.max(SHOW_SECONDS, SECONDS_PER_LETTER * #text), function()
		if shownAt == myShow then
			holder.Visible = false
		end
	end)
end

function Toast.start()
	local player = Players.LocalPlayer
	local gui = UiKit.screen("Toast", { IgnoreGuiInset = true, DisplayOrder = 20 })
	local holder = UiKit.make("Frame", {
		Name = "Pill",
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UiKit.CREAM,
		Visible = false,
		Parent = gui,
	})
	UiKit.corner(holder, 21)
	UiKit.stroke(holder, 3, UiKit.GOLD)
	UiKit.make("UIPadding", {
		PaddingLeft = UDim.new(0, 20),
		PaddingRight = UDim.new(0, 20),
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 10),
		Parent = holder,
	})
	popScale = UiKit.make("UIScale", { Parent = holder })
	local message = UiKit.text({
		Name = "Message",
		FontFace = UiKit.TITLE,
		TextSize = 20,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = holder,
	})
	-- Long messages wrap instead of running off a phone's sides.
	local limit = UiKit.make("UISizeConstraint", { Parent = message })
	local screen = Vector2.new(1280, 720)
	local function place()
		-- On a phone the pill goes low, clear of the player and the buttons. While you train the
		-- dial has the right half, so there it goes to the left.
		local phone = UiKit.isPhone(screen)
		local training = phone and player:GetAttribute("Training") == true
		holder.Position = UDim2.fromScale(if training then 0.27 else 0.5, if phone then 0.68 else 0.35)
		limit.MaxSize = Vector2.new(math.min(560, screen.X * (if training then 0.4 else 0.8)), math.huge)
	end
	UiKit.onViewport(function(view: Vector2)
		screen = view
		place()
	end)
	player:GetAttributeChangedSignal("Training"):Connect(place)
	gui.Parent = player:WaitForChild("PlayerGui")
	label = message
	pill = holder

	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Toast") :: RemoteEvent
	remote.OnClientEvent:Connect(Toast.show)
end

return Toast
