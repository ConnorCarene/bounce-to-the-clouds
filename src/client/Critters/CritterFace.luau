--[[
	CritterFace: swaps a critter's expression by showing and hiding its face parts.

	Each face is a set of part names. A face is only applied if the model has every part it
	needs, so a critter without (say) sleepy eyes just keeps its current face.
	Part names match the Puff asset (see art/puff/puff-variants.md).
]]

local CritterFace = {}

CritterFace.FACES = {
	Happy = { "Eyes_Open", "Eyes_Highlights", "Mouth_Smile" },
	Blink = { "Eyes_Closed", "Mouth_Smile" },
	Surprised = { "Eyes_Wide", "Mouth_O" },
	Sleepy = { "Eyes_Sleepy", "Mouth_SmallSmile" },
	Excited = { "Eyes_Open", "Eyes_Highlights", "Mouth_Grin" },
}

-- every part that belongs to some face
local ALL: { [string]: boolean } = {}
for _, names in CritterFace.FACES do
	for _, name in names do
		ALL[name] = true
	end
end

function CritterFace.isFacePart(name: string): boolean
	return ALL[name] == true
end

-- Shows the face's parts and hides the other face parts. Returns false (and changes
-- nothing) if the model is missing a part the face needs.
function CritterFace.set(model: Model, face: string): boolean
	local wanted = CritterFace.FACES[face]
	if not wanted then
		return false
	end
	local show = {}
	for _, name in wanted do
		if not model:FindFirstChild(name, true) then
			return false
		end
		show[name] = true
	end
	-- remembered so the face comes back when a hidden critter (CritterVisibility) is shown again
	model:SetAttribute("Face", face)
	local hidden = model:GetAttribute("HiddenBySettings") == true
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and ALL[part.Name] then
			part.Transparency = if show[part.Name] and not hidden then 0 else 1
		end
	end
	return true
end

return CritterFace
