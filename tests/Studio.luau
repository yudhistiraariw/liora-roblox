--!strict

-- Jalankan skrip Command Bar apa adanya pada map sementara di Lune.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rbx = require("@lune/roblox")
local Tags = require("../src/shared/Tags")
local WorldClock = require("../src/shared/WorldClock")
local source = fs.readFile("tools/ValidateMap.luau")

local function create(parent, className, name, tag: string?, attributes: { [string]: any }?)
	local obj = rbx.Instance.new(className)
	obj.Name = name
	obj.Parent = parent
	if tag then
		obj:AddTag(tag)
	end
	for key, value in pairs(attributes or {}) do
		obj:SetAttribute(key, value)
	end
	return obj
end

local function map()
	local dm = rbx.Instance.new("DataModel")
	local ws = dm:GetService("Workspace")
	ws.StreamingEnabled = true
	local shared = create(dm:GetService("ReplicatedStorage"), "Folder", "Shared")
	local modules = { Tags = Tags, WorldClock = WorldClock }
	for name in pairs(modules) do
		create(shared, "ModuleScript", name)
	end
	local presets = create(dm:GetService("Lighting"), "Folder", "LioraPresets")
	for _, phase in ipairs(WorldClock.Phases) do
		create(presets, "Folder", phase.name)
	end
	create(ws, "Part", "Toko", "LioraShop", { ShopId = "florist" })
	create(ws, "Part", "Jendela", "LioraFlowerSlot", { SlotId = "01", LightLevel = 2 })
	local validate = luau.load(source, {
		debugName = "ValidateMap",
		environment = {
			workspace = ws,
			game = {
				GetService = function(_, name)
					if name == "RunService" then
						return {
							IsRunning = function()
								return false
							end,
						}
					end
					return dm:GetService(name)
				end,
			},
			require = function(module)
				return modules[module.Name]
			end,
			print = function() end,
			warn = function() end,
		},
	})
	return ws, presets, validate
end

local function expectMessages(errors: { string }, expected: { string })
	local all = table.concat(errors, "\n")
	for _, fragment in ipairs(expected) do
		assert(string.find(all, fragment, 1, true), "Tidak ada " .. fragment .. " dalam " .. all)
	end
end

return function(test: (string, () -> ()) -> ())
	test("Validator menerima map M0 minimal dan relasi lengkap tanpa mengubah map", function()
		local ws, _, validate = map()
		assert(#validate() == 0)
		create(ws, "Part", "Luar", "LioraDoor", { DoorId = "luar", TargetDoorId = "dalam" })
		create(ws, "Part", "Dalam", "LioraDoor", { DoorId = "dalam", TargetDoorId = "luar" })
		create(ws, "Model", "Sari", "LioraNPC", { NpcId = "sari" })
		for _, id in ipairs({ "a", "b" }) do
			create(ws, "Part", id, "LioraRoutinePoint", { NpcId = "sari", PointId = id })
			create(ws, "Part", id, "LioraJob", { JobId = "florist", StationId = id })
			create(ws, "Part", id, "Tint")
		end
		local before = #ws:GetDescendants()
		local errors = validate()
		assert(#errors == 0, table.concat(errors, "\n"))
		assert(#ws:GetDescendants() == before)
	end)

	test(
		"Validator melaporkan jalur, tipe atribut, tag, toko, slot, streaming dan preset",
		function()
			local ws, presets, validate = map()
			ws.StreamingEnabled = false
			presets.Dawn:Destroy()
			ws.Toko:SetAttribute("ShopId", "   ")
			ws.Jendela:SetAttribute("LightLevel", 1.5)
			ws.Jendela:SetAttribute("OwnerUserId", 77)
			create(ws, "Part", "Tanda", "LioraShopx")
			create(ws, "Folder", "Kursi", "LioraSeat")
			create(
				ws,
				"Model",
				"Dekor",
				"LioraDecorationSlot",
				{ SlotId = "01", SlotCategory = "meja" }
			)
			create(
				ws,
				"Part",
				"Rak",
				"LioraDecorationSlot",
				{ SlotId = "09", SlotCategory = "rak" }
			)
			expectMessages(validate(), {
				"Workspace.Toko",
				"ShopId",
				"florist",
				"LightLevel",
				"OwnerUserId",
				"LioraFlowerSlot",
				"LioraShopx",
				"SeatId",
				"BasePart",
				"01 sampai 08",
				"StreamingEnabled",
				"Dawn",
			})
		end
	)

	test("Validator menolak ID ganda, pintu buntu dan referensi rutinitas yang hilang", function()
		local ws, _, validate = map()
		create(ws, "Part", "Meja", "LioraFlowerSlot", { SlotId = "01" })
		create(ws, "Part", "Luar", "LioraDoor", { DoorId = "luar", TargetDoorId = "luar" })
		create(ws, "Part", "Dalam", "LioraDoor", { DoorId = "dalam", TargetDoorId = "hilang" })
		create(ws, "Model", "Sari", "LioraNPC", { NpcId = "sari" })
		create(ws, "Part", "Dermaga", "LioraRoutinePoint", { NpcId = "darmo", PointId = "a" })
		expectMessages(validate(), {
			"SlotId duplikat",
			"Workspace.Luar",
			"Workspace.Dalam",
			"TargetDoorId",
			"NPC belum",
			"NpcId titik",
		})
	end)

	test("Slot dekorasi berputar boleh bersentuhan di tepi tetapi tidak tumpang tindih", function()
		local ws, _, validate = map()
		local a =
			create(ws, "Part", "A", "LioraDecorationSlot", { SlotId = "01", SlotCategory = "rak" })
		local b =
			create(ws, "Part", "B", "LioraDecorationSlot", { SlotId = "02", SlotCategory = "meja" })
		a.Size = rbx.Vector3.new(2, 1, 6)
		b.Size = a.Size
		a.CFrame = rbx.CFrame.Angles(0, math.pi / 4, 0)
		b.CFrame = a.CFrame * rbx.CFrame.new(2, 0, 0)
		assert(#validate() == 0)
		b.CFrame = a.CFrame * rbx.CFrame.new(1.9, 0, 0)
		expectMessages(validate(), { "bertabrakan", "Workspace.A", "Workspace.B" })
		b.CFrame = rbx.CFrame.new(0, 2, 0)
		assert(#validate() == 0)
	end)
end
