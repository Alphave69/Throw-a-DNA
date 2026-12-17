--!strict
-- Starting plateau: pixel grass, dirt walls with grass caps and big studs, wall-top trees,
-- the orange throw zone on the cliff edge, a cliff down into the biome valley with stairs
-- back up, leaderboards (left) and the mutant buyer (right). All sizes from WorldConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Parts = require(script.Parent.Parts)
local Props = require(script.Parent.Props)

local hex = Parts.hex
local C = WorldConfig.Palette

local HubBuilder = {}

-- Outer x of the corridor walls: the plateau's front edge is a cliff inside this.
local function corridorOuter(): number
	local c = WorldConfig.Corridor
	return c.Width / 2 + c.LedgeWidth + c.WallThickness
end

-- True when (x, z) lies under a pen (its own floor covers it, so no grass pixels there).
local function underPen(x: number, z: number): boolean
	local p = WorldConfig.Plot
	if z < p.BackZ or z >= p.BackZ + p.Depth then
		return false
	end
	local total = p.Count * p.Width + (p.Count - 1) * p.Gap
	local rel = x + total / 2
	return rel >= 0 and rel < total and rel % (p.Width + p.Gap) < p.Width
end

local function terrain(hub: Instance, rng: Random)
	local W, D = WorldConfig.Hub.Width / 2, WorldConfig.Hub.Depth
	local wall = WorldConfig.Walls
	local T, H, LH, LW = wall.Thickness, wall.Height, wall.LedgeHeight, wall.LedgeWidth
	local outer = corridorOuter()
	local floorY = WorldConfig.Corridor.FloorY
	local dirt, grass, grassB, grassC = hex(C.Dirt), hex(C.GrassA), hex(C.GrassB), hex(C.GrassC)
	local top = H + wall.CapHeight

	-- Pixel grass in three greens; cells hidden under the pens are skipped.
	local tile = WorldConfig.Hub.PixelTile
	Parts.box(hub, "Floor", Vector3.new(-W, -4, 0), Vector3.new(W, 0, D), grass)
	for x = -W, W - 0.01, tile do
		for z = 0, D - 0.01, tile do
			if not underPen(x + tile / 2, z + tile / 2) and rng:NextNumber() < WorldConfig.Hub.PixelFill then
				local shade = if rng:NextNumber() < 0.5 then grassB else grassC
				Parts.box(hub, "Pixel", Vector3.new(x, 0, z), Vector3.new(math.min(x + tile, W), 0.15, math.min(z + tile, D)), shade).CanQuery = false
			end
		end
	end

	-- Cliff body under the front edge, down to the valley floor.
	Parts.box(hub, "Cliff", Vector3.new(-outer, floorY - 4, D - 8), Vector3.new(outer, -4, D), dirt)

	-- Outer walls: back, both sides, and the front on both sides of the valley.
	Parts.wall(hub, -W - T, -T, W + T, 0, -4, H, dirt, grass)
	Parts.wall(hub, W, 0, W + T, D, -4, H, dirt, grass)
	Parts.wall(hub, -W - T, 0, -W, D, -4, H, dirt, grass)
	Parts.wall(hub, outer, D, W + T, D + T, floorY - 4, H, dirt, grass)
	Parts.wall(hub, -W - T, D, -outer, D + T, floorY - 4, H, dirt, grass)

	-- Big toy studs on the wall caps.
	local studColor = hex(C.GrassB)
	Parts.bigStuds(hub, -W - T, -T, W + T, 0, top, studColor)
	Parts.bigStuds(hub, W, 0, W + T, D, top, studColor)
	Parts.bigStuds(hub, -W - T, 0, -W, D, top, studColor)
	Parts.bigStuds(hub, outer, D, W + T, D + T, top, studColor)
	Parts.bigStuds(hub, -W - T, D, -outer, D + T, top, studColor)

	-- Low grass ledges along the inside of the back and side walls.
	Parts.wall(hub, -W, 0, W, LW, -4, LH, dirt, grassB)
	Parts.wall(hub, W - LW, LW, W, D, -4, LH, dirt, grassB)
	Parts.wall(hub, -W, LW, -W + LW, D, -4, LH, dirt, grassB)

	-- Grass hanging over the walls' inner faces.
	local k = wall.DripScale
	Parts.drips(hub, Vector3.new(-W, top, 0), Vector3.new(W, top, 0), Vector3.new(0, 0, 1), grass, rng, k)
	Parts.drips(hub, Vector3.new(W, top, 0), Vector3.new(W, top, D), Vector3.new(-1, 0, 0), grass, rng, k)
	Parts.drips(hub, Vector3.new(-W, top, 0), Vector3.new(-W, top, D), Vector3.new(1, 0, 0), grass, rng, k)

	-- Trees on the wall tops, bushes on the side ledges.
	local colors = { Main = hex(C.Leaves), Accent = hex("#FF7AB8"), Dark = hex(C.Stone) }
	local lo, hi = wall.TreeScale[1], wall.TreeScale[2]
	local step = wall.TreeSpacing
	for x = -W + 8, W - 8, step do
		Props.Tree(hub, CFrame.new(x + rng:NextNumber(-4, 4), top, -T / 2), rng:NextNumber(lo, hi), colors)
	end
	for _, side in { -1, 1 } do
		for z = 14, D - 10, step do
			Props.Tree(hub, CFrame.new(side * (W + T / 2), top, z + rng:NextNumber(-4, 4)), rng:NextNumber(lo, hi), colors)
		end
		for x = outer + 10, W, step do
			Props.Tree(hub, CFrame.new(side * x, top, D + T / 2), rng:NextNumber(lo, hi), colors)
		end
		for z = 16, D - 10, 18 do
			Props.Bush(hub, CFrame.new(side * (W - LW / 2), LH + wall.CapHeight, z), 0.35, colors)
		end
	end
