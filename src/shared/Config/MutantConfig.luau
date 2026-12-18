--!strict
-- 8 base mutants per biome (176 total). Names are placeholders: "<Biome short name> <Archetype>".
-- Slot s in biome b has rarity index s + round((b-1) * 8 / 21): biome 1 spans
-- Common..Divine, biome 22 spans Celestial..Omega.
local Types = require(script.Parent.Parent.Types)
local Formulas = require(script.Parent.Parent.Formulas)
local BiomeConfig = require(script.Parent.BiomeConfig)
local RarityConfig = require(script.Parent.RarityConfig)

local ARCHETYPES = { "Blob", "Hopper", "Crawler", "Flapper", "Stomper", "Spiker", "Serpent", "Titan" }
-- Final names for mutants that already have their own model (ids stay as they are).
local NAMES: { [string]: string } = { SproutValley_Blob = "Baby Slime", SproutValley_Hopper = "Sproutling" }
-- Relative chance of each slot inside a biome (percent, sums to 100), before luck.
local SLOT_WEIGHTS = { 40, 25, 15, 10, 5, 3, 1.5, 0.5 }

local list: { Types.MutantDef } = {}
local byId: { [string]: Types.MutantDef } = {}
local byBiome: { { Types.MutantDef } } = {}

for _, biome in BiomeConfig.List do
	local shift = math.floor((biome.Index - 1) * 8 / 21 + 0.5)
	local inBiome: { Types.MutantDef } = {}
	for slot, archetype in ARCHETYPES do
		local rarityIndex = math.min(slot + shift, #RarityConfig.List)
		local def: Types.MutantDef = {
			Id = biome.Id .. "_" .. archetype,
			Name = NAMES[biome.Id .. "_" .. archetype] or (biome.ShortName .. " " .. archetype),
			BiomeIndex = biome.Index,
			Slot = slot,
			Archetype = archetype,
			RarityIndex = rarityIndex,
			BaseIncome = Formulas.biomeBaseIncome(biome.Index) * RarityConfig.List[rarityIndex].IncomeMultiplier,
		}
		table.insert(list, def)
		inBiome[slot] = def
		byId[def.Id] = def
	end
	byBiome[biome.Index] = inBiome
end

return {
	Archetypes = ARCHETYPES,
	SlotWeights = SLOT_WEIGHTS,
	List = list,
	ById = byId,
	ByBiome = byBiome,
}
