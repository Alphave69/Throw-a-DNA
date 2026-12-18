--!strict
-- 22 sequential biomes along the throw direction.
local Types = require(script.Parent.Parent.Types)

-- { Name, ShortName, GroundColor, AccentColor, WallColor (dirt of corridor walls) }
local defs: { { string } } = {
	{ "Sprout Valley", "Sprout", "#7BD448", "#FF7AB8", "#9A6435" },
	{ "Amber Plains", "Amber", "#E8B54A", "#FF8A1F", "#A0602A" },
	{ "Sunstone Dunes", "Sunstone", "#F5D26B", "#FF5E3A", "#C9944F" },
	{ "Wildroot Basin", "Wildroot", "#3E9E4F", "#A8F05C", "#6B4A2B" },
	{ "Coral Kingdom", "Coral", "#3FD0E0", "#FF6F91", "#E0B070" },
	{ "Thunder Cliffs", "Thunder", "#6C7A99", "#FFE135", "#55607A" },
	{ "Crystal Pines", "Crystal", "#9FE7F5", "#C77DFF", "#6F8FA8" },
	{ "Frostbite Lands", "Frostbite", "#E8F6FF", "#4FA3FF", "#9DB7CC" },
	{ "Jurassic Grove", "Jurassic", "#4C8B2B", "#D97B29", "#7A5530" },
	{ "Abyssal Trench", "Abyssal", "#1C2E6B", "#2BF0D0", "#14204A" },
	{ "Magma Core", "Magma", "#3A1A14", "#FF4A1A", "#24100C" },
	{ "Forgotten Empire", "Forgotten", "#C9B28A", "#3FBF9F", "#A38A60" },
	{ "Dreamscape", "Dream", "#F3C6FF", "#7AE0FF", "#C79BE0" },
	{ "Voidwood", "Void", "#2A1B3D", "#B44DFF", "#1A1028" },
	{ "Candy Highlands", "Candy", "#FFB3DE", "#7CF2C2", "#E88AC0" },
	{ "Ghost Lagoon", "Ghost", "#9FB8C9", "#E6FFFF", "#5E7586" },
	{ "Toxic Genesis", "Toxic", "#4F6B1A", "#B6FF2E", "#3B4F14" },
	{ "Chaos Circus", "Chaos", "#FF3B3B", "#FFE135", "#B02A2A" },
	{ "Obsidian Moon", "Obsidian", "#2E2E3A", "#D6D6FF", "#1C1C26" },
	{ "Nebula Gardens", "Nebula", "#3B2A6B", "#FF7AE6", "#2A1C50" },
	{ "Colossus Domain", "Colossus", "#8A7A6A", "#FFC93C", "#6B5E50" },
	{ "Omega Nexus", "Omega", "#101018", "#FF0055", "#000000" },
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
		WallColor = d[5],
	}
end

return { List = list, Count = #list }
