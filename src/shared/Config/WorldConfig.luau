--!strict
-- World layout, palette and decoration settings (studs). Pure data.
-- Axes: +Z is the throw direction. The hub spans x = -Hub.Width/2..+Hub.Width/2, z = 0..Hub.Depth.
-- Labs stand in one row at the back (low z); the corridor opens at the front centre (z = Hub.Depth).
-- "Left" for a player facing the corridor is +X.
-- Scale reference: a default R15 character is ~5.5 studs tall.

return {
	-- Classic studded plastic look via SurfaceType.Studs on block tops (no per-stud parts),
	-- plus big real studs (cylinders) on wall caps and kiosk roofs so the toy look reads from afar.
	UseStuds = true,
	BigStuds = { Diameter = 1.8, Height = 0.6, Spacing = 4 },

	-- Compact plateau (Phase 1.2.1: ~3x smaller than Phase 1.2). Ground top is y = 0.
	Hub = {
		Width = 232,
		Depth = 86,
		PixelTile = 4, -- grass "pixels"
		PixelFill = 0.45, -- share of pixels that get a non-base shade
	},

	-- Perimeter terrain of the plateau: low grass ledge in front of a dirt wall with a grass cap.
	Walls = {
		Height = 20, -- top of the dirt (cap sits on top)
		Thickness = 12,
		LedgeHeight = 3,
		LedgeWidth = 6,
		CapHeight = 2,
		DripScale = 0.4,
		TreeScale = { 0.45, 0.6 },
		TreeSpacing = 24,
	},

	-- Pens (open fenced labs). Row along the back; entrance in the middle of the front side.
	Plot = {
		Count = 6,
		Width = 32, -- room for roaming mutants (Titanic ~4.5x a Normal one)
		Depth = 40,
		Gap = 5,
		BackZ = 7, -- pens span z = BackZ..BackZ + Depth
		FloorTop = 0.4,
		EntranceWidth = 8,
		FenceHeight = 1.5, -- knee height of an R15 character
		FencePostSpacing = 4,
		PixelTile = 4,
		-- Personal pull-up bar and DNA shop stand OUTSIDE the pen, in front of the entrance.
		Bar = { OffsetX = 10, OffsetZ = 5, Height = 8, Width = 5 }, -- bar is jump-reachable (R15 reach ~6.5, jump ~7)
		Shop = { OffsetX = -10, OffsetZ = 5, Width = 6, CounterHeight = 3, RoofHeight = 7.4 },
		Sign = { Width = 10, Height = 3.5, Bottom = 6.6 }, -- bottom above head height (5.5)
		SpawnOffsetZ = 3, -- in front of the entrance, between bar and shop
	},

	-- Valley the capsule is thrown into. The plateau ends in a cliff at z = Hub.Depth.
	Corridor = {
		Width = 120, -- walkable valley floor; ledges and walls are outside it
		FloorY = -16, -- valley floor top (16 studs below the plateau)
		LedgeWidth = 8,
		LedgeHeight = 6, -- above the valley floor
		WallThickness = 16,
		CheckerTileX = 30,
		CheckerTileZ = 50,
		DetailedBiomes = 3, -- first N biomes get denser decoration, hanging grass and studded arches
		DripScale = 0.7,
		ArchHeight = 30, -- above the valley floor
		PropScale = { Wall = { 0.6, 0.9 }, Ledge = 0.35, Floor = { 0.4, 0.55 } },
		-- Blocky stairs from the valley back up to the plateau, against the cliff.
		Stairs = { Side = -1, Run = 1.6, Width = 6, GapFromZone = 3 },
	},

	-- Orange zone on the front edge of the plateau, right above the cliff.
	ThrowZone = {
		Width = 40,
		ZMin = 72,
		ZMax = 86,
		RaiseY = 1, -- one-stud step up onto the zone
		EdgeBarrier = 6, -- invisible wall on the cliff side of the zone so players do not fall while throwing
		CheckerTile = 4,
		ServerPadding = 4, -- tolerance for the server-side "is in zone" check (latency)
		LandingSpreadX = 35, -- capsule lands within +-this of the valley centre line
	},

	ThrowOriginZ = 86, -- distance 0 (start of biome 1) = the cliff edge of the plateau

	SpawnZ = 62,
	Leaderboards = { X = 84, Z = 78, Width = 10, Height = 8, Gap = 3, Bottom = 4 },
	Seller = { X = -86, Z = 76, Scale = 0.45 },

	Palette = {
		GrassA = "#36B526",
		GrassB = "#4CD236",
		GrassC = "#2A9A1E",
		LabGrassA = "#6FDB45",
		LabGrassB = "#86EA5C",
		Dirt = "#A2622C",
		DirtDark = "#7A4B27",
		Wood = "#D48C45",
		WoodDark = "#8E5A2E",
		Trunk = "#8A5A2B",
		Leaves = "#2FBF2F",
		LeavesLight = "#5EE04A",
		OrangeA = "#FF8C12",
		OrangeB = "#FFAA33",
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
