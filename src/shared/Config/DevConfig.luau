--!strict
-- Technical test scene, Roblox Studio only (never in live servers).
return {
	-- Mutants given once to an empty Studio save, so equipment and appearance can be tried
	-- before capsules exist: { species, size, variant }.
	StudioMutants = {
		{ "Sproutling", "Normal", "Normal" },
		{ "Sproutling", "Titanic", "Rainbow" },
		{ "BabySlime", "Big", "Ruby" },
	},
	-- Flat test platform of plain Parts (technical only; real locations are Blender assets).
	Platform = { Size = { 160, 2, 160 }, Color = "#6FA84A" },
}
