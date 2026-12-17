--!strict
-- Throw valley below the plateau cliff: 22 biomes x 3 zones along +Z. Each zone: checker
-- floor at Corridor.FloorY, a grass ledge and a dirt wall on both sides, a zone sign and biome decorations on the wall tops,
-- ledges and floor edges. Each biome starts with a big arch. The first
-- Corridor.DetailedBiomes biomes get denser decoration and hanging grass.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local WorldConfig = require(Config.WorldConfig)
local BiomeConfig = require(Config.BiomeConfig)
local ZoneConfig = require(Config.ZoneConfig)
local Parts = require(script.Parent.Parts)
local Props = require(script.Parent.Props)

local hex = Parts.hex

local BiomeBuilder = {}

local function lighten(c: Color3, t: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), t)
end

local function buildZone(parent: Instance, zone: any, biome: any, rng: Random)
	local c = WorldConfig.Corridor
	local cap = WorldConfig.Walls.CapHeight
	local half = c.Width / 2
	local floorY = c.FloorY
	local z0 = WorldConfig.ThrowOriginZ + zone.StartDistance
	local z1 = WorldConfig.ThrowOriginZ + zone.EndDistance
	local ground = lighten(hex(biome.GroundColor), (zone.ZoneInBiome - 1) * 0.08)
	local accent, dirt = hex(biome.AccentColor), hex(biome.WallColor)
	local detailed = biome.Index <= c.DetailedBiomes
	local colors = { Main = hex(biome.GroundColor):Lerp(Color3.new(0, 0, 0), 0.15), Accent = accent, Dark = lighten(dirt, 0.25) }
	local kinds = WorldConfig.BiomeProps[biome.Index]
	local ps = c.PropScale

	local folder = Parts.folder(parent, "Zone" .. zone.Index)
	Parts.checker(folder, -half, z0, half, z1, floorY, c.CheckerTileX, c.CheckerTileZ, ground, ground:Lerp(Color3.new(0, 0, 0), 0.1))
	folder:SetAttribute("ZoneIndex", zone.Index)

	-- Valley walls: a grass ledge, then a dirt wall whose top is level with the plateau walls.
	local ledgeTop = floorY + c.LedgeHeight
	local wallTop = WorldConfig.Walls.Height
	for _, side in { -1, 1 } do
		local inner, mid, outer = side * half, side * (half + c.LedgeWidth), side * (half + c.LedgeWidth + c.WallThickness)
		Parts.wall(folder, math.min(inner, mid), z0, math.max(inner, mid), z1, floorY - 4, ledgeTop, dirt, ground)
		Parts.wall(folder, math.min(mid, outer), z0, math.max(mid, outer), z1, floorY - 4, wallTop, dirt, ground)
		if detailed then
			Parts.drips(folder, Vector3.new(mid, wallTop + cap, z0), Vector3.new(mid, wallTop + cap, z1), Vector3.new(-side, 0, 0), ground, rng, c.DripScale)
		end

		-- Decorations: wall top, ledge, floor edge (sized against a 5.5-stud character).
		local count = if detailed then 3 else 2
		for _ = 1, count do
			local kind = kinds[rng:NextInteger(1, #kinds)]
			Props.place(kind, folder, CFrame.new((mid + outer) / 2, wallTop + cap, rng:NextNumber(z0 + 10, z1 - 10)), rng:NextNumber(ps.Wall[1], ps.Wall[2]), colors)
		end
		Props.place(kinds[#kinds], folder, CFrame.new((inner + mid) / 2, ledgeTop + cap, rng:NextNumber(z0 + 10, z1 - 10)), ps.Ledge, colors)
		if detailed then
			Props.place(kinds[1], folder, CFrame.new(side * (half - 6), floorY, rng:NextNumber(z0 + 15, z1 - 15)), rng:NextNumber(ps.Floor[1], ps.Floor[2]), colors)
		end
	end

	-- Zone sign on the left ledge (+X), facing the player looking down the valley.
	Parts.sign(folder, "ZoneSign", Vector3.new(7, 3.5, 0.5), CFrame.new(half + c.LedgeWidth / 2, ledgeTop + cap + 3, z0 + 2), string.format("ZONE %d\nLvl %d+", zone.Index, zone.RequiredLevel), accent:Lerp(Color3.new(0, 0, 0), 0.3))
end

local function buildArch(parent: Instance, biome: any, startZ: number)
	local c = WorldConfig.Corridor
	local half = c.Width / 2
	local floorY = c.FloorY
	local top = floorY + c.ArchHeight
	local accent = hex(biome.AccentColor)
	local z = startZ + 20
	for _, side in { -1, 1 } do
		Parts.box(parent, "ArchPillar", Vector3.new(side * (half - 4), floorY, z - 1.5), Vector3.new(side * (half - 1), top, z + 1.5), accent)
	end
	Parts.box(parent, "ArchBeam", Vector3.new(-half, top, z - 2), Vector3.new(half, top + 2.5, z + 2), accent:Lerp(Color3.new(0, 0, 0), 0.25))
	if biome.Index <= c.DetailedBiomes then
		Parts.bigStuds(parent, -half, z - 2, half, z + 2, top + 2.5, accent)
	end
	Parts.sign(parent, "BiomeSign", Vector3.new(half, 6, 0.8), CFrame.new(0, top - 3.5, z - 2.5), string.format("%d. %s", biome.Index, string.upper(biome.Name)), accent:Lerp(Color3.new(0, 0, 0), 0.2))
end

function BiomeBuilder.build(world: Instance)
	local root = Parts.folder(world, "Biomes")
	for _, biome in BiomeConfig.List do
		local folder = Parts.folder(root, string.format("%02d_%s", biome.Index, biome.Id))
		local rng = Random.new(biome.Index * 1000)
		local first = (biome.Index - 1) * ZoneConfig.ZonesPerBiome + 1
		for zi = first, first + ZoneConfig.ZonesPerBiome - 1 do
			buildZone(folder, ZoneConfig.List[zi], biome, rng)
		end
		buildArch(folder, biome, WorldConfig.ThrowOriginZ + ZoneConfig.List[first].StartDistance)
	end
end

return BiomeBuilder