end

-- Blocky stone stairs (1-stud steps) from the valley floor back up to the plateau,
-- against the cliff face beside the throw zone.
local function stairs(hub: Instance)
	local c = WorldConfig.Corridor
	local s = c.Stairs
	local D = WorldConfig.Hub.Depth
	local x0 = WorldConfig.ThrowZone.Width / 2 + s.GapFromZone
	local area = Parts.folder(hub, "Stairs")
	local stones = { hex("#C9D3E0"), hex(C.Stone) }
	for i = 1, -c.FloorY - 1 do
		local a = s.Side * (x0 + (i - 1) * s.Run)
		local b = s.Side * (x0 + i * s.Run)
		Parts.box(area, "Step", Vector3.new(a, c.FloorY - 1, D), Vector3.new(b, -i, D + s.Width), stones[i % 2 + 1])
	end
end

local function throwZone(hub: Instance)
	local zone = WorldConfig.ThrowZone
	local x = zone.Width / 2
	local y = zone.RaiseY
	local area = Parts.folder(hub, "ThrowZone")
	-- Orange checker, one stud above the grass, right at the cliff edge.
	Parts.checker(area, -x, zone.ZMin, x, zone.ZMax, y, zone.CheckerTile, zone.CheckerTile, hex(C.OrangeA), hex(C.OrangeB))
	local glow = hex(C.OrangeGlow)
	for _, edge in {
		{ Vector3.new(-x - 0.6, 0, zone.ZMin - 0.6), Vector3.new(x + 0.6, y + 0.3, zone.ZMin) },
		{ Vector3.new(-x - 0.6, 0, zone.ZMin), Vector3.new(-x, y + 0.3, zone.ZMax) },
		{ Vector3.new(x, 0, zone.ZMin), Vector3.new(x + 0.6, y + 0.3, zone.ZMax) },
		{ Vector3.new(-x - 0.6, y - 0.6, zone.ZMax), Vector3.new(x + 0.6, y + 0.3, zone.ZMax + 0.6) },
	} do
		local strip = Parts.box(area, "GlowEdge", edge[1], edge[2], glow, Enum.Material.Neon)
		strip.CanCollide = false
	end

	local barrier = Parts.box(area, "EdgeBarrier", Vector3.new(-x - 0.6, y, zone.ZMax), Vector3.new(x + 0.6, y + zone.EdgeBarrier, zone.ZMax + 0.6), glow)
	barrier.Transparency = 1
	barrier.CanQuery = false

	-- THROW DNA arch at the back of the zone: players walk through it toward the cliff,
	-- so it never sits in the capsule's path.
	local z = zone.ZMin - 1
	local px = x + 2
	for _, side in { -1, 1 } do
		Parts.box(area, "ArchPillar", Vector3.new(side * px - 0.8, 0, z - 0.8), Vector3.new(side * px + 0.8, 11, z + 0.8), hex(C.OrangeA))
	end
	Parts.box(area, "ArchBeam", Vector3.new(-px - 1, 11, z - 1), Vector3.new(px + 1, 12.2, z + 1), hex(C.WoodDark))
	Parts.sign(area, "ThrowSign", Vector3.new(zone.Width - 6, 4.4, 0.6), CFrame.new(0, 14.6, z), "THROW DNA!", hex("#FF4F6D"))
