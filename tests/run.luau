--!strict
-- Config and formula tests. Run from the repo root: lune run tests/run.luau
local fs = require("@lune/fs")
local Shim = require("./shim")
local Shared = Shim.root("src/shared")
local Formulas = Shim.require(Shared.Formulas)
local Roll = Shim.require(Shared.Roll)
local Format = Shim.require(Shared.Format)
local EconomyConfig = Shim.require(Shared.Config.EconomyConfig)
local BiomeConfig = Shim.require(Shared.Config.BiomeConfig)
local ZoneConfig = Shim.require(Shared.Config.ZoneConfig)
local RarityConfig = Shim.require(Shared.Config.RarityConfig)
local SizeConfig = Shim.require(Shared.Config.SizeConfig)
local MutationConfig = Shim.require(Shared.Config.MutationConfig)
local MutantConfig = Shim.require(Shared.Config.MutantConfig)
local CapsuleConfig = Shim.require(Shared.Config.CapsuleConfig)
local TrainingConfig = Shim.require(Shared.Config.TrainingConfig)
local WorldConfig = Shim.require(Shared.Config.WorldConfig)
local CreatureConfig = Shim.require(Shared.Config.CreatureConfig)
local CreatureAnim = Shim.require(Shared.CreatureAnim)
local CreatureMesh = Shim.require(Shared.CreatureMesh)
local SproutShape = Shim.require(Shared.SproutShape)
local SproutAnim = Shim.require(Shared.SproutAnim)
local LeafMesh = Shim.require(Shared.LeafMesh)

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local results = { pcall(fn) }
	local ok, err = results[1], results[2]
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function near(a: number, b: number, eps: number, what: string)
	assert(math.abs(a - b) <= eps, string.format("%s: expected %.6f, got %.6f", what, b, a))
end

