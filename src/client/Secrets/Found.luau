--[[
	Found: which secrets this player has (the attribute Secrets, SecretService).

	  Found.has("L1_Light")
	  Found.onChange(fn)   -- now, and whenever it changes
	  Found.watch(tag, fn) -- fn(instance) for every tagged instance, as it streams in
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Found = {}

local player = Players.LocalPlayer

function Found.has(id: string): boolean
	return table.find(string.split(player:GetAttribute("Secrets") or "", ","), id) ~= nil
end

function Found.onChange(fn: () -> ())
	player:GetAttributeChangedSignal("Secrets"):Connect(fn)
	fn()
end

function Found.watch(tag: string, fn: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(fn, instance)
	end
end

-- The player's root part, or nil.
function Found.root(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

return Found
