--!strict
--[[
	MutationTextures: baked texture looks for mutations (Galaxy so far), on every species.

	A mutation with a texture gives each skin part of the critter a SurfaceAppearance (ColorMap +
	RoughnessMap, baked per part in Blender: build_puff_galaxy.py for Puff,
	build_critter_galaxy.py for the rest; PNGs in art/puff/galaxy/ and
	art/critters/<species>/galaxy/). Parts are matched by MeshPart name, which is unique per
	species, so one folder per mutation holds every species' parts.

	ColorMap can't be set by game scripts, only by plugins or the command bar. So the
	SurfaceAppearances are built ONCE in Studio and saved in the place, then cloned at runtime:
	  1. Upload the textures and put their ids in IDS below. Easiest: import
	     art/critters/galaxy-upload/<Species>_Galaxy.fbx with the 3D Importer (it uploads the
	     embedded textures), select the model and run readImported(selection) from the command bar.
	  2. Command bar:  require(game.ReplicatedStorage.Shared.MutationTextures).buildTemplates()
	  3. Save the place. Templates live in ReplicatedStorage.CritterLooks.<Mutation>.<PartName>
	     (Rojo leaves them alone: ReplicatedStorage ignores unknown instances).
	A part with no template keeps CritterRoll's plain recolour, so a missing upload degrades to
	the old look instead of breaking.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MutationTextures = {}

-- [mutation][MeshPart name] = { ColorMap id, RoughnessMap id }. 0 = not uploaded yet.
MutationTextures.IDS = {
	Galaxy = {
		-- Puff (uploaded 2026-12-14, art/puff/galaxy/preview-commandbar.lua)
		Puff_Body = { 99852812151661, 131329448575239 },
		Tuft_Nub = { 71261287018997, 84767504810406 },
		Tuft_Triple = { 139856995121911, 103527660039100 },
		Puff_Feet = { 72525779408232, 81575687564815 },
		-- Drifflet
		Drifflet_Body = { 112141665571047, 108523455459479 },
		Drifflet_Underside = { 83738824800841, 120902092886056 },
		Drifflet_Curl = { 121894265784237, 122431119020320 },
		Drifflet_Hands = { 110225815246450, 136803826823460 },
		Drifflet_Tail = { 79073479805463, 81419936045242 },
		-- Fluffkin
		Fluffkin_Body = { 124796654627921, 85977475641472 },
		Fluffkin_Paw = { 116853203722438, 106242055035374 },
		Fluffkin_Tail = { 117261379347589, 99778880543654 },
		Fluffkin_Green = { 92080577358450, 131560783584282 },
		-- Fluffkin split parts (baked from the split build, galaxy-critters/fluffkin-split)
		Fluffkin_FootL = { 83471530423393, 71006465603769 },
		Fluffkin_FootR = { 116251025558111, 108466147331304 },
		Fluffkin_PawL = { 102106269050765, 124484899081840 },
		Fluffkin_PawR = { 78856728552059, 139623719550926 },
		Fluffkin_FootL_Pads = { 79459260588038, 123479353363267 },
		Fluffkin_FootR_Pads = { 85693749835759, 134632661228161 },
		-- Flitwing
		Flitwing_Coral = { 93560839512644, 114010265921906 },
		Flitwing_Cream = { 97930087780385, 100216593647954 },
		Flitwing_WingL = { 112172464929248, 137464103206513 },
		Flitwing_WingR = { 110436962099071, 139635268748607 },
		Flitwing_Tail = { 131694199906691, 101022488416560 },
		Flitwing_Bows = { 109890895306631, 101412976228139 },
		Flitwing_Beak = { 138631742987928, 134517325684909 },
		-- Ribboneel
		Ribboneel_Head = { 124339294540633, 110444587880372 },
		Ribboneel_Chin = { 79887201489229, 129749385674591 },
		Ribboneel_Frills = { 99855524947224, 139653152571040 },
		Ribboneel_Body = { 127274694010017, 136776066826686 },
		Ribboneel_Bands = { 112313682727161, 78868065132694 },
		Ribboneel_NeckBelly = { 80609468161999, 124795478290616 },
		-- Diamondback
		Diamondback_Shell = { 113670873367541, 138381953743334 },
		Diamondback_Panels = { 96591481593471, 87160584629730 },
		Diamondback_Spars = { 97867442595539, 76361624334933 },
		Diamondback_Body = { 72190435437998, 99462483582149 },
		Diamondback_Tail = { 80391099533189, 83750502437619 },
	},
} :: { [string]: { [string]: { number } } }

-- Game parts split off after the bake (legs and feet cut out for animation) use the template
-- of the part they were cut from, when their UVs still match it.
MutationTextures.ALIASES = {
	Puff_FootL = "Puff_Feet",
	Puff_FootR = "Puff_Feet",
	Flitwing_Tail_Bows = "Flitwing_Bows",
	Diamondback_LegFL = "Diamondback_Body",
	Diamondback_LegFR = "Diamondback_Body",
	Diamondback_LegBL = "Diamondback_Body",
	Diamondback_LegBR = "Diamondback_Body",
} :: { [string]: string }

local function lookFolder(mutation: string): Instance?
	local looks = ReplicatedStorage:FindFirstChild("CritterLooks")
	return looks and looks:FindFirstChild(mutation)
end

function MutationTextures.hasTextures(mutation: string?): boolean
	return mutation ~= nil and MutationTextures.IDS[mutation] ~= nil
end

-- Command bar only (see the header). Rebuilds every template that has uploaded ids.
function MutationTextures.buildTemplates()
	local looks = ReplicatedStorage:FindFirstChild("CritterLooks") or Instance.new("Folder")
	looks.Name = "CritterLooks"
	looks.Parent = ReplicatedStorage
	local built, missing = 0, {}
	for mutation, parts in MutationTextures.IDS do
		local folder = looks:FindFirstChild(mutation) or Instance.new("Folder")
		folder.Name = mutation
		folder.Parent = looks
		for partName, ids in parts do
			local old = folder:FindFirstChild(partName)
			if old then
				old:Destroy()
			end
			if ids[1] == 0 then
				table.insert(missing, partName)
				continue
			end
			local sa = Instance.new("SurfaceAppearance")
			sa.Name = partName
			sa.ColorMap = "rbxassetid://" .. ids[1]
			if ids[2] ~= 0 then
				sa.RoughnessMap = "rbxassetid://" .. ids[2]
			end
			sa.Parent = folder
			built += 1
		end
	end
	print(("[MutationTextures] built %d templates in %s"):format(built, looks:GetFullName()))
	if #missing > 0 then
		warn("[MutationTextures] no ids yet for: " .. table.concat(missing, ", "))
	end
end

-- Command bar only. Reads the texture ids off a model brought in with the 3D Importer
-- (art/critters/galaxy-upload/<Species>_Galaxy.fbx: the importer uploads the embedded
-- textures and makes a SurfaceAppearance per part) and prints IDS lines to paste above.
function MutationTextures.readImported(model: Instance)
	local lines = {}
	for _, part in model:GetDescendants() do
		local sa = part:IsA("MeshPart") and part:FindFirstChildWhichIsA("SurfaceAppearance")
		if sa then
			local color = tonumber(string.match(sa.ColorMap, "%d+$")) or 0
			local rough = tonumber(string.match(sa.RoughnessMap, "%d+$")) or 0
			table.insert(lines, ("\t\t%s = { %d, %d },"):format(part.Name, color, rough))
		end
	end
	table.sort(lines)
	print("\n" .. table.concat(lines, "\n"))
end

-- Gives every MeshPart of `model` that has a template its mutation's SurfaceAppearance.
-- Returns how many parts got one (0 = templates missing, or not a textured mutation).
function MutationTextures.apply(model: Instance, mutation: string): number
	local folder = lookFolder(mutation)
	if not folder then
		return 0
	end
	local count = 0
	for _, part in model:GetDescendants() do
		if not part:IsA("MeshPart") then
			continue
		end
		local template = folder:FindFirstChild(part.Name)
			or folder:FindFirstChild(MutationTextures.ALIASES[part.Name] or "")
		if not template then
			continue
		end
		for _, old in part:GetChildren() do
			if old:IsA("SurfaceAppearance") then
				old:Destroy()
			end
		end
		template:Clone().Parent = part
		count += 1
	end
	return count
end

return MutationTextures