-- Seeded rng (Luau's math.random is PCG) so sampling tests are reproducible.
local function makeRng(seed: number): () -> number
	math.randomseed(seed)
	return math.random
end

test("22 biomes in the specified order", function()
	assert(BiomeConfig.Count == 22, "biome count")
	assert(BiomeConfig.List[1].Name == "Sprout Valley", "first")
	assert(BiomeConfig.List[10].Name == "Abyssal Trench", "tenth")
	assert(BiomeConfig.List[22].Name == "Omega Nexus", "last")
end)

test("66 zones, contiguous, level formula", function()
	assert(ZoneConfig.Count == 66, "zone count")
	for i, z in ZoneConfig.List do
		assert(z.Index == i, "index")
		assert(z.RequiredLevel == 1 + 16 * (i - 1), "required level " .. i)
		assert(z.BiomeIndex == math.ceil(i / 3), "biome of zone " .. i)
		if i > 1 then
			assert(z.StartDistance == ZoneConfig.List[i - 1].EndDistance, "contiguous " .. i)
		end
	end
end)

test("16 rarities in the exact order", function()
	local expected = {
		"Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine",
		"Celestial", "Eternal", "Cosmic", "Supreme", "Sovereign", "Astral", "Godly", "Omega",
	}
	assert(#RarityConfig.List == 16, "count")
	for i, id in expected do
		assert(RarityConfig.List[i].Id == id, "rarity " .. i)
		if i > 1 then
			assert(RarityConfig.List[i].IncomeMultiplier > RarityConfig.List[i - 1].IncomeMultiplier, "increasing")
		end
	end
end)

local function checkTiers(list: { any }, name: string)
	local sum = 0
	for i, t in list do
		assert(t.Chance > 0, name .. " chance > 0")
		sum += t.Chance
		if i > 1 then
			assert(t.Chance < list[i - 1].Chance, name .. " chances decreasing at " .. t.Id)
			assert(t.IncomeMultiplier > list[i - 1].IncomeMultiplier, name .. " multipliers increasing at " .. t.Id)
		end
	end
	near(sum, 100, 1e-9, name .. " chance sum")
end

test("size chances sum to 100% and match spec", function()
	checkTiers(SizeConfig.List, "size")
	assert(#SizeConfig.List == 7, "7 sizes")
	assert(SizeConfig.ById.Titanic.Chance == 0.01 and SizeConfig.ById.Titanic.IncomeMultiplier == 25, "titanic")
end)

test("mutation chances sum to 100% and match spec", function()
	checkTiers(MutationConfig.List, "mutation")
	assert(#MutationConfig.List == 6, "6 mutations")
	assert(MutationConfig.ById.Quantum.Chance == 0.05 and MutationConfig.ById.Quantum.IncomeMultiplier == 30, "quantum")
end)

test("slot weights sum to 100%", function()
	local sum = 0
	for _, w in MutantConfig.SlotWeights do
		sum += w
	end
	near(sum, 100, 1e-9, "slot sum")
end)

test("176 unique mutants, 8 per biome, valid rarities", function()
	assert(#MutantConfig.List == 176, "count")
	local seen = {}
	for _, m in MutantConfig.List do
		assert(not seen[m.Id], "duplicate id " .. m.Id)
		seen[m.Id] = true
		assert(RarityConfig.List[m.RarityIndex] ~= nil, "rarity of " .. m.Id)
		assert(m.BaseIncome > 0, "income of " .. m.Id)
	end
	for b = 1, 22 do
		assert(#MutantConfig.ByBiome[b] == 8, "8 in biome " .. b)
	end
	assert(MutantConfig.ByBiome[1][1].RarityIndex == 1, "first is Common")
	assert(MutantConfig.ByBiome[22][8].RarityIndex == 16, "last is Omega")
end)

test("biome base income formula", function()
	near(Formulas.biomeBaseIncome(1), 5, 1e-9, "biome 1")
	near(Formulas.biomeBaseIncome(3), 5 * 2.2 ^ 2, 1e-9, "biome 3")
end)

test("income = base * size * mutation", function()
	local m = MutantConfig.ByBiome[2][3]
	near(Roll.income(m.Id, "Huge", "Ruby"), m.BaseIncome * 2.5 * 4, 1e-6, "income")
end)

test("strength required formula", function()
	assert(Formulas.strengthRequired(1) == 10, "level 1")
	assert(Formulas.strengthRequired(16) == math.ceil(10 * 16 ^ 1.25), "level 16")
end)

test("level-ups spend strength exactly", function()
	local level, left = Formulas.applyLevelUps(1, 10 + Formulas.strengthRequired(2) + 3)
	assert(level == 3 and left == 3, "got " .. level .. "/" .. left)
	level, left = Formulas.applyLevelUps(5, 0)
	assert(level == 5 and left == 0, "no strength, no level")
end)

test("strength cannot bypass level gating", function()
	-- Range depends on Level only; huge leftover strength changes nothing.
	assert(Formulas.maxZoneForLevel(1) == 1, "level 1")
	assert(Formulas.maxZoneForLevel(16) == 1, "level 16")
	assert(Formulas.maxZoneForLevel(17) == 2, "level 17")
	assert(Formulas.maxZoneForLevel(10 ^ 9) == 66, "cap at 66")
	for z = 1, 66 do
		assert(Formulas.maxZoneForLevel(Formulas.zoneRequiredLevel(z)) == z, "unlock zone " .. z)
		if z > 1 then
			assert(Formulas.maxZoneForLevel(Formulas.zoneRequiredLevel(z) - 1) == z - 1, "locked zone " .. z)
		end
	end
	local level = Formulas.applyLevelUps(1, 10 ^ 300)
	assert(level == TrainingConfig.MaxLevel, "level-up loop is bounded")
end)

test("timing: slider, accuracy, luck 1.0-2.0", function()
	near(Formulas.sliderPosition(0), 0, 1e-9, "start")
	near(Formulas.sliderPosition(0.3), 0.5, 1e-9, "quarter period = centre")
	near(Formulas.accuracy(0.5), 1, 1e-9, "centre accuracy")
	near(Formulas.timingLuck(0), 1, 1e-9, "min luck")
	near(Formulas.timingLuck(1), 2, 1e-9, "max luck")
end)

test("zone at distance matches zone bounds", function()
	for _, z in ZoneConfig.List do
		assert(Formulas.zoneAtDistance(z.StartDistance + 1) == z.Index, "zone " .. z.Index)
	end
end)

test("capsules: prices and luck increase", function()
	for i, c in CapsuleConfig.List do
		if i > 1 then
			assert(c.Price > CapsuleConfig.List[i - 1].Price, "price " .. c.Id)
			assert(c.LuckMultiplier > CapsuleConfig.List[i - 1].LuckMultiplier, "luck " .. c.Id)
		end
	end
	assert(CapsuleConfig.ById[CapsuleConfig.Default].Price == 0, "default capsule is free")
end)

test("luck never lowers rare weights", function()
	local base = { 85, 10, 3.5, 1, 0.4, 0.09, 0.01 }
	local w = Formulas.luckWeights(base, 3)
	assert(w[1] == base[1], "common unchanged")
	near(w[7], 0.03, 1e-12, "rarest x luck")
	for i = 2, 7 do
		assert(w[i] > base[i], "boosted " .. i)
	end
end)

local function sample(chances: { number }, luck: number, n: number, seed: number): { number }
	local rng = makeRng(seed)
	local counts = table.create(#chances, 0)
	for _ = 1, n do
		local i = Formulas.weightedPick(chances, luck, rng)
		counts[i] += 1
	end
	return counts
end

test("sampling matches size chances (luck 1)", function()
	local chances = {}
	for i, s in SizeConfig.List do
		chances[i] = s.Chance
	end
	local n = 400000
	local counts = sample(chances, 1, n, 42)
	for i, c in chances do
		local p = c / 100
		local sigma = math.sqrt(p * (1 - p) / n)
		near(counts[i] / n, p, 5 * sigma + 1e-6, "size " .. SizeConfig.List[i].Id)
	end
end)

test("sampling matches mutation chances (luck 1)", function()
	local chances = {}
	for i, m in MutationConfig.List do
		chances[i] = m.Chance
	end
	local n = 400000
	local counts = sample(chances, 1, n, 7)
	for i, c in chances do
		local p = c / 100
		local sigma = math.sqrt(p * (1 - p) / n)
		near(counts[i] / n, p, 5 * sigma + 1e-6, "mutation " .. MutationConfig.List[i].Id)
	end
end)

test("sampling with luck shifts towards rarer tiers", function()
	local n = 200000
	local plain = sample(MutantConfig.SlotWeights, 1, n, 3)
	local lucky = sample(MutantConfig.SlotWeights, 4, n, 3)
	assert(lucky[8] > plain[8] * 2, "rarest slot more common with luck")
	assert(lucky[1] < plain[1], "commonest slot less common with luck")
end)

test("roll returns valid ids in the zone's biome", function()
	local rng = makeRng(99)
	for zone = 1, 66 do
		local r = Roll.mutant(zone, 2, rng)
		local def = MutantConfig.ById[r.MutantId]
		assert(def and def.BiomeIndex == ZoneConfig.List[zone].BiomeIndex, "biome of roll in zone " .. zone)
		assert(SizeConfig.ById[r.Size] and MutationConfig.ById[r.Mutation], "tiers")
	end
end)

test("only the best PlotCapacity mutants earn", function()
	local inv = {}
	local m = MutantConfig.ByBiome[1][1]
	for i = 1, EconomyConfig.PlotCapacity + 5 do
		inv[i] = { Uid = i, MutantId = m.Id, Size = "Normal", Mutation = "Normal" }
	end
	inv[1].Mutation = "Golden"
	near(Roll.incomePerSecond(inv), m.BaseIncome * (EconomyConfig.PlotCapacity + 1), 1e-6, "capacity")
	assert(Roll.income("NoSuchMutant", "Normal", "Normal") == 0, "unknown id earns 0")
end)

test("number abbreviation", function()
	assert(Format.abbreviate(999) == "999", Format.abbreviate(999))
	assert(Format.abbreviate(1234) == "1.23K", Format.abbreviate(1234))
	assert(Format.abbreviate(5e6) == "5.00M", Format.abbreviate(5e6))
	assert(Format.abbreviate(123456789) == "123M", Format.abbreviate(123456789))
end)

test("src uses only Roblox instance requires (no require-by-string)", function()
	local function scan(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				scan(path)
			elseif string.find(fs.readFile(path), 'require%(%s*"') then
				error(path .. " uses a string require")
			end
		end
	end
	scan("src")
end)

test("throw zone membership", function()
	local z = WorldConfig.ThrowZone
	local midZ = (z.ZMin + z.ZMax) / 2
	assert(Formulas.inThrowZone(0, midZ), "centre is inside")
	assert(Formulas.inThrowZone(z.Width / 2, z.ZMin), "edge is inside")
	assert(not Formulas.inThrowZone(z.Width / 2 + 1, midZ), "past the side is outside")
	assert(not Formulas.inThrowZone(0, z.ZMin - 1), "in front is outside")
	assert(not Formulas.inThrowZone(0, WorldConfig.SpawnZ), "spawn area is outside")
	assert(Formulas.inThrowZone(z.Width / 2 + 1, midZ, z.ServerPadding), "padding widens the server check")
end)

test("world layout fits together", function()
	local hub, plot, corridor, zone, walls = WorldConfig.Hub, WorldConfig.Plot, WorldConfig.Corridor, WorldConfig.ThrowZone, WorldConfig.Walls
	local row = plot.Count * plot.Width + (plot.Count - 1) * plot.Gap
	assert(plot.Count == 6, "six labs")
	-- Labs sit in the middle: free space beside and behind the row.
	assert((hub.Width - row) / 2 - walls.LedgeWidth >= 15, "free space beside the lab row")
	assert(plot.BackZ - walls.LedgeWidth >= 10, "free space behind the labs")
	local front = plot.BackZ + plot.Depth
	local stand = front + math.max(plot.Bar.OffsetZ, plot.Shop.OffsetZ) + 3
	assert(stand < WorldConfig.SpawnZ and WorldConfig.SpawnZ < zone.ZMin, "labs, bar/shop, common area, then throw strip")
	-- Outside the pen: bar right of the entrance, shop left, plates on the fence in between.
	assert(plot.Bar.OffsetZ > 0 and plot.Shop.OffsetZ > 0, "bar and shop stand outside the pen")
	assert(math.abs(plot.Sign.OffsetX) - plot.Sign.Width / 2 > plot.EntranceWidth / 2, "owner plate clears the entrance")
	assert(math.abs(plot.Sign.OffsetX) + plot.Sign.Width / 2 <= math.abs(plot.Shop.OffsetX) - plot.Shop.Width / 2, "shop does not hide the owner plate")
	assert(plot.Capacity.OffsetX + plot.Capacity.Width / 2 <= plot.Bar.OffsetX - plot.Bar.Width / 2, "bar posts do not hide the capacity plate")
	assert(plot.Bar.OffsetX + plot.Bar.Width / 2 + 0.75 < plot.Width + plot.Gap + plot.Shop.OffsetX - plot.Shop.Width / 2, "bar and the next lab's shop do not overlap")
	assert(plot.Bar.Height >= 7 and plot.Bar.Height <= 9, "pull-up bar is jump-reachable for R15")
	assert(plot.FenceHeight >= 3.2 and plot.FenceHeight <= 4.5, "fence about chest high")
	assert(plot.Sign.Height <= 3 and plot.Sign.Width <= 6, "owner plate is small")
	-- Valley and throw strip.
	local outer = corridor.Width / 2 + corridor.LedgeWidth + corridor.WallThickness
	assert(outer < hub.Width / 2, "valley walls fit inside the plateau front")
	assert(zone.Width == corridor.Width + 2 * corridor.LedgeWidth, "strip spans the valley edge to edge")
	assert(zone.ZMax - zone.ZMin <= 8, "strip is narrow")
	assert(zone.ZMax == WorldConfig.ThrowOriginZ and zone.ZMax == hub.Depth, "strip ends at the cliff edge")
	assert(zone.EdgeBarrier > 7.5, "cliff barrier is higher than a jump")
	assert(corridor.FloorY < 0, "valley lies below the plateau")
	assert(zone.LandingSpreadX < corridor.Width / 2, "capsules land on the valley floor")
	-- Side objects stay clear of the strip.
	local lb = WorldConfig.Leaderboards
	assert(lb.Z - 1.5 * lb.Width - lb.Gap >= walls.LedgeWidth and lb.Z + 1.5 * lb.Width + lb.Gap <= hub.Depth, "leaderboards fit on the left wall")
	assert(lb.Bottom > walls.LedgeHeight + walls.CapHeight, "leaderboards hang above the side ledge")
	assert(WorldConfig.Seller.Z + 6 < zone.ZMin, "buyer stall stays behind the strip")
	assert(#WorldConfig.PlotColors >= plot.Count, "a colour per lab")
	for _, biome in BiomeConfig.List do
		assert(#WorldConfig.BiomeProps[biome.Index] > 0, "props for " .. biome.Id)
		assert(type(biome.WallColor) == "string", "wall colour for " .. biome.Id)
	end
end)

test("throw can start anywhere along the strip", function()
	local zone = WorldConfig.ThrowZone
	local midZ = (zone.ZMin + zone.ZMax) / 2
	for x = -zone.Width / 2, zone.Width / 2, 4 do
		assert(Formulas.inThrowZone(x, midZ), "inside at x = " .. x)
	end
	assert(not Formulas.inThrowZone(zone.Width / 2 + 1, midZ), "past the valley edge is outside")
end)

test("every zone lands beyond the cliff, in order", function()
	local last = WorldConfig.ThrowZone.ZMax
	for _, zone in ZoneConfig.List do
		local z0 = WorldConfig.ThrowOriginZ + zone.StartDistance
		assert(z0 >= last, "zone " .. zone.Index .. " starts after the previous one")
		last = WorldConfig.ThrowOriginZ + zone.EndDistance
	end
	assert(#ZoneConfig.List == 66, "66 zones")
end)

test("sunny lighting with shadows, studless grass, pebbles fit the walls", function()
	local project = require("@lune/serde").decode("json", fs.readFile("default.project.json"))
	local light = project.tree.Lighting
	assert(light, "Lighting is set in the project")
	local p = light["$properties"]
	-- Technology is mapped by Unified Lighting: Future = LightingStyle Realistic + Prioritize quality.
	assert(p.GlobalShadows == true and p.Technology == "Future", "shadows on")
	assert(p.ShadowSoftness > 0 and p.ShadowSoftness < 0.6, "soft but visible shadows")
	assert(p.ClockTime >= 10 and p.ClockTime <= 16, "daytime sun")
	assert(p.EnvironmentDiffuseScale >= 0.8, "sky light gives models volume")
	assert(light.ColorCorrection["$properties"].Saturation <= 0.1, "saturated, not acid")
	assert(light.Atmosphere["$properties"].Haze <= 0.4, "no heavy haze")
	assert(light.Bloom["$properties"].Threshold >= 1.5, "bloom only on neon")
	assert(light.ColorCorrection["$properties"].Contrast <= 0.02, "soft contrast")
	assert(p.EnvironmentSpecularScale <= 0.15, "no glossy plastic")
	assert(light.Bloom["$properties"].Intensity <= 0.2, "no overexposed bloom")
	assert(WorldConfig.UseStuds == false, "no round studs on grass")
	assert(WorldConfig.Hub.PixelTile <= 4, "small grass pixels")
	local pb = WorldConfig.Walls.Pebbles
	assert(pb.Diameter[2] + 0.2 < WorldConfig.Walls.LedgeHeight, "pebbles fit the ledge face")
	assert(pb.Proud > 0.05, "pebbles stand clear of the wall face")
end)

local R15_HEIGHT = 5.5
local Slime = CreatureConfig.Models.BabySlime

test("Baby Slime is the first biome's Common mutant, id unchanged", function()
	local def = MutantConfig.ById.SproutValley_Blob
	assert(def and def.Name == "Baby Slime", "name")
	assert(def.BiomeIndex == 1 and def.RarityIndex == 1, "biome 1, Common")
	assert(CreatureConfig.ByMutantId.SproutValley_Blob == "BabySlime", "mapped to its model")
	for id, key in CreatureConfig.ByMutantId do
		assert(MutantConfig.ById[id], "mapped id exists: " .. id)
		assert(CreatureConfig.Models[key], "model exists: " .. key)
	end
	assert(MutantConfig.ById.SproutValley_Crawler.Name == "Sprout Crawler", "other names untouched")
end)

test("Baby Slime is 35-45% of an R15 character, top above the knees", function()
	local h = CreatureAnim.height(Slime, 1)
	assert(h >= 0.35 * R15_HEIGHT and h <= 0.45 * R15_HEIGHT, "height " .. h)
	assert(Slime.Body.Top > 1.5, "body top above the knees")
	-- size tiers scale everything evenly
	near(CreatureAnim.height(Slime, 2), 2 * h, 1e-6, "scales linearly")
end)

test("size tiers grow clearly; Titanic Baby Slime fills most of a pen; glow capped", function()
	local list = SizeConfig.List
	assert(list[1].Scale == 1, "Normal keeps the approved size")
	for i = 2, #list do
		assert(list[i].Scale >= list[i - 1].Scale * 1.3, "clear step to " .. list[i].Id)
	end
	local mesh = CreatureMesh.build(Slime.Body, 1)
	local k = SizeConfig.ById.Titanic.Scale
	local plot = WorldConfig.Plot
	local width, depth = (mesh.Max[1] - mesh.Min[1]) * k, (mesh.Max[3] - mesh.Min[3]) * k
	assert(width >= 0.75 * plot.Width and width <= plot.Width - 2, "Titanic width " .. width)
	assert(depth <= plot.Depth - 2, "Titanic depth " .. depth)
	local L = Slime.Light
	assert(math.min(L.Range * k, L.MaxRange) <= 10 and L.Brightness <= 0.5, "light never floods the floor")
	assert(Slime.CoreGlow.Transparency >= 0.8, "soft inner glow")
	local P = CreatureConfig.Preview.Position
	local inPen = false
	for i = 1, plot.Count do
		local cx = -(plot.Count * plot.Width + (plot.Count - 1) * plot.Gap) / 2 + plot.Width / 2 + (i - 1) * (plot.Width + plot.Gap)
		inPen = inPen or (math.abs(P[1] - cx) < 0.01 and P[3] > plot.BackZ and P[3] < plot.BackZ + plot.Depth)
	end
	assert(inPen, "preview stand in the middle of a pen (Titanic vs plot)")
end)

test("Baby Slime body mesh: closed, outward, light, drop-shaped with grown-in horns", function()
	local B = Slime.Body
	local mesh = CreatureMesh.build(B, 1)
	local V, T = mesh.Vertices, mesh.Triangles
	assert(#T <= 3000, "triangle budget " .. #T)
	local function v(i: number): (number, number, number)
		return V[i][1], V[i][2], V[i][3]
	end
	local edges: { [string]: number } = {}
	local volume = 0
	for _, tri in T do
		local a, b, c = tri[1], tri[2], tri[3]
		for _, e in { { a, b }, { b, c }, { c, a } } do
			local key = math.min(e[1], e[2]) .. ":" .. math.max(e[1], e[2])
			edges[key] = (edges[key] or 0) + 1
		end
		local ax, ay, az = v(a)
		local bx, by, bz = v(b)
		local cx, cy, cz = v(c)
		volume += (ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx)) / 6
	end
	for key, n in edges do
		assert(n == 2, "closed surface, edge " .. key)
	end
	assert(volume > 0, "triangles wind outward")
	-- drop: wide base, narrow crown; horns rise above the round top as part of the same surface
	assert(mesh.Max[2] > B.Top + 0.1, "horns grow out of the crown")
	assert(-CreatureMesh.frontZ(B, 1, 0, 0.3) > -CreatureMesh.frontZ(B, 1, 0, B.Top * 0.85) + 0.3, "wide base, tapered top")
	assert(math.abs(mesh.Max[1] + mesh.Min[1]) > 0.005, "slight natural asymmetry")
	assert(mesh.Min[2] < 0 and mesh.Min[2] > -0.2, "sits on the ground, a little sunk")
end)

test("assets/BabySlime.obj matches the generator (for Studio import)", function()
	local obj = require("./slime_obj")
	assert(fs.readFile(obj.path) == obj.text(), "stale obj: run lune run tests/slime_obj.luau write")
end)

test("DNA core and bubbles stay inside the jelly; face sits flush on the front", function()
	local B = Slime.Body
	local D = Slime.Dna
	local r = D.Radius + D.Ball / 2
	for _, y in { -D.Height / 2 - D.Ball / 2, D.Height / 2 + D.Ball / 2 } do
		for _, c in { { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
			assert(CreatureMesh.inside(B, 1, D.Center[1] + c[1], D.Center[2] + y, D.Center[3] + c[2], 0.03), "DNA inside")
		end
	end
	local h = B.Top
	assert(D.Center[2] > 0.35 * h and D.Center[2] < 0.55 * h, "DNA in the middle of the body")
	for i, b in Slime.Bubbles do
		assert(CreatureMesh.inside(B, 1, b[1], b[2], b[3], b[4] / 2 + 0.02), "bubble " .. i .. " inside")
	end
	local E = Slime.Eye
	assert(CreatureMesh.frontZ(B, 1, E.X, E.Y) < -0.5, "eyes on the face")
	assert(E.X > E.Size[1] / 2, "eyes do not overlap each other")
	assert(E.Size[3] / 2 - E.Embed <= 0.1, "eyes barely stand out of the body")
	assert(Slime.Shine.Depth <= 0.03, "reflections are flat")
	assert(CreatureMesh.frontZ(B, 1, Slime.Brow.X, E.Y + E.Size[2] / 2 + Slime.Brow.Gap) < 0, "brows on the body")
	for _, forbidden in { "Mouth", "Nose", "Arm", "Leg", "Paw", "Limb" } do
		assert(Slime[forbidden] == nil, "no " .. forbidden)
	end
end)

test("six emotions, neutral is the rest face, blending is smooth", function()
	assert(#CreatureConfig.EmotionOrder == 6, "six")
	for _, name in CreatureConfig.EmotionOrder do
		local e = CreatureConfig.Emotions[name]
		assert(e, "emotion " .. name)
		for _, f in { "EyeOpen", "Pupil", "LookY", "BrowY", "BrowAngle", "Closed" } do
			assert(type(e[f]) == "number", name .. "." .. f)
		end
	end
	local n, a = CreatureConfig.Emotions.Neutral, CreatureConfig.Emotions.Angry
	assert(n.EyeOpen == 1 and n.Closed == 0 and n.BrowAngle == 0, "neutral rest")
	assert(a.BrowAngle < 0 and CreatureConfig.Emotions.Sad.BrowAngle > 0, "angry inner brows down, sad up")
	assert(CreatureConfig.Emotions.Happy.Closed > 0.5 and CreatureConfig.Emotions.Confident.EyeOpen < 0.8, "happy closed, confident squints")
	local half = CreatureAnim.blend(n, a, 0.5)
	near(half.BrowAngle, a.BrowAngle / 2, 1e-9, "blend midway")
	near(CreatureAnim.blend(n, a, 2).BrowAngle, a.BrowAngle, 1e-9, "blend clamps")
end)

test("jump: squash, stretch, springy landing, continuous, ends at rest", function()
	local J = Slime.Anim.Jump
	local total = CreatureAnim.jumpDuration(J)
	local s0, h0 = CreatureAnim.jump(0, J)
	assert(s0 == 1 and h0 == 0, "starts at rest")
	local minS, maxS, maxH = 1, 1, 0
	local prevS, prevH = s0, h0
	local dt = 1 / 480
	for i = 1, math.ceil(total / dt) + 10 do
		local s, h = CreatureAnim.jump(i * dt, J)
		assert(math.abs(s - prevS) < 0.05 and math.abs(h - prevH) < 0.05, "continuous at t=" .. i * dt)
		assert(h >= 0, "never below ground")
		minS, maxS, maxH = math.min(minS, s), math.max(maxS, s), math.max(maxH, h)
		prevS, prevH = s, h
	end
	local s1, h1, done = CreatureAnim.jump(total + 0.01, J)
	assert(done and s1 == 1 and h1 == 0, "ends at rest")
	assert(minS <= 1 - J.Squash + 0.01, "squashes")
	assert(maxS >= 1 + J.Stretch - 0.01, "stretches")
	near(maxH, J.Height, 0.01, "hop height")
	-- volume kept: width * width * height = 1
	local x, y, z = CreatureAnim.squashPoint(1, 0, 1, 0.8, 0.1)
	near(x * z * 0.8, 1, 1e-9, "volume")
	near(y, (0 + 0.1) * 0.8 - 0.1, 1e-9, "bottom stays on the ground")
end)

test("idle: blink and pulse stay in range", function()
	local A = Slime.Anim
	assert(CreatureAnim.blink(A.BlinkTime * 2, A.BlinkEvery, A.BlinkTime) == 1, "open between blinks")
	near(CreatureAnim.blink(A.BlinkTime / 2, A.BlinkEvery, A.BlinkTime), 0, 1e-9, "closed mid-blink")
	for t = 0, 5, 0.05 do
		local p = CreatureAnim.pulse(t, A.PulsePeriod, A.PulseAmount)
		assert(p >= 1 - A.PulseAmount - 1e-9 and p <= 1 + A.PulseAmount + 1e-9, "pulse")
	end
end)

test("generated body mesh is centred on its bounds (no floating body)", function()
	-- A MeshPart draws its mesh around its origin; ground-based vertices made the body float in 1.3.2 #1.
	local src = fs.readFile("src/shared/MutantVisuals.luau")
	assert(string.find(src, "em:AddVertex(Vector3.new(v[1], v[2], v[3]) - c)", 1, true), "vertices centred")
	local obj = fs.readFile("assets/BabySlime.obj")
	local lo, hi = math.huge, -math.huge
	for y in string.gmatch(obj, "\nv %S+ (%S+) %S+") do
		local n = tonumber(y) :: number
		lo, hi = math.min(lo, n), math.max(hi, n)
	end
	assert(math.abs(lo + hi) < 0.01, "obj centred on its bounds")
end)

test("creature models pivot on the ground (no PrimaryPart)", function()
	-- With a PrimaryPart, GetPivot/PivotTo use the body centre and the rig puts the face too low.
	assert(not string.find(fs.readFile("src/shared/MutantVisuals.luau"), "PrimaryPart =", 1, true), "no PrimaryPart")
end)

-- Sproutling (Phase 1.3.3)
local Sprout = CreatureConfig.Models.Sproutling

test("Sproutling is the first biome's Uncommon mutant, id unchanged", function()
	local def = MutantConfig.ById.SproutValley_Hopper
	assert(def and def.Name == "Sproutling", "name")
	assert(def.BiomeIndex == 1 and RarityConfig.List[def.RarityIndex].Id == "Uncommon", "biome 1, Uncommon")
	assert(CreatureConfig.ByMutantId.SproutValley_Hopper == "Sproutling" and Sprout.Rig == "Sprout", "mapped to its rig")
	assert(table.find(CreatureConfig.Preview.Models, "Sproutling") and table.find(CreatureConfig.Preview.Models, "BabySlime"), "both in the preview")
end)

test("Sproutling: about Baby Slime's size, scales linearly, light mesh", function()
	local h, hs = SproutShape.height(Sprout, 1), CreatureAnim.height(Slime, 1)
	assert(h >= 0.9 * hs and h <= 1.35 * hs, "height " .. h .. " vs slime " .. hs)
	near(SproutShape.height(Sprout, 3), 3 * h, 1e-6, "height scales")
	local g1, g2 = SproutShape.meshes(Sprout, 1), SproutShape.meshes(Sprout, 2)
	local tris = 0
	for i, g in g1 do
		tris += #g.Mesh.Triangles
		near(g2[i].Mesh.Vertices[1][2], 2 * g.Mesh.Vertices[1][2], 1e-6, "mesh scales: " .. g.Name)
		local wrong = 0
		for _, t in g.Mesh.Triangles do
			local a, b, c = g.Mesh.Vertices[t[1]], g.Mesh.Vertices[t[2]], g.Mesh.Vertices[t[3]]
			local n = LeafMesh.cross(LeafMesh.sub(b, a), LeafMesh.sub(c, a))
			local vn = LeafMesh.add(LeafMesh.add(g.Mesh.Normals[t[1]], g.Mesh.Normals[t[2]]), g.Mesh.Normals[t[3]])
			if LeafMesh.dot(n, n) > 1e-12 and LeafMesh.dot(n, vn) <= 0 then
				wrong += 1
			end
		end
		assert(wrong == 0, "winding matches normals: " .. g.Name)
	end
	assert(tris <= 9000, "triangle budget " .. tris)
	assert(#g1 <= 20, "few mesh parts " .. #g1)
end)

test("Sproutling: leaves and paws grow out of the body, face stays clear", function()
	local plan = SproutShape.plan(Sprout, 1, true)
	for _, l in plan.Leaves do
		for j = 0, 6 do
			local p = LeafMesh.point(l.Spec, l.Frame, 0, -1 + j / 3, 1)
			assert(CreatureMesh.inside(Sprout.Body, 1, p[1], p[2], p[3], 0), "leaf base inside the body")
		end
	end
	local paws = 0
	for _, part in plan.Parts do
		local o = part.Frame.O
		if part.Role == "Paw" then
			paws += 1
			assert(CreatureMesh.inside(Sprout.Body, 1, o[1], o[2] + part.Size[2] / 2 - 0.03, o[3], 0), "paw top inside")
			assert(o[2] - part.Size[2] / 2 <= 0.01, "paw reaches the ground")
		elseif part.Role == "Eye" or part.Role == "Brow" or part.Role == "Mouth" then
			-- features sit on the face (outward is -Z there, frame -Z is the outward normal)
			local tip = LeafMesh.sub(o, LeafMesh.mul(part.Frame.Z, part.Size[3] / 2))
			local proud = plan.Surface.frontZ(tip[1], tip[2]) - tip[3]
			assert(proud > 0 and proud <= 0.08, part.Role .. " shows but barely protrudes: " .. proud)
		end
	end
	assert(paws == 4, "four paws")
	-- no side or upper leaf tip hangs in front of the face
	for _, l in plan.Leaves do
		if l.Group == "Lower" or l.Group == "Upper" then
			local tip = LeafMesh.point(l.Spec, l.Frame, 1, 0, 1)
			local P = plan.Surface.patch
			local overFace = math.abs(tip[1]) < P.Size[1] / 2 and math.abs(tip[2] - P.Centre[2]) < P.Size[2] / 2 and tip[3] < 0
			assert(not overFace, "leaf over the face")
		end
	end
end)

test("Sproutling palette: orange body, golden tips, copper lower leaves, not green", function()
	local function rgb(hex: string): (number, number, number)
		return tonumber(hex:sub(2, 3), 16) :: number, tonumber(hex:sub(4, 5), 16) :: number, tonumber(hex:sub(6, 7), 16) :: number
	end
	for _, key in { "Body", "Leaf", "LeafMid", "LeafTip", "Copper", "CopperTip" } do
		local r, g, b = rgb(Sprout.Colors[key])
		assert(r > g and g >= b, key .. " is warm, not green")
	end
	local r, g = rgb(Sprout.Colors.Body)
	assert(g / r > 0.4 and g / r < 0.65, "body is orange")
end)

test("Sproutling: seven complete emotions, smooth blending", function()
	assert(#CreatureConfig.SproutEmotionOrder == 7, "seven")
	local N = CreatureConfig.SproutEmotions.Neutral
	for _, name in CreatureConfig.SproutEmotionOrder do
		local e = CreatureConfig.SproutEmotions[name]
		assert(e, name)
		for key, v in N :: any do
			assert(type((e :: any)[key]) == "number", name .. "." .. key)
		end
		local half = SproutAnim.mix(N, e, 0.5) :: any
		for key, v in N :: any do
			near(half[key], (v + (e :: any)[key]) / 2, 1e-9, "midway " .. name .. "." .. key)
		end
	end
	assert(CreatureConfig.SproutEmotions.Sleepy.EyeOpen < 0.5 and CreatureConfig.SproutEmotions.Sad.LeafLift < 0, "sleepy eyes, sad leaves droop")
end)

test("Sproutling walk: planted paws do not slide, diagonal pairs, look and lids are continuous", function()
	local W = Sprout.Anim.Walk
	local v = SproutAnim.walkSpeed(W.Stride, W.Period)
	for i = 0, 40 do
		local p = i / 100 -- stance half
		local x1 = SproutAnim.paw(p, W.Stride, W.Lift)
		local x2, y2 = SproutAnim.paw(p + 0.001, W.Stride, W.Lift)
		assert(y2 == 0, "planted")
		near((x1 - x2) / (0.001 * W.Period), v, 1e-6, "paw moves back at body speed")
	end
	for p = 0, 1, 0.01 do
		local xa, ya = SproutAnim.paw(p, W.Stride, W.Lift)
		local xb, yb = SproutAnim.paw(p + 1e-4, W.Stride, W.Lift)
		assert(math.abs(xa - xb) < 0.01 and math.abs(ya - yb) < 0.01 and ya >= 0, "continuous, above the ground")
	end
	assert(SproutAnim.pawPhase(1, 1) == SproutAnim.pawPhase(-1, -1) and SproutAnim.pawPhase(1, 1) ~= SproutAnim.pawPhase(1, -1), "trot")
	local A = Sprout.Anim
	for t = 0, 30, 0.01 do
		assert(math.abs(SproutAnim.look(t, A.LookEvery, A.LookTime) - SproutAnim.look(t + 0.01, A.LookEvery, A.LookTime)) < 0.05, "look is smooth")
	end
	local s0 = SproutAnim.lid(1, 0.1)
	local s1 = SproutAnim.lid(0, 0.1)
	assert(s0 == 1 and s1 > 0 and s1 < 0.1, "lid open and closed")
end)

test("creature preview is Studio-only and client-only", function()
	local src = fs.readFile("src/client/Controllers/CreaturePreviewController.luau")
	assert(string.find(src, "RunService:IsStudio()", 1, true), "guarded by IsStudio")
	assert(string.find(fs.readFile("src/client/Main.client.luau"), '"CreaturePreviewController"', 1, true), "registered")
	assert(string.find(fs.readFile("TASKS.md"), "Phase " .. Shim.require(Shared.Config.BuildInfo).Phase, 1, true), "BuildInfo phase is in TASKS.md")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
