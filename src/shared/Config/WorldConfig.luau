--!strict
-- World layout, palette and decoration settings (studs). Pure data.
-- Axes: +Z is the throw direction. The hub spans x = -Hub.Width/2..+Hub.Width/2, z = 0..Hub.Depth.
-- Labs stand in one row at the back (low z); the corridor opens at the front centre (z = Hub.Depth).
-- "Left" for a player facing the corridor is +X.
-- Scale reference: a default R15 character is ~5.5 studs tall.

return {
	-- Soft cartoon look: smooth plastic everywhere. Classic studs only on a few toy props
	-- (kiosk counters, crates, the pull-up pad), opted in per part.
	UseStuds = false,

	-- Plateau (starting territory). Ground top is y = 0.
	Hub = {
		Width = 280,
		Depth = 104,
		PixelTile = 3, -- small grass "pixels" (flat squares, no studs)
		PixelFill = 0.35, -- share of pixels that get a shade
		PixelShade = 0.1, -- how far a pixel shade is from the base green
	},

	-- Perimeter terrain of the plateau: low grass ledge in front of a dirt wall with a grass cap.
	Walls = {
		Height = 20, -- top of the dirt (cap sits on top)
		Thickness = 12,
		LedgeHeight = 3,
		LedgeWidth = 6,
		CapHeight = 2,
		LipScale = 1.2, -- rounded grass lip along exposed cap edges (x CapHeight)
		DirtBand = 5, -- height of the dirt strata
		DirtBandShade = 0.2, -- every other stratum is this much darker (cartoon contrast)
		-- Flat round pebbles on the plateau's inner wall faces (cartoon dirt texture).
		Pebbles = { PerArea = 1 / 22, Diameter = { 0.8, 1.7 }, Proud = 0.2, Dark = 0.32, Light = 0.22 },
		TreeScale = { 0.45, 0.6 },
		TreeSpacing = 28,
	},

	-- Pens (open fenced labs). Row in the middle of the plateau, free space behind and beside it.
	Plot = {
		Count = 6,
		Width = 32, -- a Titanic (x12) Baby Slime is ~28 wide: it fills most of the pen
		Depth = 40,
		Gap = 5,
		BackZ = 20, -- pens span z = BackZ..BackZ + Depth
		FloorTop = 0.4,
		EntranceWidth = 8,
		FenceHeight = 3.8, -- chest height of an R15 character
		FencePostSpacing = 4,
		FencePost = 0.6,
		FenceRail = 0.35,
		PixelTile = 3,
		-- Personal pull-up bar and DNA shop stand OUTSIDE the pen, in front of the entrance.
		Bar = { OffsetX = 12.5, OffsetZ = 7, Height = 8, Width = 5 }, -- bar is jump-reachable (R15 reach ~6.5, jump ~7)
		Shop = { OffsetX = -12.5, OffsetZ = 7, Width = 6, CounterHeight = 3, RoofHeight = 7.4 },
		-- Small plates on the front fence, either side of the entrance.
		Sign = { OffsetX = -7, Width = 5, Height = 2.6, CenterY = 2.6 },
		Capacity = { OffsetX = 7, Width = 5, Height = 2.6, CenterY = 2.6 },
		SpawnOffsetZ = 3, -- in front of the entrance, between bar and shop
	},

	-- Valley the capsule is thrown into. The plateau ends in a cliff at z = Hub.Depth.
	-- Players cannot walk down: the throw strip has an invisible wall along the cliff.
	Corridor = {
		Width = 100, -- valley floor; ledges and walls are outside it
		FloorY = -16, -- valley floor top (16 studs below the plateau)
		LedgeWidth = 8,
		LedgeHeight = 6, -- above the valley floor
		WallThickness = 16,
		CheckerTileX = 25,
		CheckerTileZ = 50,
		CheckerShade = 0.05,
		DetailedBiomes = 3, -- first N biomes get denser decoration
		PropScale = { Wall = { 0.6, 0.9 }, Ledge = 0.35, Floor = { 0.4, 0.55 } },
	},

	-- Narrow orange strip along the whole cliff edge, valley wall to valley wall.
	ThrowZone = {
		Width = 116, -- = Corridor.Width + 2 * Corridor.LedgeWidth
		ZMin = 98,
		ZMax = 104,
		RaiseY = 0.4,
		CheckerTile = 4,
		GlowTransparency = 0.45, -- soft glow on the back edge
		EdgeBarrier = 12, -- invisible wall over the cliff: higher than a jump
		ServerPadding = 4, -- tolerance for the server-side "is in zone" check (latency)
		LandingSpreadX = 35, -- capsule lands within +-this of the valley centre line
	},

	ThrowOriginZ = 104, -- distance 0 (start of biome 1) = the cliff edge of the plateau

	SpawnZ = 84,
	-- Wall panels on the left (+X) wall, above the side ledge. Z = centre of the middle panel.
	Leaderboards = { Z = 72, Width = 12, Gap = 2, Bottom = 7, Height = 7, HeaderHeight = 2.2 },
	Seller = { X = -106, Z = 86, Scale = 0.45 },

	Palette = {
		GrassA = "#55BE3C",
		GrassB = "#62C848",
		GrassC = "#47AC34",
		LabGrassA = "#74CC4C",
		LabGrassB = "#84D55C",
		Dirt = "#B0683A",
		DirtDark = "#7A4B27",
		Wood = "#D48C45",
		WoodDark = "#8E5A2E",
		Trunk = "#8A5A2B",
		Leaves = "#40B23F",
		LeavesLight = "#6CD256",
		OrangeA = "#FF9A2E",
		OrangeB = "#FFAE4D",
		OrangeGlow = "#FFD27A",
		Stone = "#A9B4C2",
		White = "#FFFFFF",
		Glass = "#DDF6FF",
		Skin = "#FFD7A8",
		Board = "#2C3350",
	},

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
