--!strict
-- 3 zones per biome, 66 total. RequiredLevel = 1 + LevelStep * (ZoneIndex - 1).
local Types = require(script.Parent.Parent.Types)
local BiomeConfig = require(script.Parent.BiomeConfig)

local ZONES_PER_BIOME = 3
local ZONE_LENGTH = 150 -- studs along the throw direction
local LEVEL_STEP = 16

local list: { Types.Zone } = {}
for b = 1, BiomeConfig.Count do
	for z = 1, ZONES_PER_BIOME do
		local index = (b - 1) * ZONES_PER_BIOME + z
		list[index] = {
			Index = index,
			BiomeIndex = b,
			ZoneInBiome = z,
			RequiredLevel = 1 + LEVEL_STEP * (index - 1),
			StartDistance = (index - 1) * ZONE_LENGTH,
			EndDistance = index * ZONE_LENGTH,
		}
	end
end

return {
	ZonesPerBiome = ZONES_PER_BIOME,
	ZoneLength = ZONE_LENGTH,
	LevelStep = LEVEL_STEP,
	List = list,
	Count = #list,
}
