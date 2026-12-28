--!strict

-- Jam desa untuk pencahayaan & jadwal NPC. Umur bunga selalu memakai waktu nyata.
local Types = require("./Types")
type Phase = { name: Types.LightingPhase, startHour: number }

local WorldClock = {}
WorldClock.SECONDS_PER_VILLAGE_DAY = 36 * 60

-- Satu sumber untuk nama folder preset Studio dan batas interpolasi client.
local phases: { Phase } = {
	{ name = "Dawn", startHour = 5 },
	{ name = "Morning", startHour = 7 },
	{ name = "Midday", startHour = 11 },
	{ name = "Afternoon", startHour = 15 },
	{ name = "GoldenHour", startHour = 17 },
	{ name = "Evening", startHour = 19 },
	{ name = "LateNight", startHour = 23 },
}
WorldClock.Phases = phases

function WorldClock.getVillageHour(nowSeconds: number, epochSeconds: number?): number
	local elapsed = (nowSeconds - (epochSeconds or 0)) % WorldClock.SECONDS_PER_VILLAGE_DAY
	return elapsed / (WorldClock.SECONDS_PER_VILLAGE_DAY / 24)
end

function WorldClock.getSnapshot(nowSeconds: number, epochSeconds: number?): Types.WorldClockSnapshot
	local hour = WorldClock.getVillageHour(nowSeconds, epochSeconds)
	-- Lanjutkan LateNight hingga jam 29 agar transisi tidak melompat di tengah malam.
	local extendedHour = if hour < phases[1].startHour then hour + 24 else hour
	local index = #phases
	while index > 1 and extendedHour < phases[index].startHour do
		index -= 1
	end
	local current = phases[index]
	local following = phases[index % #phases + 1]
	local endHour = following.startHour + (if index == #phases then 24 else 0)
	return {
		villageHour = hour,
		phase = current.name,
		nextPhase = following.name,
		alpha = (extendedHour - current.startHour) / (endHour - current.startHour),
		isNight = current.name == "Evening" or current.name == "LateNight",
	}
end

return WorldClock
