--!strict

-- Jam desa bersama (36 menit dunia nyata = 24 jam desa) untuk pencahayaan & jadwal NPC.
-- Tidak digunakan untuk umur bunga (umur bunga selalu memakai os.time() nyata).

local Types = require("./Types")

type LightingPhase = Types.LightingPhase
type WorldClockSnapshot = Types.WorldClockSnapshot

local SECONDS_PER_VILLAGE_DAY = 36 * 60 -- 2160 detik nyata = 1 hari desa

type PhaseSegment = {
	name: LightingPhase,
	startHour: number,
	endHour: number,
}

-- 7 fase pencahayaan sesuai SPEC.md §3 (urutan berputar 24 jam)
local SEGMENTS: { PhaseSegment } = {
	{ name = "LateNight", startHour = 0, endHour = 5 },
	{ name = "Dawn", startHour = 5, endHour = 7 },
	{ name = "Morning", startHour = 7, endHour = 11 },
	{ name = "Midday", startHour = 11, endHour = 15 },
	{ name = "Afternoon", startHour = 15, endHour = 17 },
	{ name = "GoldenHour", startHour = 17, endHour = 19 },
	{ name = "Evening", startHour = 19, endHour = 23 },
	{ name = "LateNight", startHour = 23, endHour = 24 },
}

local NEXT_PHASE: { [LightingPhase]: LightingPhase } = {
	Dawn = "Morning",
	Morning = "Midday",
	Midday = "Afternoon",
	Afternoon = "GoldenHour",
	GoldenHour = "Evening",
	Evening = "LateNight",
	LateNight = "Dawn",
}

local WorldClock = {}

WorldClock.SECONDS_PER_VILLAGE_DAY = SECONDS_PER_VILLAGE_DAY

function WorldClock.getVillageHour(nowSeconds: number, epochSeconds: number?): number
	local epoch = epochSeconds or 0
	local elapsed = (nowSeconds - epoch) % SECONDS_PER_VILLAGE_DAY
	return (elapsed / SECONDS_PER_VILLAGE_DAY) * 24
end

function WorldClock.getSnapshot(nowSeconds: number, epochSeconds: number?): WorldClockSnapshot
	local hour = WorldClock.getVillageHour(nowSeconds, epochSeconds)
	local currentPhase: LightingPhase = "LateNight"
	local alpha = 0

	for _, seg in ipairs(SEGMENTS) do
		if hour >= seg.startHour and hour < seg.endHour then
			currentPhase = seg.name
			if seg.name == "LateNight" then
				-- LateNight membentang 23:00..24:00 lalu 00:00..05:00 (total 6 jam)
				local nightHours = if hour >= 23 then (hour - 23) else (hour + 1)
				alpha = nightHours / 6
			else
				alpha = (hour - seg.startHour) / (seg.endHour - seg.startHour)
			end
			break
		end
	end

	return {
		villageHour = hour,
		phase = currentPhase,
		nextPhase = NEXT_PHASE[currentPhase],
		alpha = math.clamp(alpha, 0, 1),
		isNight = hour >= 19 or hour < 5,
	}
end

return WorldClock
