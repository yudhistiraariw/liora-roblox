--!strict

-- Adaptor dunia Roblox untuk M0:
-- 1. Cek jarak ke Toko Bunga (LioraShop dengan ShopId = "florist").
-- 2. Kepemilikan slot bunga rumah (LioraFlowerSlot) dan dukungan 2 pemain di map M0.
-- 3. Replikasi model 3D sederhana saat bunga dibawa (Carry) atau dipajang di slot (Slot).
-- 4. Sanitasi VFX aksesori R6 (ParticleEmitter, Sparkles, Fire, Smoke) agar suasana cozy terjaga.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tags = require(Shared:WaitForChild("Tags") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type FlowerInstance = Types.FlowerInstance

local FLORIST_INTERACT_RANGE = 26
local SLOT_INTERACT_RANGE = 18
local CLONE_OFFSET_STUDS = 48

local SPECIES_COLORS: { [string]: Color3 } = {
	mawar_merah = Color3.fromRGB(205, 62, 74),
	bunga_matahari = Color3.fromRGB(240, 192, 58),
	tulip_merah_muda = Color3.fromRGB(238, 148, 174),
	hortensia_merah_muda = Color3.fromRGB(224, 152, 192),
	daisy_putih = Color3.fromRGB(246, 243, 232),
	anemon_ungu = Color3.fromRGB(142, 108, 186),
	hortensia_biru = Color3.fromRGB(122, 168, 218),
	mawar_persik = Color3.fromRGB(240, 174, 142),
	marigold_jingga = Color3.fromRGB(236, 142, 48),
	lili_putih = Color3.fromRGB(250, 248, 240),
	peoni_merah_muda = Color3.fromRGB(238, 164, 186),
	iris_ungu = Color3.fromRGB(126, 98, 178),
}

local WRAP_COLORS: { [string]: Color3 } = {
	kraft = Color3.fromRGB(194, 156, 114),
	linen = Color3.fromRGB(238, 230, 214),
	sage = Color3.fromRGB(154, 178, 148),
	dusty_rose = Color3.fromRGB(214, 158, 162),
}

local function getPartPosition(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

local function getCharacterRoot(userId: number): BasePart?
	local player = Players:GetPlayerByUserId(userId)
	if player == nil or player.Character == nil then
		return nil
	end
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function readLightLevel(part: BasePart): number
	local raw = part:GetAttribute("LightLevel")
	if raw == 0 or raw == 1 or raw == 2 then
		return raw
	end
	return Tags.DefaultLightLevel
end

-- Membangun model 3D low-poly hangat (material matte) untuk representasi bunga di dunia.
local function createFlowerModel(flower: FlowerInstance, anchored: boolean): Model
	local model = Instance.new("Model")
	model.Name = "LioraFlower_" .. flower.id
	model:SetAttribute("FlowerId", flower.id)

	local baseColor = WRAP_COLORS[flower.bouquet.wrapId] or WRAP_COLORS.kraft
	local stem = Instance.new("Part")
	stem.Name = "Base"
	stem.Size = if flower.bouquet.format == "Bouquet"
		then Vector3.new(0.6, 1.1, 0.6)
		else Vector3.new(0.85, 0.9, 0.85)
	stem.Material = Enum.Material.SmoothPlastic
	stem.Color = baseColor
	stem.TopSurface = Enum.SurfaceType.Smooth
	stem.BottomSurface = Enum.SurfaceType.Smooth
	stem.CanCollide = false
	stem.Massless = not anchored
	stem.Anchored = anchored
	stem.Parent = model

	local count = math.min(#flower.bouquet.speciesIds, 12)
	for i = 1, count do
		local speciesId = flower.bouquet.speciesIds[i]
		local angle = (i - 1) * (math.pi * 2 / math.max(1, count))
		local radius = if count == 1 then 0 else 0.28
		local blossom = Instance.new("Part")
		blossom.Name = "Bloom_" .. tostring(i)
		blossom.Shape = Enum.PartType.Ball
		blossom.Size = Vector3.new(0.42, 0.42, 0.42)
		blossom.Material = Enum.Material.SmoothPlastic
		blossom.Color = SPECIES_COLORS[speciesId] or Color3.fromRGB(235, 175, 165)
		blossom.CanCollide = false
		blossom.Massless = not anchored
		blossom.Anchored = anchored
		blossom.CFrame = stem.CFrame
			* CFrame.new(math.cos(angle) * radius, 0.68 + (i % 2) * 0.1, math.sin(angle) * radius)
		blossom.Parent = model

		if not anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = stem
			weld.Part1 = blossom
			weld.Parent = blossom
		end
	end

	model.PrimaryPart = stem
	return model
end

local function isDisruptiveVfx(inst: Instance): boolean
	return inst:IsA("ParticleEmitter")
		or inst:IsA("Sparkles")
		or inst:IsA("Fire")
		or inst:IsA("Smoke")
end

local function sanitizeAccessory(accessory: Instance)
	for _, desc in ipairs(accessory:GetDescendants()) do
		if isDisruptiveVfx(desc) then
			desc:Destroy()
		end
	end
end

local WorldAdapter = {}

function WorldAdapter.sanitizeCharacter(character: Model)
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Accessory") then
			sanitizeAccessory(child)
		end
	end
	character.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Accessory") then
			sanitizeAccessory(child)
		end
	end)
end

function WorldAdapter.new()
	local ownerSlots: { [number]: { [string]: BasePart } } = {}
	local ownerClonedRoots: { [number]: { Instance } } = {}
	local slotModels: { [number]: { [string]: Model } } = {}
	local carriedModels: { [number]: { flowerId: string, model: Model } } = {}
	local baseWorkspaceSlots: { BasePart } = {}
	local baseOwnerUserId: number? = nil
	local cloneCounter = 0

	-- Catat seluruh LioraFlowerSlot awal dari Workspace Studio (sebelum kloning).
	for _, inst in ipairs(CollectionService:GetTagged(Tags.Names.FlowerSlot)) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			table.insert(baseWorkspaceSlots, inst)
		end
	end

	local function clearCarried(userId: number)
		local carried = carriedModels[userId]
		if carried ~= nil then
			carried.model:Destroy()
			carriedModels[userId] = nil
		end
	end

	local function clearSlotModel(userId: number, slotId: string)
		local perUser = slotModels[userId]
		if perUser ~= nil and perUser[slotId] ~= nil then
			perUser[slotId]:Destroy()
			perUser[slotId] = nil
		end
	end

	local function assignHomeForPlayer(userId: number)
		if ownerSlots[userId] ~= nil then
			return
		end

		local slotsById: { [string]: BasePart } = {}
		local clonedRoots: { Instance } = {}

		local template = ServerStorage:FindFirstChild("StarterHouseTemplate")
		if template ~= nil then
			cloneCounter += 1
			local clone = template:Clone()
			clone.Name = "LioraHome_" .. tostring(userId)
			if clone:IsA("Model") then
				clone:PivotTo(
					clone:GetPivot() + Vector3.new(cloneCounter * CLONE_OFFSET_STUDS, 0, 0)
				)
			end
			clone.Parent = workspace
			table.insert(clonedRoots, clone)

			for _, desc in ipairs(clone:GetDescendants()) do
				if
					desc:IsA("BasePart") and CollectionService:HasTag(desc, Tags.Names.FlowerSlot)
				then
					local slotId = desc:GetAttribute("SlotId")
					if type(slotId) == "string" then
						desc:SetAttribute("OwnerUserId", userId)
						slotsById[slotId] = desc
					end
				end
			end
		elseif baseOwnerUserId == nil and #baseWorkspaceSlots > 0 then
			-- Pemain pertama memakai slot rumah starter M0 yang ada di Workspace.
			baseOwnerUserId = userId
			for _, part in ipairs(baseWorkspaceSlots) do
				local slotId = part:GetAttribute("SlotId")
				if type(slotId) == "string" then
					part:SetAttribute("OwnerUserId", userId)
					slotsById[slotId] = part
				end
			end
		elseif #baseWorkspaceSlots > 0 then
			-- Pemain berikutnya di map graybox M0 mendapat salinan slot/rumah sendiri agar bisa uji 2 pemain.
			cloneCounter += 1
			local offset = Vector3.new(cloneCounter * CLONE_OFFSET_STUDS, 0, 0)
			local firstSlot = baseWorkspaceSlots[1]
			local parentModel = firstSlot:FindFirstAncestorOfClass("Model")

			if parentModel ~= nil and parentModel ~= workspace then
				local clone = parentModel:Clone()
				clone.Name = parentModel.Name .. "_" .. tostring(userId)
				clone:PivotTo(clone:GetPivot() + offset)
				clone.Parent = workspace
				table.insert(clonedRoots, clone)

				for _, desc in ipairs(clone:GetDescendants()) do
					if
						desc:IsA("BasePart")
						and CollectionService:HasTag(desc, Tags.Names.FlowerSlot)
					then
						local slotId = desc:GetAttribute("SlotId")
						if type(slotId) == "string" then
							desc:SetAttribute("OwnerUserId", userId)
							slotsById[slotId] = desc
						end
					end
				end
			else
				for i, part in ipairs(baseWorkspaceSlots) do
					local slotId = part:GetAttribute("SlotId")
					if type(slotId) == "string" then
						local clone = part:Clone()
						clone.Name = part.Name .. "_" .. tostring(userId)
						clone.CFrame = part.CFrame + Vector3.new(cloneCounter * 8, 0, (i - 1) * 4)
						clone:SetAttribute("OwnerUserId", userId)
						clone.Parent = workspace
						table.insert(clonedRoots, clone)
						slotsById[slotId] = clone
					end
				end
			end
		end

		ownerSlots[userId] = slotsById
		ownerClonedRoots[userId] = clonedRoots
		slotModels[userId] = {}
	end

	local function renderFlowerOnSlot(userId: number, flower: FlowerInstance, slotId: string)
		local slots = ownerSlots[userId]
		if slots == nil then
			return
		end
		local slotPart = slots[slotId]
		if slotPart == nil then
			return
		end

		clearSlotModel(userId, slotId)
		local model = createFlowerModel(flower, true)
		local topY = slotPart.Size.Y * 0.5 + 0.55
		model:PivotTo(slotPart.CFrame * CFrame.new(0, topY, 0))
		model.Parent = workspace
		slotModels[userId][slotId] = model
	end

	local function renderCarriedFlower(userId: number, flower: FlowerInstance)
		clearCarried(userId)
		local player = Players:GetPlayerByUserId(userId)
		if player == nil or player.Character == nil then
			return
		end
		local character = player.Character
		local attachPart = character:FindFirstChild("Right Arm")
			or character:FindFirstChild("Torso")
			or character:FindFirstChild("HumanoidRootPart")
		if attachPart == nil or not attachPart:IsA("BasePart") then
			return
		end

		local model = createFlowerModel(flower, false)
		local primary = model.PrimaryPart
		if primary == nil then
			model:Destroy()
			return
		end

		model:PivotTo(
			attachPart.CFrame * CFrame.new(0, -0.7, -0.75) * CFrame.Angles(math.rad(15), 0, 0)
		)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = attachPart
		weld.Part1 = primary
		weld.Parent = primary
		model.Parent = character

		carriedModels[userId] = {
			flowerId = flower.id,
			model = model,
		}
	end

	local adapter = {}

	function adapter.isNearFlorist(userId: number): boolean
		local root = getCharacterRoot(userId)
		if root == nil then
			return false
		end

		for _, inst in ipairs(CollectionService:GetTagged(Tags.Names.Shop)) do
			if inst:GetAttribute("ShopId") == Tags.FloristShopId then
				local pos = getPartPosition(inst)
				if pos ~= nil and (root.Position - pos).Magnitude <= FLORIST_INTERACT_RANGE then
					return true
				end
			end
		end

		return false
	end

	function adapter.getFlowerSlot(userId: number, slotId: string)
		local slots = ownerSlots[userId]
		local slotPart = if slots ~= nil then slots[slotId] else nil

		if slotPart == nil then
			-- Cek apakah slot milik pemain lain supaya pesan error akurat.
			for otherUserId, otherSlots in pairs(ownerSlots) do
				if otherUserId ~= userId and otherSlots[slotId] ~= nil then
					return {
						exists = true,
						isOwner = false,
						inRange = false,
						lightLevel = Tags.DefaultLightLevel,
					}
				end
			end
			return {
				exists = false,
				isOwner = false,
				inRange = false,
				lightLevel = Tags.DefaultLightLevel,
			}
		end

		local root = getCharacterRoot(userId)
		local inRange = root ~= nil
			and (root.Position - slotPart.Position).Magnitude <= SLOT_INTERACT_RANGE
		return {
			exists = true,
			isOwner = true,
			inRange = inRange,
			lightLevel = readLightLevel(slotPart),
		}
	end

	function adapter.onFlowerMoved(
		userId: number,
		flower: FlowerInstance?,
		target: "Carry" | "Store" | "Slot",
		slotId: string?
	)
		if target == "Carry" and flower ~= nil then
			renderCarriedFlower(userId, flower)
		elseif target == "Slot" and flower ~= nil and slotId ~= nil then
			local carried = carriedModels[userId]
			if carried ~= nil and carried.flowerId == flower.id then
				clearCarried(userId)
			end
			renderFlowerOnSlot(userId, flower, slotId)
		elseif target == "Store" then
			if slotId ~= nil then
				clearSlotModel(userId, slotId)
			end
			local carried = carriedModels[userId]
			if
				carried ~= nil
				and (
					(flower ~= nil and carried.flowerId == flower.id)
					or (flower == nil and slotId == nil)
				)
			then
				clearCarried(userId)
			end
		end
	end

	function adapter.onPlayerJoined(userId: number, flowers: { FlowerInstance })
		assignHomeForPlayer(userId)
		for _, flower in ipairs(flowers) do
			if not flower.dried and flower.slotId ~= nil then
				renderFlowerOnSlot(userId, flower, flower.slotId)
			end
		end
	end

	function adapter.onPlayerLeaving(userId: number)
		clearCarried(userId)
		local perUser = slotModels[userId]
		if perUser ~= nil then
			for _, model in pairs(perUser) do
				model:Destroy()
			end
		end
		slotModels[userId] = nil

		if baseOwnerUserId == userId then
			for _, part in ipairs(baseWorkspaceSlots) do
				part:SetAttribute("OwnerUserId", nil)
			end
			baseOwnerUserId = nil
		end

		local roots = ownerClonedRoots[userId]
		if roots ~= nil then
			for _, root in ipairs(roots) do
				root:Destroy()
			end
		end
		ownerClonedRoots[userId] = nil
		ownerSlots[userId] = nil
	end

	return adapter
end

return WorldAdapter
