--!strict

-- Jalankan seluruh berkas ini di Command Bar Studio dalam mode Edit setelah Rojo terhubung.
-- Hanya membaca map. Tidak dipasang pada Place atau dijalankan oleh client.
assert(not game:GetService("RunService"):IsRunning(), "Hentikan Play sebelum memeriksa map.")
local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
assert(shared, "Hubungkan Rojo terlebih dahulu.")
local Tags = require(shared:FindFirstChild("Tags") :: ModuleScript)
local WorldClock = require(shared:FindFirstChild("WorldClock") :: ModuleScript)
local names = Tags.Names
local errors: { string } = {}

local function report(obj: Instance, message: string)
	table.insert(errors, obj:GetFullName() .. " — " .. message)
end

-- Uji sumbu pemisah dua kotak berorientasi. Sentuhan di tepi masih sah.
local function overlaps(a: BasePart, b: BasePart): boolean
	local function axes(part: BasePart): { Vector3 }
		local cf = part.CFrame
		return { cf.RightVector, cf.UpVector, cf.LookVector }
	end
	local function radius(basis: { Vector3 }, size: Vector3, axis: Vector3): number
		return (
			math.abs(axis:Dot(basis[1])) * size.X
			+ math.abs(axis:Dot(basis[2])) * size.Y
			+ math.abs(axis:Dot(basis[3])) * size.Z
		) * 0.5
	end

	local left, right = axes(a), axes(b)
	local delta = a.CFrame.Position - b.CFrame.Position
	local function separate(axis: Vector3): boolean
		if axis.Magnitude < 1e-6 then
			return false
		end
		axis = axis.Unit
		return math.abs(delta:Dot(axis)) + 1e-4
			>= radius(left, a.Size, axis) + radius(right, b.Size, axis)
	end
	for i = 1, 3 do
		if separate(left[i]) or separate(right[i]) then
			return false
		end
		for j = 1, 3 do
			if separate(left[i]:Cross(right[j])) then
				return false
			end
		end
	end
	return true
end

local function validAttribute(key: string, value: any): boolean
	if key == "LightLevel" then
		return value == 0 or value == 1 or value == 2
	elseif key == "Warmth" then
		return type(value) == "number" and math.abs(value) < math.huge
	elseif key == "OwnerUserId" then
		return false -- hanya diisi server pada salinan rumah saat bermain
	end
	return type(value) == "string" and string.match(value, "%S") ~= nil
end

local byTag: { [string]: { [string]: Instance } } = {}
for tag in pairs(Tags.Schemas) do
	byTag[tag] = {}
end
local points: { [string]: Instance } = {}
local slots: { BasePart } = {}

local function check(obj: Instance, tag: string)
	local schema = Tags.Schemas[tag]
	if not schema then
		if string.sub(tag, 1, 5) == "Liora" then
			report(obj, "Tag tidak dikenal " .. tag)
		end
		return
	end
	local attrs = obj:GetAttributes()
	local valid = true
	for _, key in ipairs(schema.requiredAttributes) do
		if not validAttribute(key, attrs[key]) then
			report(obj, tag .. " perlu atribut " .. key .. " yang valid.")
			valid = false
		end
	end
	for _, key in ipairs(schema.optionalAttributes) do
		if attrs[key] ~= nil and not validAttribute(key, attrs[key]) then
			report(obj, tag .. " memiliki atribut " .. key .. " yang tidak valid di mode Edit.")
			valid = false
		end
	end
	if not valid then
		return
	end

	if tag == names.DecorationSlot or tag == names.FlowerSlot or tag == names.Tint then
		if not obj:IsA("BasePart") then
			report(obj, tag .. " perlu BasePart.")
			return
		end
		if tag == names.Tint then
			return
		elseif tag == names.DecorationSlot then
			if not string.match(attrs.SlotId, "^0[1-8]$") then
				report(obj, "SlotId dekorasi harus 01 sampai 08.")
			end
			for _, other in ipairs(slots) do
				if overlaps(obj, other) then
					report(obj, "Slot dekorasi bertabrakan dengan " .. other:GetFullName())
				end
			end
			table.insert(slots, obj)
		end
	end

	-- ID utama adalah atribut wajib pertama. Titik dan stasiun unik per NPC/pekerjaan.
	local key = schema.requiredAttributes[1]
	local id = attrs[key]
	if tag == names.RoutinePoint then
		points[attrs.NpcId] = obj
		id = string.format("%q/%q", attrs.NpcId, attrs.PointId)
	elseif tag == names.Job then
		id = string.format("%q/%q", attrs.JobId, attrs.StationId or "")
	end
	local existing = byTag[tag][id]
	if existing then
		report(obj, key .. " duplikat " .. id .. " di " .. existing:GetFullName())
	else
		byTag[tag][id] = obj
	end
end

-- Sekali pindai untuk menangkap salah eja tag sekaligus mengabaikan templat di luar Workspace.
for _, obj in ipairs(workspace:GetDescendants()) do
	for _, tag in ipairs(obj:GetTags()) do
		check(obj, tag)
	end
end

for id, door in pairs(byTag[names.Door]) do
	local target = door:GetAttribute("TargetDoorId")
	if target == id or not byTag[names.Door][target] then
		report(door, "TargetDoorId harus menunjuk pintu lain yang ada.")
	end
end
for npcId, npc in pairs(byTag[names.NPC]) do
	if not points[npcId] then
		report(npc, "NPC belum memiliki titik rutinitas " .. names.RoutinePoint)
	end
end
for _, point in pairs(byTag[names.RoutinePoint]) do
	if not byTag[names.NPC][point:GetAttribute("NpcId")] then
		report(point, "NpcId titik rutinitas tidak ditemukan.")
	end
end

if not workspace.StreamingEnabled then
	report(workspace, "Aktifkan StreamingEnabled.")
end
if not byTag[names.Shop][Tags.FloristShopId] then
	report(workspace, "M0 perlu LioraShop dengan ShopId " .. Tags.FloristShopId)
end
if not next(byTag[names.FlowerSlot]) then
	report(workspace, "M0 perlu setidaknya satu LioraFlowerSlot.")
end

local lighting = game:GetService("Lighting")
local presets = lighting:FindFirstChild(Tags.LightingPresetFolderName)
if not presets or not presets:IsA("Folder") then
	report(lighting, "Buat folder " .. Tags.LightingPresetFolderName)
else
	for _, phase in ipairs(WorldClock.Phases) do
		local folder = presets:FindFirstChild(phase.name)
		if not folder or not folder:IsA("Folder") then
			report(presets, "Buat folder " .. phase.name)
		end
	end
end

table.sort(errors)
for _, message in ipairs(errors) do
	warn("[Liora] " .. message)
end
print(string.format("[Liora] Pemeriksaan map M0 selesai. %d masalah.", #errors))
return errors
