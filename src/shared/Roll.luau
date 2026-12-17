--!strict
-- Rolls a mutant (species, size, mutation) for a zone. Pure; rng injected.
local Types = require(script.Parent.Types)
local Formulas = require(script.Parent.Formulas)
local ZoneConfig = require(script.Parent.Config.ZoneConfig)
local EconomyConfig = require(script.Parent.Config.EconomyConfig)
local MutantConfig = require(script.Parent.Config.MutantConfig)
local SizeConfig = require(script.Parent.Config.SizeConfig)
local MutationConfig = require(script.Parent.Config.MutationConfig)

local sizeChances: { number } = {}
for i, s in SizeConfig.List do
	sizeChances[i] = s.Chance
end
local mutationChances: { number } = {}
for i, m in MutationConfig.List do
	mutationChances[i] = m.Chance
end

local Roll = {}

function Roll.mutant(zoneIndex: number, luck: number, rng: () -> number): Types.RollResult
	local zone = ZoneConfig.List[zoneIndex]
	local species = MutantConfig.ByBiome[zone.BiomeIndex]
	local slot = Formulas.weightedPick(MutantConfig.SlotWeights, luck, rng)
	return {
		MutantId = species[slot].Id,
		Size = SizeConfig.List[Formulas.weightedPick(sizeChances, luck, rng)].Id,
		Mutation = MutationConfig.List[Formulas.weightedPick(mutationChances, luck, rng)].Id,
	}
end

-- Unknown ids (e.g. a save made with an older config) earn 0 instead of erroring.
function Roll.income(mutantId: string, sizeId: string, mutationId: string): number
	local def, size, mutation = MutantConfig.ById[mutantId], SizeConfig.ById[sizeId], MutationConfig.ById[mutationId]
	if not (def and size and mutation) then
		return 0
	end
	return Formulas.income(def.BaseIncome, size.IncomeMultiplier, mutation.IncomeMultiplier)
end

-- Income per second of an inventory: only the best PlotCapacity mutants earn (lab slots).
function Roll.incomePerSecond(inventory: { Types.MutantInstance }): number
	local incomes = table.create(#inventory)
	for i, m in inventory do
		incomes[i] = Roll.income(m.MutantId, m.Size, m.Mutation)
	end
	table.sort(incomes, function(a, b)
		return a > b
	end)
	local total = 0
	for i = 1, math.min(#incomes, EconomyConfig.PlotCapacity) do
		total += incomes[i]
	end
	return total
end

return Roll
