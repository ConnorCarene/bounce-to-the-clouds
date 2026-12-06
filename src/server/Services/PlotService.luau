--[[
	PlotService: gives each player one of the nest plots and spawns them on it.

	Plots are the parts under Workspace.Graybox.Hub.NestPlots with a PlotIndex attribute (until the
	art pass replaces the graybox). The owner is stored on the plot as the OwnerUserId attribute and
	on the player as PlotIndex. A plot is freed when its owner leaves.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local PlotService = {}

local plotsByPlayer: { [Player]: BasePart } = {}

local function getPlots(): { BasePart }
	local graybox = Workspace:FindFirstChild("Graybox")
	local hub = graybox and graybox:FindFirstChild("Hub")
	local folder = hub and hub:FindFirstChild("NestPlots")
	local plots = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") and child:GetAttribute("PlotIndex") then
				table.insert(plots, child)
			end
		end
	end
	table.sort(plots, function(a, b)
		return a:GetAttribute("PlotIndex") < b:GetAttribute("PlotIndex")
	end)
	return plots
end

function PlotService.getPlot(player: Player): BasePart?
	return plotsByPlayer[player]
end

-- True if `point` is on `plot`: inside its footprint and up to Config.Carry.PlotHeight above it.
function PlotService.isOnPlot(plot: BasePart, point: Vector3): boolean
	local localPoint = plot.CFrame:PointToObjectSpace(point)
	local half = plot.Size / 2
	return math.abs(localPoint.X) <= half.X
		and math.abs(localPoint.Z) <= half.Z
		and localPoint.Y >= -2
		and localPoint.Y <= Config.Carry.PlotHeight
end

-- Which plot (if any) `point` is on, and its owner's user id.
function PlotService.plotAt(point: Vector3): (BasePart?, number?)
	for _, plot in getPlots() do
		if PlotService.isOnPlot(plot, point) then
			return plot, plot:GetAttribute("OwnerUserId")
		end
	end
	return nil, nil
end

-- Where a player stands on their plot: beside the nest box, facing the plaza (the plot's front
-- faces the center). Used for spawning and for the Plot button.
function PlotService.standCFrame(plot: BasePart): CFrame
	return plot.CFrame * CFrame.new(0, 4, 4)
end

local function spawnOnPlot(player: Player, character: Model)
	local plot = plotsByPlayer[player]
	if not plot then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not root then
		return
	end
	if not character:IsDescendantOf(Workspace) then
		character.AncestryChanged:Wait()
	end
	-- Wait a frame so the default spawn placement doesn't override us.
	task.wait()
	character:PivotTo(PlotService.standCFrame(plot))
end

local function assign(player: Player)
	for _, plot in getPlots() do
		if plot:GetAttribute("OwnerUserId") == nil then
			plot:SetAttribute("OwnerUserId", player.UserId)
			plotsByPlayer[player] = plot
			player:SetAttribute("PlotIndex", plot:GetAttribute("PlotIndex"))
			return
		end
	end
	warn("[PlotService] no free nest plot for " .. player.Name)
end

local function release(player: Player)
	local plot = plotsByPlayer[player]
	if plot then
		plot:SetAttribute("OwnerUserId", nil)
		plotsByPlayer[player] = nil
	end
end

function PlotService.start()
	local function onPlayer(player: Player)
		assign(player)
		player.CharacterAdded:Connect(function(character)
			spawnOnPlot(player, character)
		end)
		if player.Character then
			task.spawn(spawnOnPlot, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(release)
end

return PlotService
