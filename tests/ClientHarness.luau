--!strict

-- DataModel Lune dengan Instance nyata. Sinyal, penjadwal, pemain dan remote
-- disimulasikan agar dua bootstrap client dapat berbagi satu ServerCore.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rb = require("@lune/roblox")
local shared = {
	Types = require("../src/shared/Types"),
	Remotes = require("../src/shared/Remotes"),
	Tags = require("../src/shared/Tags"),
	WorldClock = require("../src/shared/WorldClock"),
	FlowerCare = require("../src/shared/FlowerCare"),
	FlowerCatalog = require("../src/shared/FlowerCatalog"),
}
local Harness = {}

local function signal()
	local listeners: { [any]: boolean } = {}
	return {
		Connect = function(_, fn)
			listeners[fn] = true
			return {
				Disconnect = function()
					listeners[fn] = nil
				end,
			}
		end,
		fire = function(...)
			for fn in pairs(table.clone(listeners)) do
				fn(...)
			end
		end,
	}
end
Harness.signal = signal
local signals: { [any]: any } = {}
local function observe(obj: any, key: string)
	signals[obj] = signals[obj] or {}
	local s = signals[obj][key] or signal()
	signals[obj][key] = s
	return s
end
rb.implementMethod("Instance", "GetPropertyChangedSignal", observe)
rb.implementMethod("Instance", "GetAttributeChangedSignal", observe)
for class, key in pairs({
	GuiButton = "Activated",
	Instance = "AncestryChanged",
	ProximityPrompt = "Triggered",
}) do
	rb.implementProperty(class, key, function(obj)
		return observe(obj, key)
	end)
end

for _, key in ipairs({ "MouseEnter", "MouseLeave", "MouseButton1Down", "MouseButton1Up" }) do
	rb.implementProperty("GuiButton", key, function(obj)
		return observe(obj, key)
	end)
end

for _, key in ipairs({ "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving" }) do
	rb.implementProperty("Instance", key, function(obj)
		return observe(obj, key)
	end)
end