end

local function leaderboards(hub: Instance)
	local lb = WorldConfig.Leaderboards
	local area = Parts.folder(hub, "Leaderboards")
	local titles = { { "Richest Players", "#2ECC71" }, { "Highest Level", "#3FA9FF" }, { "Rarest Mutants", "#B05CFF" } }
	local headerH = 2.2
	for i, t in titles do
		local x = lb.X + (i - 2) * (lb.Width + lb.Gap)
		local topY = lb.Bottom + lb.Height + headerH + 0.4
		for _, side in { -1, 1 } do
			local px = x + side * (lb.Width / 2 - 0.6)
			Parts.box(area, "Post", Vector3.new(px - 0.4, 0, lb.Z + 0.3), Vector3.new(px + 0.4, topY, lb.Z + 1.1), hex(C.WoodDark))
		end
		Parts.sign(area, "Header", Vector3.new(lb.Width, headerH, 0.6), CFrame.new(x, lb.Bottom + lb.Height + headerH / 2 + 0.2, lb.Z), t[1], hex(t[2]))
		-- Body: no fake standings. The global ranking system is not implemented yet.
		Parts.sign(area, "Body", Vector3.new(lb.Width, lb.Height, 0.6), CFrame.new(x, lb.Bottom + lb.Height / 2, lb.Z), "Coming soon!", hex(C.Board), hex("#B8C2CC"))
	end
end

local function seller(hub: Instance)
	local pos = WorldConfig.Seller
	local k = pos.Scale
	local area = Parts.folder(hub, "MutantBuyer")
	local base = CFrame.new(pos.X, 0, pos.Z)
	local red, white, wood = hex("#FF4F6D"), hex(C.White), hex(C.Wood)
	local function block(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		return Parts.part(area, name, size * k, base * CFrame.new(offset * k), color)
	end
	-- Stall (front = -Z, toward the labs): counter, back wall, corner posts, striped awning, sign.
	local counter = block("Counter", Vector3.new(26, 6, 6), Vector3.new(0, 3, -6), wood)
	block("CounterTop", Vector3.new(28, 1, 8), Vector3.new(0, 6.5, -6), hex(C.WoodDark))
	block("BackWall", Vector3.new(26, 18, 2), Vector3.new(0, 9, 10), hex("#FFE2A1"))
	for _, x in { -12.5, 12.5 } do
		for _, z in { -8.5, 9 } do
			block("Post", Vector3.new(2, 20, 2), Vector3.new(x, 10, z), wood)
		end
	end
	Props.Awning(area, base * CFrame.new(0, 20.6 * k, 0), 30 * k, 22 * k, red, white)
	Parts.sign(area, "SellSign", Vector3.new(34, 8, 1.5) * k, base * CFrame.new(Vector3.new(0, 26, -11) * k), "SELL MUTANTS", red)
	-- The buyer stands behind the counter, about as tall as a player (Npc is ~16 studs at scale 1).
	Props.Npc(area, base * CFrame.new(0, 0, 3 * k), 0.38, hex("#2ECC71"), hex("#8E5A2E"))
	block("Crate", Vector3.new(6, 6, 6), Vector3.new(18, 3, -4), wood)
	block("Crate", Vector3.new(5, 5, 5), Vector3.new(19, 8.5, -4), hex(C.WoodDark))
	Props.Flask(area, base * CFrame.new(-19 * k, 0, -4 * k), 0.9 * k, hex("#5BD95B"))
	Parts.prompt(counter, "SellPrompt", "Sell Mutants", "Mutant Buyer", 10)
end

function HubBuilder.build(world: Instance)
	local hub = Parts.folder(world, "Hub")
	local rng = Random.new(2024)
	terrain(hub, rng)
	stairs(hub)
	throwZone(hub)
	leaderboards(hub)
	seller(hub)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.4, 6)
	spawn.CFrame = CFrame.new(0, 0.2, WorldConfig.SpawnZ) * CFrame.Angles(0, math.pi, 0) -- face +Z
	spawn.Color = hex("#3FA9FF")
	spawn.TopSurface = Enum.SurfaceType.Studs
	spawn.Duration = 0
	spawn.Parent = hub
end

return HubBuilder
