--!strict

-- Jalankan bootstrap client dengan sinyal tiruan, tanpa jaringan atau render.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local modules = {
	Tags = require("../src/shared/Tags"),
	WorldClock = require("../src/shared/WorldClock"),
	Remotes = require("../src/shared/Remotes"),
	TagBinder = require("../src/client/TagBinder"),
}

local function signal()
	local listener = nil
	return {
		Connect = function(_, callback)
			listener = callback
			return {
				Disconnect = function()
					listener = nil
				end,
			}
		end,
		fire = function(...)
			if listener then
				listener(...)
			end
		end,
	}
end

return function(test: (string, () -> ()) -> ())
	test("Client menunggu epoch, memasang ulang tag sekali dan melepas semua pendengar", function()
		local obj = {}
		local epoch = nil
		local changed, destroying = signal(), signal()
		local added, removed = {}, {}
		local counts: { [string]: number } = {}
		local logs: { string } = {}
		local function child(_, name)
			return name
		end
		local folder = {
			GetAttribute = function(_, name)
				assert(name == "WorldClockEpoch")
				return epoch
			end,
			GetAttributeChangedSignal = function(_, name)
				assert(name == "WorldClockEpoch")
				return changed
			end,
		}
		local services = {
			RunService = {
				IsStudio = function()
					return true
				end,
			},
			ReplicatedStorage = {
				WaitForChild = function(_, name): any
					if name == "Shared" then
						return { WaitForChild = child }
					end
					assert(name == "LioraRemotes")
					return folder
				end,
			},
			CollectionService = {
				GetInstanceAddedSignal = function(_, tag)
					added[tag] = signal()
					return added[tag]
				end,
				GetInstanceRemovedSignal = function(_, tag)
					removed[tag] = signal()
					return removed[tag]
				end,
				GetTagged = function(_, tag)
					-- Objek yang datang saat pemindaian awal dapat muncul di dua jalur.
					added[tag].fire(obj)
					return { obj }
				end,
			},
		}
		local start = luau.load(fs.readFile("src/client/init.client.luau"), {
			environment = {
				game = {
					GetService = function(_, name)
						return services[name]
					end,
				},
				workspace = {
					GetServerTimeNow = function()
						return 1000 + 90 * 6
					end,
				},
				script = {
					Destroying = destroying,
					WaitForChild = child,
					SetAttribute = function(_, key, value)
						counts[key] = value
					end,
				},
				require = function(name)
					return modules[name]
				end,
				print = function(message)
					table.insert(logs, message)
				end,
			},
		})
		start()
		assert(#logs == 0)
		epoch = 1000
		changed.fire()
		assert(#logs == 1 and string.find(logs[1], "Dawn"))
		assert(counts.Bound_LioraShop == 1 and counts.Bound_LioraFlowerSlot == 1)
		removed.LioraShop.fire(obj)
		removed.LioraShop.fire(obj)
		assert(counts.Bound_LioraShop == 0 and counts.Bound_LioraFlowerSlot == 1)
		added.LioraShop.fire(obj)
		assert(counts.Bound_LioraShop == 1)
		destroying.fire()
		added.LioraShop.fire(obj)
		changed.fire()
		assert(#logs == 1 and counts.Bound_LioraShop == 0 and counts.Bound_LioraFlowerSlot == 0)
	end)
end
