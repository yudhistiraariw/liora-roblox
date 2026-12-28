--!strict

-- Tombol interaksi lokal. Server memeriksa ulang jarak dan kepemilikan.
local WorldPrompts = {}

function WorldPrompts.connect(
	collection: CollectionService,
	tags: any,
	bindTag: (
		CollectionService,
		string,
		(Instance) -> () -> ()
	) -> () -> (),
	owner: number,
	view: any,
	debugScript: Instance?
)
	local stops: { () -> () } = {}
	local names = tags.Names
	local function attach(tag: string)
		local count = 0
		local function update(delta: number)
			count += delta
			if debugScript then
				debugScript:SetAttribute("Bound_" .. tag, count)
			end
		end
		update(0)
		table.insert(
			stops,
			bindTag(collection, tag, function(obj: Instance)
				local isShop = tag == names.Shop
				local prompt: ProximityPrompt? = nil
				local tracked: string? = nil
				local active = true
				local bindings: { RBXScriptConnection } = {}
				local function clear()
					if prompt then
						prompt:Destroy()
						prompt = nil
						update(-1)
					end
					if tracked then
						view.lostSlot(tracked)
						tracked = nil
					end
				end

				local function refresh()
					if not active then
						return
					end
					clear()
					local anchor: Instance = obj
					if not obj:IsDescendantOf(workspace) then
						return
					end
					if isShop then
						if
							obj:GetAttribute("ShopId") ~= tags.FloristShopId
							or not (obj:IsA("BasePart") or obj:IsA("Model"))
						then
							return
						end
						if obj:IsA("Model") then
							local part = obj.PrimaryPart
								or obj:FindFirstChildWhichIsA("BasePart", true)
							if not part then
								return
							end
							anchor = part
						end
					else
						local id = obj:GetAttribute("SlotId")
						if
							not obj:IsA("BasePart")
							or obj:GetAttribute("OwnerUserId") ~= owner
							or type(id) ~= "string"
						then
							return
						end
						tracked = id
					end
					local button = Instance.new("ProximityPrompt")
					button.Name = "LioraInteract"
					button.ActionText = if isShop then "Rangkai bunga" else "Lihat tempat bunga"
					button.ObjectText = if isShop then "Toko Bunga" else (tracked or "")
					button.MaxActivationDistance = if isShop then 14 else 10
					button.RequiresLineOfSight = false
					button.ClickablePrompt = true
					button.Triggered:Connect(function()
						if prompt ~= button then
							return
						end
						if isShop then
							view.shop()
						elseif tracked and obj:GetAttribute("OwnerUserId") == owner then
							view.slot(
								tracked,
								obj:GetAttribute("LightLevel") or tags.DefaultLightLevel
							)
						end
					end)
					prompt = button
					button.Parent = anchor
					update(1)
				end

				-- OwnerUserId bisa datang sesudah tag atau berubah saat plot dipakai ulang.
				for _, key in
					ipairs(
						if isShop then { "ShopId" } else { "OwnerUserId", "SlotId", "LightLevel" }
					)
				do
					table.insert(bindings, obj:GetAttributeChangedSignal(key):Connect(refresh))
				end
				if isShop and obj:IsA("Model") then
					-- Part meja toko dapat tiba sesudah Model, atau keluar dari streaming lebih dulu.
					table.insert(
						bindings,
						obj:GetPropertyChangedSignal("PrimaryPart"):Connect(refresh)
					)
					table.insert(
						bindings,
						obj.DescendantAdded:Connect(function(child)
							if not prompt and child:IsA("BasePart") then
								refresh()
							end
						end)
					)
					table.insert(
						bindings,
						obj.DescendantRemoving:Connect(function(child)
							if prompt and child == prompt.Parent then
								task.defer(refresh)
							end
						end)
					)
				end
				table.insert(bindings, obj.AncestryChanged:Connect(refresh))
				refresh()
				return function()
					active = false
					for _, connection in ipairs(bindings) do
						connection:Disconnect()
					end
					clear()
				end
			end)
		)
	end
	attach(names.Shop)
	attach(names.FlowerSlot)
	return function()
		for _, stop in ipairs(stops) do
			stop()
		end
	end
end

return WorldPrompts
