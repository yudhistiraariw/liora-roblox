--!strict

-- Hanya ubah properti runtime yang punya nilai di kedua fase. Folder karya
-- Game Director tetap utuh dan tidak memerlukan pemetaan tambahan di Rojo.
local Daylight = {}

local lightingKeys = {
	"Brightness",
	"Ambient",
	"OutdoorAmbient",
	"ExposureCompensation",
	"ColorShift_Top",
	"ColorShift_Bottom",
	"FogColor",
	"FogStart",
	"FogEnd",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"ShadowSoftness",
}
local effects: { [string]: { string } } = {
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Intensity", "Size", "Threshold" },
	ColorCorrectionEffect = { "Brightness", "Contrast", "Saturation", "TintColor" },
}
local colorKeys: { [string]: boolean } = {
	Ambient = true,
	OutdoorAmbient = true,
	ColorShift_Top = true,
	ColorShift_Bottom = true,
	FogColor = true,
	Color = true,
	Decay = true,
	TintColor = true,
}

local function read(folder: Instance, key: string): any
	local attr = folder:GetAttribute(key)
	if attr ~= nil then
		return attr
	end
	local value = folder:FindFirstChild(key)
	if value and (value:IsA("NumberValue") or value:IsA("Color3Value")) then
		return value.Value
	end
	return nil
end

local function interpolate(
	target: any,
	left: Instance,
	right: Instance,
	keys: { string },
	alpha: number
)
	for _, key in ipairs(keys) do
		local a, b = read(left, key), read(right, key)
		if colorKeys[key] then
			if typeof(a) == "Color3" and typeof(b) == "Color3" then
				target[key] = (a :: Color3):Lerp(b :: Color3, alpha)
			end
		elseif type(a) == "number" and type(b) == "number" then
			target[key] = a + (b - a) * alpha
		end
	end
end

function Daylight.apply(lighting: any, folderName: string, snapshot: any)
	lighting.ClockTime = snapshot.villageHour
	local presets = lighting:FindFirstChild(folderName)
	if not presets then
		return
	end
	local left = presets:FindFirstChild(snapshot.phase)
	local right = presets:FindFirstChild(snapshot.nextPhase)
	if not left or not right then
		return
	end
	local alpha = snapshot.alpha
	interpolate(lighting, left, right, lightingKeys, alpha)
	for class, keys in pairs(effects) do
		local target = lighting:FindFirstChildOfClass(class)
		local a = left:FindFirstChild(class) or left:FindFirstChildOfClass(class)
		local b = right:FindFirstChild(class) or right:FindFirstChildOfClass(class)
		if target and a and b then
			interpolate(target, a, b, keys, alpha)
		end
	end
end

function Daylight.connect(
	run: RunService,
	lighting: Lighting,
	folder: Instance,
	epochKey: string,
	folderName: string,
	clock: any,
	show: (any) -> ()
)
	local elapsed = 0
	local function tickClock()
		local epoch = folder:GetAttribute(epochKey)
		if typeof(epoch) ~= "number" then
			return
		end
		local snapshot = clock.getSnapshot(workspace:GetServerTimeNow(), epoch)
		Daylight.apply(lighting, folderName, snapshot)
		show(snapshot)
	end
	local changed = folder:GetAttributeChangedSignal(epochKey):Connect(tickClock)
	local beat = run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.25 then
			elapsed = 0
			tickClock()
		end
	end)
	tickClock()
	return function()
		changed:Disconnect()
		beat:Disconnect()
	end
end

return Daylight