function Harness.new(server: any)
	local clients: { [number]: any } = {}
	local players = {}
	for _, uid in ipairs({ 101, 202 }) do
		local name = if uid == 101 then "Alya" else "Budi"
		players[uid] = {
			UserId = uid,
			Name = name,
			DisplayName = name,
			CharacterAdded = signal(),
			CharacterRemoving = signal(),
		}
		server.nearFlorist[uid] = true
	end
	local events = {
		ProfileSnapshot = server.snapshots,
		GiftReceived = server.giftReceived,
		GiftStatusUpdated = server.giftStatusUpdates,
	}
	local function deliver()
		for uid, client in pairs(clients) do
			for key, log in pairs(events) do
				local items = log[uid] or {}
				for i = (client.seen[key] or 0) + 1, #items do
					client.seen[key] = i
					client.events[key].OnClientEvent.fire(items[i])
				end
			end
		end
	end
	return function(uid: number, width: number, height: number)
		local me = players[uid]
		assert(server.core.onPlayerAdded(uid, me.Name))
		local dm = rb.Instance.new("DataModel")
		local workspace = dm:GetService("Workspace")
		local gui = rb.Instance.new("PlayerGui")
		me.WaitForChild = function()
			return gui
		end
		local size = rb.Vector2.new(width, height)
		local epoch = signal()
		local api: any = {
			seen = {},
			events = {},
			gui = gui,
			added = {},
			removed = {},
			width = width,
			epoch = nil,
		}
		clients[uid] = api
		for name in pairs(shared.Remotes.Events) do
			api.events[name] = { OnClientEvent = signal() }
		end
		local folder = {
			GetAttributeChangedSignal = function()
				return epoch
			end,
			GetAttribute = function()
				return api.epoch
			end,
			WaitForChild = function(_, name)
				if api.events[name] then
					return api.events[name]
				end
				assert(shared.Remotes.Functions[name])
				return {
					InvokeServer = function(_, request)
						local fn = string.lower(name:sub(1, 1)) .. name:sub(2)
						local result = server.core[fn](uid, request)
						if not api.delayEvents then
							deliver()
						end
						if api.loseReply == name then
							error("Jawaban hilang")
						end
						return result
					end,
				}
			end,
		}
		api.deliver = deliver
		local function part(name: string, tag: string)
			local obj = rb.Instance.new("Part")
			obj.Name = name
			obj:AddTag(tag)
			obj.Parent = workspace
			return obj
		end
		api.shop = part("Toko", "LioraShop")
		api.shop:SetAttribute("ShopId", "florist")
		api.slot = part("Jendela", "LioraFlowerSlot")
		api.slot:SetAttribute("SlotId", "jendela")
		api.slot:SetAttribute("LightLevel", 2)
		api.slot:SetAttribute("OwnerUserId", 202)
		local lighting = dm:GetService("Lighting")
		api.lighting = lighting
		local storage = {
			WaitForChild = function(_, key)
				if key == "Shared" then
					return {
						WaitForChild = function(_, name)
							return name
						end,
					}
				end
				assert(key == "LioraRemotes")
				return folder
			end,
			FindFirstChild = function()
				return nil
			end,
		}
		local run = {
			IsStudio = function()
				return true
			end,
			Heartbeat = signal(),
			PreAnimation = signal(),
			PreSimulation = signal(),
		}
		api.run = run
		api.me = me
		local services = {
			Players = {
				LocalPlayer = me,
				PlayerAdded = signal(),
				PlayerRemoving = signal(),
				GetPlayers = function()
					local online = {}
					for _, id in ipairs({ 101, 202 }) do
						if clients[id] then
							table.insert(online, players[id])
						end
					end
					return online
				end,
				GetUserIdFromNameAsync = function(_, name)
					assert(name == "Budi")
					return 202
				end,
				GetNameFromUserIdAsync = function(_, id)
					assert(id == 202)
					return "Budi"
				end,
			},
			CollectionService = {
				GetInstanceAddedSignal = function(_, tag)
					api.added[tag] = signal()
					return api.added[tag]
				end,
				GetInstanceRemovedSignal = function(_, tag)
					api.removed[tag] = signal()
					return api.removed[tag]
				end,
				GetTagged = function(_, tag)
					local obj = if tag == "LioraShop" then api.shop else api.slot
					api.added[tag].fire(obj)
					return { obj }
				end,
			},
			RunService = run,
			ReplicatedStorage = storage,
			Lighting = lighting,
			UserInputService = { InputBegan = signal() },
			TweenService = {
				Create = function(_, obj, _info, props)
					return {
						Play = function()
							for k, v in pairs(props) do
								pcall(function()
									(obj :: any)[k] = v
								end)
							end
						end,
					}
				end,
			},
		}
		local scriptMock = {
			Destroying = signal(),
			WaitForChild = function(_, name)
				return name
			end,
			SetAttribute = function(_, key, value)
				api[key] = value
			end,
			GetAttribute = function(_, key)
				return api[key]
			end,
		}
		local env: any = {
			game = {
				GetService = function(_, name)
					return services[name]
				end,
			},
			workspace = workspace,
			script = scriptMock,
			task = {
				spawn = function(fn)
					fn()
				end,
				defer = function(fn)
					fn()
				end,
				delay = function() end,
			},
			Instance = {
				new = function(class)
					local obj = rb.Instance.new(class)
					if class == "Frame" then
						obj.AbsoluteSize = size
					end
					return obj
				end,
			},
		}
		for _, name in ipairs({
			"Vector2",
			"UDim",
			"UDim2",
			"CFrame",
			"Color3",
			"ColorSequence",
			"Enum",
		}) do
			env[name] = rb[name]
		end
		env.TweenInfo = rb.TweenInfo
			or {
				new = function(duration: number?, style: any?, direction: any?)
					return {
						Time = duration or 0.2,
						EasingStyle = style,
						EasingDirection = direction,
					}
				end,
			}
		local modules = table.clone(shared)
		env.require = function(name)
			if not modules[name] then
				modules[name] = luau.load(
					fs.readFile("src/client/" .. name .. ".luau"),
					{ environment = env, debugName = name }
				)()
			end
			return modules[name]
		end
		luau.load(
			fs.readFile("src/client/init.client.luau"),
			{ environment = env, debugName = "Client" }
		)()
		api.modules = modules
		api.setEpoch = function(value)
			api.epoch = value
			epoch.fire()
		end
		api.fire = observe
		api.stop = scriptMock.Destroying.fire
		api.find = function(name: string)
			return assert(gui:FindFirstChild(name, true), "Tidak ada " .. name)
		end
		api.resize = function(w: number, h: number)
			local root = api.find("Layar")
			root.AbsoluteSize = rb.Vector2.new(w, h)
			observe(root, "AbsoluteSize").fire()
		end
		api.click = function(key: string)
			local target = api.find(key)
			assert(target:IsA("TextButton"), key)
			server.stepClock(0.35)
			target.Activated.fire()
		end
		api.interact = function(obj)
			server.stepClock(0.35)
			obj.LioraInteract.Triggered.fire()
		end
		return api
	end
end

rb.implementMethod("Workspace", "GetServerTimeNow", function()
	return 1700000000
end)
return Harness
