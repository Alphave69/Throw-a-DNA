--!strict
-- 22 sequential biomes along the throw direction.
local Types = require(script.Parent.Parent.Types)

-- { Name, ShortName, GroundColor, AccentColor, Material }
local defs: { { string } } = {
	{ "Sprout Valley", "Sprout", "#7BD448", "#FF7AB8", "Grass" },
	{ "Amber Plains", "Amber", "#E8B54A", "#FF8A1F", "Grass" },
	{ "Sunstone Dunes", "Sunstone", "#F5D26B", "#FF5E3A", "Sand" },
	{ "Wildroot Basin", "Wildroot", "#3E9E4F", "#A8F05C", "LeafyGrass" },
	{ "Coral Kingdom", "Coral", "#3FD0E0", "#FF6F91", "Sand" },
	{ "Thunder Cliffs", "Thunder", "#6C7A99", "#FFE135", "Slate" },
	{ "Crystal Pines", "Crystal", "#9FE7F5", "#C77DFF", "Glacier" },
	{ "Frostbite Lands", "Frostbite", "#E8F6FF", "#4FA3FF", "Snow" },
	{ "Jurassic Grove", "Jurassic", "#4C8B2B", "#D97B29", "Grass" },
	{ "Abyssal Trench", "Abyssal", "#1C2E6B", "#2BF0D0", "Basalt" },
	{ "Magma Core", "Magma", "#3A1A14", "#FF4A1A", "CrackedLava" },
	{ "Forgotten Empire", "Forgotten", "#C9B28A", "#3FBF9F", "Sandstone" },
	{ "Dreamscape", "Dream", "#F3C6FF", "#7AE0FF", "SmoothPlastic" },
	{ "Voidwood", "Void", "#2A1B3D", "#B44DFF", "Ground" },
	{ "Candy Highlands", "Candy", "#FFB3DE", "#7CF2C2", "SmoothPlastic" },
	{ "Ghost Lagoon", "Ghost", "#9FB8C9", "#E6FFFF", "Mud" },
	{ "Toxic Genesis", "Toxic", "#4F6B1A", "#B6FF2E", "Mud" },
	{ "Chaos Circus", "Chaos", "#FF3B3B", "#FFE135", "SmoothPlastic" },
	{ "Obsidian Moon", "Obsidian", "#2E2E3A", "#D6D6FF", "Basalt" },
	{ "Nebula Gardens", "Nebula", "#3B2A6B", "#FF7AE6", "Grass" },
	{ "Colossus Domain", "Colossus", "#8A7A6A", "#FFC93C", "Rock" },
	{ "Omega Nexus", "Omega", "#101018", "#FF0055", "Neon" },
}

local list: { Types.Biome } = {}
for i, d in defs do
	list[i] = {
		Index = i,
		Id = (string.gsub(d[1], " ", "")),
		Name = d[1],
		ShortName = d[2],
		GroundColor = d[3],
		AccentColor = d[4],
		Material = d[5],
	}
end

return { List = list, Count = #list }
