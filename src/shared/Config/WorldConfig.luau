--!strict
-- World layout, palette and decoration settings (studs). Pure data.
-- Axes: +Z is the throw direction. The hub spans x = -Hub.Width/2..+Hub.Width/2, z = 0..Hub.Depth.
-- Labs stand in one row at the back (low z); the corridor opens at the front centre (z = Hub.Depth).
-- "Left" for a player facing the corridor is +X.
-- Scale reference: a default R15 character is ~5.5 studs tall.

return {
	-- Classic studded plastic look via SurfaceType.Studs on block tops (no per-stud parts).
	UseStuds = true,

	Hub = {
		Width = 660,
		Depth = 220,
		CheckerTile = 20,
	},

	-- Perimeter terrain: a low grass ledge in front of a tall dirt wall with a grass cap.
	Walls = {
		Height = 44,
		Thickness = 40,
		LedgeHeight = 14,
		LedgeWidth = 16,
		CapHeight = 3,
	},

	Plot = {
		Count = 6,
		Size = 80,
		Gap = 20,
		CenterZ = 62, -- labs span z = 22..102
		EntranceWidth = 24,
		FenceHeight = 7,
		CheckerTile = 10,
	},

	Corridor = {
		Width = 220, -- walkable floor; ledges and walls are outside it
		CheckerTileX = 55,
		CheckerTileZ = 50,
		DetailedBiomes = 3, -- first N biomes get denser decoration
	},

	ThrowZone = {
		Width = 140,
		ZMin = 180,
		ZMax = 220,
		CheckerTile = 10,
		ServerPadding = 4, -- tolerance for the server-side "is in zone" check (latency)
	},

	ThrowOriginZ = 220, -- distance 0 (start of biome 1) = front edge of the hub

	SpawnZ = 150,
	Leaderboards = { X = 240, Z = 196, Width = 30, Gap = 6 },
	Seller = { X = -245, Z = 190 },

	Palette = {
		GrassA = "#7CDB3A",
		GrassB = "#93E84F",
		LabGrassA = "#A7E46C",
		LabGrassB = "#B7EE80",
		Dirt = "#9A6435",
		DirtDark = "#7A4B27",
		Wood = "#C68A4E",
		WoodDark = "#8E5A2E",
		Trunk = "#8A5A2B",
		Leaves = "#3FBF3F",
		LeavesLight = "#6BDB4A",
		OrangeA = "#FF9A1F",
		OrangeB = "#FFB347",
		OrangeGlow = "#FFE08A",
		Stone = "#A9B4C2",
		White = "#FFFFFF",
		Glass = "#DDF6FF",
		Skin = "#FFD7A8",
		Board = "#2C3350",
	},

	-- Per-lab accent colours (fence gate, sign, kiosk roof).
	PlotColors = { "#3FA9FF", "#FF7AB8", "#FFC21F", "#A57CFF", "#2DD4BF", "#FF8A3D" },

	-- Decoration templates used in each biome (see server/World/Props).
	BiomeProps = {
		{ "Tree", "Flower", "Bush" }, -- Sprout Valley
		{ "Tree", "Bush", "Rock" }, -- Amber Plains
		{ "Cactus", "Rock", "Bush" }, -- Sunstone Dunes
		{ "Tree", "Mushroom", "Bush" }, -- Wildroot Basin
		{ "Coral", "Rock" }, -- Coral Kingdom
		{ "Rock", "Crystal" }, -- Thunder Cliffs
		{ "Pine", "Crystal" }, -- Crystal Pines
		{ "Pine", "Rock" }, -- Frostbite Lands
		{ "Tree", "Bush", "Rock" }, -- Jurassic Grove
		{ "Coral", "Crystal" }, -- Abyssal Trench
		{ "Rock", "Crystal" }, -- Magma Core
		{ "Pillar", "Rock" }, -- Forgotten Empire
		{ "Mushroom", "Crystal" }, -- Dreamscape
		{ "Tree", "Crystal" }, -- Voidwood
		{ "Lollipop", "Mushroom" }, -- Candy Highlands
		{ "Tree", "Rock" }, -- Ghost Lagoon
		{ "Mushroom", "Crystal" }, -- Toxic Genesis
		{ "Pillar", "Lollipop" }, -- Chaos Circus
		{ "Rock", "Crystal" }, -- Obsidian Moon
		{ "Flower", "Crystal" }, -- Nebula Gardens
		{ "Pillar", "Rock" }, -- Colossus Domain
		{ "Crystal", "Pillar" }, -- Omega Nexus
	},
}
