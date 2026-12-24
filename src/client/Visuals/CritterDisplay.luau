--[[
	CritterDisplay: draws the plaza's critter display (Workspace.CritterShowcase, one critter of every
	species) only when you are near it.

	From the plots and the middle of the plaza the 32 critters are specks, but they were half of
	everything on screen: 630 of 1,340 thousand triangles and 620 of 1,100 draw calls. On this device
	only, each one fades out past HIDE_AT studs from the camera and back in at SHOW_AT.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CritterDisplay = {}

local SHOW_AT, HIDE_AT = 70, 78 -- studs across the ground; the gap stops flicker at the edge
local FADE = 0.35 -- seconds
local CHECK = 0.2 -- seconds between distance checks

type Entry = { hide: boolean, see: number, added: RBXScriptConnection }

local entries: { [Model]: Entry } = {}

local function setPart(d: Instance, see: number)
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = see
	elseif d:IsA("BillboardGui") and d.Name == "ShowcaseLabel" then
		d.Enabled = see < 0.5
	end
end

local function watch(model: Model)
	local entry: Entry
	entry = {
		hide = false,
		see = 0,
		-- Parts stream in after their model.
		added = model.DescendantAdded:Connect(function(d)
			setPart(d, entry.see)
		end),
	}
	entries[model] = entry
end

function CritterDisplay.start()
	task.spawn(function()
		local showcase = Workspace:WaitForChild("CritterShowcase", 60)
		if not showcase then
			return
		end
		local function add(model: Instance)
			if model:IsA("Model") and not entries[model] then
				watch(model)
			end
		end
		showcase.ChildAdded:Connect(add)
		showcase.ChildRemoved:Connect(function(model)
			local entry = entries[model :: Model]
			if entry then
				entry.added:Disconnect()
				entries[model :: Model] = nil
			end
		end)
		for _, model in showcase:GetChildren() do
			add(model)
		end

		local nextCheck = 0
		RunService.Heartbeat:Connect(function(dt)
			nextCheck -= dt
			if nextCheck <= 0 then
				nextCheck = CHECK
				local camera = Workspace.CurrentCamera
				local eye = if camera then camera.CFrame.Position else Vector3.zero
				for model, entry in entries do
					local distance = (model:GetPivot().Position - eye).Magnitude
					entry.hide = distance > (if entry.hide then SHOW_AT else HIDE_AT)
				end
			end
			for model, entry in entries do
				local goal = if entry.hide then 1 else 0
				if entry.see ~= goal then
					local step = dt / FADE
					entry.see = if goal > entry.see
						then math.min(1, entry.see + step)
						else math.max(0, entry.see - step)
					for _, d in model:GetDescendants() do
						setPart(d, entry.see)
					end
				end
			end
		end)
	end)
end

return CritterDisplay
