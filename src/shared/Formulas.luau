--!strict
-- Pure game math. No Roblox APIs: tested with Lune (tests/run.luau).
-- Randomness is injected as rng(): number in [0, 1).
local EconomyConfig = require(script.Parent.Config.EconomyConfig)
local TrainingConfig = require(script.Parent.Config.TrainingConfig)
local ZoneConfig = require(script.Parent.Config.ZoneConfig)
local ThrowConfig = require(script.Parent.Config.ThrowConfig)
local WorldConfig = require(script.Parent.Config.WorldConfig)

local Formulas = {}

function Formulas.strengthRequired(level: number): number
	return math.ceil(TrainingConfig.LevelCostBase * level ^ TrainingConfig.LevelCostExponent)
end

-- Spends strength on as many level-ups as it pays for. Returns newLevel, leftoverStrength.
function Formulas.applyLevelUps(level: number, strength: number): (number, number)
	while level < TrainingConfig.MaxLevel do
		local cost = Formulas.strengthRequired(level)
		if strength < cost then
			break
		end
		strength -= cost
		level += 1
	end
	return level, strength
end

function Formulas.zoneRequiredLevel(zoneIndex: number): number
	return 1 + ZoneConfig.LevelStep * (zoneIndex - 1)
end

-- Furthest zone the level unlocks. Only Level matters: Strength never extends range.
function Formulas.maxZoneForLevel(level: number): number
	local zone = math.floor((level - 1) / ZoneConfig.LevelStep) + 1
	return math.clamp(zone, 1, ZoneConfig.Count)
end

function Formulas.zoneAtDistance(distance: number): number
	return math.clamp(math.floor(distance / ZoneConfig.ZoneLength) + 1, 1, ZoneConfig.Count)
end

function Formulas.biomeBaseIncome(biomeIndex: number): number
	return EconomyConfig.BiomeIncomeBase * EconomyConfig.BiomeIncomeGrowth ^ (biomeIndex - 1)
end

function Formulas.income(baseIncome: number, sizeMultiplier: number, mutationMultiplier: number): number
	return baseIncome * sizeMultiplier * mutationMultiplier
end

-- Slider marker position 0..1 (triangle wave) after `elapsed` seconds.
function Formulas.sliderPosition(elapsed: number): number
	local period = ThrowConfig.SliderPeriod
	local t = (elapsed % period) / period -- 0..1
	return if t < 0.5 then t * 2 else 2 - t * 2
end

-- 1 at the centre of the bar, 0 at either end.
function Formulas.accuracy(position: number): number
	return math.clamp(1 - math.abs(position - 0.5) * 2, 0, 1)
end

function Formulas.timingLuck(accuracy: number): number
	return ThrowConfig.TimingLuckMin + (ThrowConfig.TimingLuckMax - ThrowConfig.TimingLuckMin) * accuracy
end

function Formulas.luck(capsuleMultiplier: number, timingLuck: number, zoneIndex: number): number
	return capsuleMultiplier * timingLuck * (1 + ThrowConfig.DistanceLuckPerZone * (zoneIndex - 1))
end

-- Weights ordered common -> rare. Luck boosts entry i by luck^((i-1)/(n-1)):
-- the first entry is unchanged, the rarest is multiplied by the full luck.
function Formulas.luckWeights(weights: { number }, luck: number): { number }
	local n = #weights
	local out = table.create(n)
	for i, w in weights do
		out[i] = if n > 1 then w * luck ^ ((i - 1) / (n - 1)) else w
	end
	return out
end

function Formulas.weightedPick(weights: { number }, luck: number, rng: () -> number): number
	local adjusted = Formulas.luckWeights(weights, luck)
	local total = 0
	for _, w in adjusted do
		total += w
	end
	local r = rng() * total
	for i, w in adjusted do
		r -= w
		if r < 0 then
			return i
		end
	end
	return #adjusted -- float edge case
end

-- Is a point (x, z) inside the orange throw zone? padding widens it (server latency tolerance).
function Formulas.inThrowZone(x: number, z: number, padding: number?): boolean
	local zone = WorldConfig.ThrowZone
	local pad = padding or 0
	return math.abs(x) <= zone.Width / 2 + pad and z >= zone.ZMin - pad and z <= zone.ZMax + pad
end

return Formulas
