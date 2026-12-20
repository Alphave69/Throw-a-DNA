--!strict
-- Throw valley below the plateau cliff: 22 biomes x 3 zones along +Z. Each zone: checker
-- floor at Corridor.FloorY and biome decorations. Each biome: a grass ledge and a dirt wall
-- on both sides (one piece per biome, in the biome's wall colour) with rounded grass lips.
-- No signs: zone/biome info will live on transparent info walls later (not built yet).
-- The first Corridor.DetailedBiomes biomes get denser decoration.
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

local function colorsFor(biome: any): { Main: Color3, Accent: Color3, Dark: Color3 }
	return {
		Main = hex(biome.GroundColor):Lerp(Color3.new(0, 0, 0), 0.15),
		Accent = hex(biome.AccentColor),
		Dark = lighten(hex(biome.WallColor), 0.25),
	}
end

local function buildZone(parent: Instance, zone: any, biome: any, rng: Random)
	local c = WorldConfig.Corridor
	local cap = WorldConfig.Walls.CapHeight
	local half = c.Width / 2
	local floorY = c.FloorY
	local z0 = WorldConfig.ThrowOriginZ + zone.StartDistance
	local z1 = WorldConfig.ThrowOriginZ + zone.EndDistance
	local ground = lighten(hex(biome.GroundColor), (zone.ZoneInBiome - 1) * 0.08)
	local detailed = biome.Index <= c.DetailedBiomes
	local colors = colorsFor(biome)
	local kinds = WorldConfig.BiomeProps[biome.Index]
	local ps = c.PropScale

	local folder = Parts.folder(parent, "Zone" .. zone.Index)
	folder:SetAttribute("ZoneIndex", zone.Index)
	Parts.checker(folder, -half, z0, half, z1, floorY, c.CheckerTileX, c.CheckerTileZ, ground, ground:Lerp(Color3.new(0, 0, 0), c.CheckerShade))

	-- Decorations: wall top, ledge, floor edge (sized against a 5.5-stud character).
	local ledgeTop = floorY + c.LedgeHeight + cap
	local wallTop = WorldConfig.Walls.Height + cap
	for _, side in { -1, 1 } do
		local inner, mid, outer = side * half, side * (half + c.LedgeWidth), side * (half + c.LedgeWidth + c.WallThickness)
		for _ = 1, if detailed then 3 else 2 do
			local kind = kinds[rng:NextInteger(1, #kinds)]
			Props.place(kind, folder, CFrame.new((mid + outer) / 2, wallTop, rng:NextNumber(z0 + 10, z1 - 10)), rng:NextNumber(ps.Wall[1], ps.Wall[2]), colors)
		end
		Props.place(kinds[#kinds], folder, CFrame.new((inner + mid) / 2, ledgeTop, rng:NextNumber(z0 + 10, z1 - 10)), ps.Ledge, colors)
		if detailed then
			Props.place(kinds[1], folder, CFrame.new(side * (half - 6), floorY, rng:NextNumber(z0 + 15, z1 - 15)), rng:NextNumber(ps.Floor[1], ps.Floor[2]), colors)
		end
	end
end

-- Ledge + wall on both sides over the whole biome (z0..z1). Lips stop 0.05 short of each
-- end, so two biomes' lips never overlap end to end.
local function buildWalls(parent: Instance, biome: any, z0: number, z1: number)
	local c = WorldConfig.Corridor
	local capMid = WorldConfig.Walls.CapHeight / 2
	local half = c.Width / 2
	local floorY = c.FloorY
	local dirt, grass = hex(biome.WallColor), hex(biome.GroundColor)
	local ledgeTop = floorY + c.LedgeHeight
	local wallTop = WorldConfig.Walls.Height
	for _, side in { -1, 1 } do
		local inner, mid, outer = side * half, side * (half + c.LedgeWidth), side * (half + c.LedgeWidth + c.WallThickness)
		Parts.wall(parent, math.min(inner, mid), z0, math.max(inner, mid), z1, floorY - 4, ledgeTop, dirt, grass)
		Parts.wall(parent, math.min(mid, outer), z0, math.max(mid, outer), z1, floorY - 4, wallTop, dirt, grass)
		Parts.lip(parent, Vector3.new(inner, ledgeTop + capMid, z0 + 0.05), Vector3.new(inner, ledgeTop + capMid, z1 - 0.05), grass)
		Parts.lip(parent, Vector3.new(mid, wallTop + capMid, z0 + 0.05), Vector3.new(mid, wallTop + capMid, z1 - 0.05), grass)
	end
end

function BiomeBuilder.build(world: Instance)
	local root = Parts.folder(world, "Biomes")
	local per = ZoneConfig.ZonesPerBiome
	for _, biome in BiomeConfig.List do
		local folder = Parts.folder(root, string.format("%02d_%s", biome.Index, biome.Id))
		local rng = Random.new(biome.Index * 1000)
		local first = (biome.Index - 1) * per + 1
		for zi = first, first + per - 1 do
			buildZone(folder, ZoneConfig.List[zi], biome, rng)
		end
		local origin = WorldConfig.ThrowOriginZ
		buildWalls(folder, biome, origin + ZoneConfig.List[first].StartDistance, origin + ZoneConfig.List[first + per - 1].EndDistance)
	end
end

return BiomeBuilder
