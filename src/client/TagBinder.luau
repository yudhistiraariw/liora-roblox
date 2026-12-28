--!strict

-- Satu binding per pasangan tag dan instance. Pasang pendengar sebelum membaca
-- daftar awal supaya objek yang baru masuk tidak terlewat atau terikat dua kali.
type Cleanup = () -> ()
type Bind = (Instance) -> Cleanup

local function bindTag(collection: CollectionService, tag: string, bind: Bind): Cleanup
	local active: { [Instance]: Cleanup } = {}
	local stopped = false

	local function add(instance: Instance)
		if not stopped and not active[instance] then
			-- Callback pemasangan harus sinkron, termasuk saat streaming.
			active[instance] = bind(instance)
		end
	end

	local function remove(instance: Instance)
		local cleanup = active[instance]
		if cleanup then
			active[instance] = nil
			cleanup()
		end
	end

	local added = collection:GetInstanceAddedSignal(tag):Connect(add)
	local removed = collection:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in ipairs(collection:GetTagged(tag)) do
		add(instance)
	end

	return function()
		if stopped then
			return
		end
		stopped = true
		added:Disconnect()
		removed:Disconnect()
		for instance in pairs(active) do
			remove(instance)
		end
	end
end

return bindTag
