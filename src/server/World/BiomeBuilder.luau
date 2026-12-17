--!strict
-- Throw corridor: 22 biomes x 3 zones along +Z. Each zone: checker floor, a grass ledge
-- and a tall dirt wall on both sides, a zone sign and biome decorations on the wall tops,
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
	local walls = WorldConfig.Walls
	local half = WorldConfig.Corridor.Width / 2
	local z0 = WorldConfig.ThrowOriginZ + zone.StartDistance
	local z1 = WorldConfig.ThrowOriginZ + zone.EndDistance
	local ground = lighten(hex(biome.GroundColor), (zone.ZoneInBiome - 1) * 0.08)
	local accent, dirt = hex(biome.AccentColor), hex(biome.WallColor)
	local detailed = biome.Index <= WorldConfig.Corridor.DetailedBiomes
	local colors = { Main = hex(biome.GroundColor):Lerp(Color3.new(0, 0, 0), 0.15), Accent = accent, Dark = lighten(dirt, 0.25) }
	local kinds = WorldConfig.BiomeProps[biome.Index]

	local folder = Parts.folder(parent, "Zone" .. zone.Index)
	local c = WorldConfig.Corridor
	Parts.checker(folder, -half, z0, half, z1, 0, c.CheckerTileX, c.CheckerTileZ, ground, ground:Lerp(Color3.new(0, 0, 0), 0.1))
	folder:SetAttribute("ZoneIndex", zone.Index)

	local ledgeTop = walls.LedgeHeight + walls.CapHeight
	local wallTop = walls.Height + walls.CapHeight
	for _, side in { -1, 1 } do
		local inner, mid, outer = side * half, side * (half + walls.LedgeWidth), side * (half + walls.LedgeWidth + walls.Thickness)
		Parts.wall(folder, math.min(inner, mid), z0, math.max(inner, mid), z1, walls.LedgeHeight, dirt, ground)
		Parts.wall(folder, math.min(mid, outer), z0, math.max(mid, outer), z1, walls.Height, dirt, ground)
		if detailed then
			Parts.drips(folder, Vector3.new(mid, wallTop, z0), Vector3.new(mid, wallTop, z1), Vector3.new(-side, 0, 0), ground, rng)
		end

		-- Decorations: wall top (big), ledge (small), floor edge (medium).
		local count = if detailed then 3 else 2
		for _ = 1, count do
			local kind = kinds[rng:NextInteger(1, #kinds)]
			Props.place(kind, folder, CFrame.new((mid + outer) / 2, wallTop, rng:NextNumber(z0 + 10, z1 - 10)), rng:NextNumber(1.2, 1.8), colors)
		end
		Props.place(kinds[#kinds], folder, CFrame.new((inner + mid) / 2, ledgeTop, rng:NextNumber(z0 + 10, z1 - 10)), 0.7, colors)
		if detailed then
			Props.place(kinds[1], folder, CFrame.new(side * (half - 14), 0, rng:NextNumber(z0 + 15, z1 - 15)), rng:NextNumber(0.9, 1.2), colors)
		end
	end

	-- Zone sign on the left ledge (+X), facing the player looking down the corridor.
	Parts.sign(folder, "ZoneSign", Vector3.new(14, 7, 1), CFrame.new(half + walls.LedgeWidth / 2, ledgeTop + 6, z0 + 3), string.format("ZONE %d\nLvl %d+", zone.Index, zone.RequiredLevel), accent:Lerp(Color3.new(0, 0, 0), 0.3))
end

local function buildArch(parent: Instance, biome: any, startZ: number)
	local half = WorldConfig.Corridor.Width / 2
	local accent = hex(biome.AccentColor)
	local z = startZ + 20
	for _, side in { -1, 1 } do
		Parts.box(parent, "ArchPillar", Vector3.new(side * (half - 12), 0, z - 5), Vector3.new(side * (half - 2), 62, z + 5), accent)
	end
	Parts.box(parent, "ArchBeam", Vector3.new(-half, 62, z - 6), Vector3.new(half, 68, z + 6), accent:Lerp(Color3.new(0, 0, 0), 0.25))
	Parts.sign(parent, "BiomeSign", Vector3.new(half * 2 - 40, 18, 2), CFrame.new(0, 52, z - 6.5), string.format("%d. %s", biome.Index, string.upper(biome.Name)), accent:Lerp(Color3.new(0, 0, 0), 0.2))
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
