--!strict
-- Starting plateau: soft pixel grass, dirt walls in gentle strata with grass caps and rounded
-- grass lips, wall-top trees, the narrow orange throw strip along the whole cliff edge (with an
-- invisible wall: no walking down into the valley), leaderboard panels set into the left wall
-- and the mutant buyer on the right. All sizes from WorldConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Parts = require(script.Parent.Parts)
local Props = require(script.Parent.Props)

local hex = Parts.hex
local C = WorldConfig.Palette

local HubBuilder = {}

-- Outer x of the valley walls: the plateau's front edge is a cliff inside this.
local function corridorOuter(): number
	local c = WorldConfig.Corridor
	return c.Width / 2 + c.LedgeWidth + c.WallThickness
end

-- True when (x, z) is open plateau grass: not under a ledge, a pen or the throw strip.
-- Pixels elsewhere would be hidden or would share a face with what covers them.
local function openGrass(x: number, z: number): boolean
	local W, LW = WorldConfig.Hub.Width / 2, WorldConfig.Walls.LedgeWidth
	if math.abs(x) > W - LW or z < LW or z > WorldConfig.ThrowZone.ZMin then
		return false
	end
	local p = WorldConfig.Plot
	if z < p.BackZ or z >= p.BackZ + p.Depth then
		return true
	end
	local total = p.Count * p.Width + (p.Count - 1) * p.Gap
	local rel = x + total / 2
	return not (rel >= 0 and rel < total and rel % (p.Width + p.Gap) < p.Width)
end

local function terrain(hub: Instance, rng: Random)
	local W, D = WorldConfig.Hub.Width / 2, WorldConfig.Hub.Depth
	local wall = WorldConfig.Walls
	local T, H, LH, LW = wall.Thickness, wall.Height, wall.LedgeHeight, wall.LedgeWidth
	local outer = corridorOuter()
	local floorY = WorldConfig.Corridor.FloorY
	local dirt, grass, grassB = hex(C.Dirt), hex(C.GrassA), hex(C.GrassB)
	local capMid = wall.CapHeight / 2

	-- Soft pixel grass: two shades very close to the base green, whole cells on open grass only.
	local tile = WorldConfig.Hub.PixelTile
	local k = WorldConfig.Hub.PixelShade
	local shades = { grass:Lerp(Color3.new(1, 1, 1), k), grass:Lerp(Color3.new(0, 0, 0), k) }
	Parts.box(hub, "Floor", Vector3.new(-W, -4, 0), Vector3.new(W, 0, D), grass)
	for x = -W, W - tile, tile do
		for z = 0, D - tile, tile do
			local a, b = x + 0.02, x + tile - 0.02
			local c, d = z + 0.02, z + tile - 0.02
			local open = openGrass(a, c) and openGrass(b, c) and openGrass(a, d) and openGrass(b, d) and openGrass(x + tile / 2, z + tile / 2)
			if open and rng:NextNumber() < WorldConfig.Hub.PixelFill then
				-- Inset 0.02 per side: pixel faces never line up with props standing on the grass.
				local px = Parts.box(hub, "Pixel", Vector3.new(a, 0, c), Vector3.new(b, 0.15, d), shades[rng:NextInteger(1, 2)])
				px.CanQuery = false
			end
		end
	end

	-- Cliff body under the front edge, down to the valley floor.
	Parts.box(hub, "Cliff", Vector3.new(-outer, floorY - 4, D - 8), Vector3.new(outer, -4, D), dirt)

	-- Outer walls: back, sides, the front on both sides of the valley, and corner blocks.
	-- Lips run only along exposed inner edges, so no lip ever lies on another cap.
	Parts.wall(hub, -W, -T, W, 0, -6, H, dirt, grass)
	Parts.wall(hub, W, 0, W + T, D, -6, H, dirt, grass)
	Parts.wall(hub, -W - T, 0, -W, D, -6, H, dirt, grass)
	Parts.wall(hub, outer, D, W, D + T, floorY - 4, H, dirt, grass)
	Parts.wall(hub, -W, D, -outer, D + T, floorY - 4, H, dirt, grass)
	for _, sx in { -1, 1 } do
		local a, b = math.min(sx * W, sx * (W + T)), math.max(sx * W, sx * (W + T))
		Parts.wall(hub, a, -T, b, 0, -6, H, dirt, grass)
		Parts.wall(hub, a, D, b, D + T, floorY - 4, H, dirt, grass)
	end
	local y = H + capMid
	Parts.lip(hub, Vector3.new(-W, y, 0), Vector3.new(W, y, 0), grass)
	Parts.lip(hub, Vector3.new(W, y, 0), Vector3.new(W, y, D), grass)
	Parts.lip(hub, Vector3.new(-W, y, 0), Vector3.new(-W, y, D), grass)
	Parts.lip(hub, Vector3.new(outer, y, D), Vector3.new(W, y, D), grass)
	Parts.lip(hub, Vector3.new(-W, y, D), Vector3.new(-outer, y, D), grass)

	-- Low grass ledges along the inside of the back and side walls.
	Parts.wall(hub, -W + LW, 0, W - LW, LW, -6, LH, dirt, grassB)
	Parts.wall(hub, W - LW, 0, W, D, -6, LH, dirt, grassB)
	Parts.wall(hub, -W, 0, -W + LW, D, -6, LH, dirt, grassB)
	local ly = LH + capMid
	Parts.lip(hub, Vector3.new(-W + LW, ly, LW), Vector3.new(W - LW, ly, LW), grassB)
	Parts.lip(hub, Vector3.new(W - LW, ly, LW), Vector3.new(W - LW, ly, D), grassB)
	Parts.lip(hub, Vector3.new(-W + LW, ly, LW), Vector3.new(-W + LW, ly, D), grassB)

	-- Cartoon dirt texture: pebbles on every dirt face that faces the plateau.
	-- Not behind the leaderboard panels (left wall).
	local lb = WorldConfig.Leaderboards
	local lbHalf = 1.5 * lb.Width + lb.Gap + 2
	local function behindBoards(p: Vector3): boolean
		return p.X > 0 and math.abs(p.Z - lb.Z) < lbHalf and p.Y > lb.Bottom - 2 and p.Y < lb.Bottom + lb.Height + lb.HeaderHeight + 3
	end
	local function face(center: Vector3, normal: Vector3): CFrame
		return CFrame.lookAt(center, center + normal)
	end
	local capTop = LH + wall.CapHeight
	local upper = (capTop + H) / 2
	Parts.pebbles(hub, face(Vector3.new(0, upper, 0), Vector3.zAxis), 2 * W, H - capTop, dirt, rng)
	for _, sx in { -1, 1 } do
		Parts.pebbles(hub, face(Vector3.new(sx * W, upper, D / 2), Vector3.xAxis * -sx), D, H - capTop, dirt, rng, behindBoards)
		Parts.pebbles(hub, face(Vector3.new(sx * (outer + W) / 2, H / 2, D), -Vector3.zAxis), W - outer, H, dirt, rng)
		Parts.pebbles(hub, face(Vector3.new(sx * (W - LW), LH / 2, (LW + D) / 2), Vector3.xAxis * -sx), D - LW, LH, dirt, rng)
	end
	Parts.pebbles(hub, face(Vector3.new(0, LH / 2, LW), Vector3.zAxis), 2 * (W - LW), LH, dirt, rng)

	-- Trees on the wall tops, bushes on the side ledges.
	local top = H + wall.CapHeight
	local colors = { Main = hex(C.Leaves), Accent = hex("#FF7AB8"), Dark = hex(C.Stone) }
	local lo, hi = wall.TreeScale[1], wall.TreeScale[2]
	local step = wall.TreeSpacing
	for x = -W + 10, W - 10, step do
		Props.Tree(hub, CFrame.new(x + rng:NextNumber(-4, 4), top, -T / 2), rng:NextNumber(lo, hi), colors)
	end
	for _, side in { -1, 1 } do
		for z = 14, D - 10, step do
			Props.Tree(hub, CFrame.new(side * (W + T / 2), top, z + rng:NextNumber(-4, 4)), rng:NextNumber(lo, hi), colors)
		end
		for x = outer + 10, W, step do
			Props.Tree(hub, CFrame.new(side * x, top, D + T / 2), rng:NextNumber(lo, hi), colors)
		end
		for z = 16, 50, 17 do -- back half only: the left wall's front half carries the leaderboards
			Props.Bush(hub, CFrame.new(side * (W - LW / 2), LH + wall.CapHeight, z), 0.35, colors)
		end
	end
end

-- Narrow orange strip from valley wall to valley wall, right at the cliff edge.
local function throwZone(hub: Instance)
	local zone = WorldConfig.ThrowZone
	local x = zone.Width / 2
	local y = zone.RaiseY
	local area = Parts.folder(hub, "ThrowZone")
	-- The strip sits on the plateau floor (bottom y = 0): its front face over the cliff never
	-- shares a plane with the plateau floor's front face.
	Parts.checker(area, -x, zone.ZMin, x, zone.ZMax, y, zone.CheckerTile, zone.CheckerTile, hex(C.OrangeA), hex(C.OrangeB), 0)
	-- Soft glow on the back and side edges, below the tile tops (no shared top plane).
	local glow = hex(C.OrangeGlow)
	for _, edge in {
		{ Vector3.new(-x - 0.5, 0, zone.ZMin - 0.5), Vector3.new(x + 0.5, y + 0.1, zone.ZMin) },
		{ Vector3.new(-x - 0.5, 0, zone.ZMin), Vector3.new(-x, y + 0.1, zone.ZMax) },
		{ Vector3.new(x, 0, zone.ZMin), Vector3.new(x + 0.5, y + 0.1, zone.ZMax) },
	} do
		local strip = Parts.box(area, "GlowEdge", edge[1], edge[2], glow, Enum.Material.Neon)
		strip.Transparency = zone.GlowTransparency
		strip.CanCollide = false
		strip.CanQuery = false
	end
	-- Invisible wall over the whole cliff edge: the valley is for capsules, not for walking.
	local outer = corridorOuter()
	local barrier = Parts.box(area, "EdgeBarrier", Vector3.new(-outer, 0, zone.ZMax), Vector3.new(outer, zone.EdgeBarrier, zone.ZMax + 0.6), glow)
	barrier.Transparency = 1
	barrier.CanQuery = false
	barrier.CastShadow = false
end

-- Leaderboard panels set flat into the left (+X) wall, above the side ledge.
-- No fake standings: the global ranking system is not implemented yet.
local function leaderboards(hub: Instance)
	local lb = WorldConfig.Leaderboards
	local W = WorldConfig.Hub.Width / 2
	local area = Parts.folder(hub, "Leaderboards")
	local faceMinusX = CFrame.Angles(0, math.rad(90), 0) -- sign front (-Z) turned to -X
	local depth = 0.4
	-- Parts.sign's border ends 0.7 * depth behind the board centre: that face rests on the wall.
	local x = W - 0.7 * depth
	local titles = { { "Richest Players", "#2ECC71" }, { "Highest Level", "#3FA9FF" }, { "Rarest Mutants", "#B05CFF" } }
	for i, t in titles do
		local z = lb.Z + (i - 2) * (lb.Width + lb.Gap)
		Parts.sign(area, "Body", Vector3.new(lb.Width, lb.Height, depth), CFrame.new(x, lb.Bottom + lb.Height / 2, z) * faceMinusX, "Coming soon!", hex(C.Board), hex("#B8C2CC"))
		Parts.sign(area, "Header", Vector3.new(lb.Width, lb.HeaderHeight, depth), CFrame.new(x, lb.Bottom + lb.Height + lb.HeaderHeight / 2 + 1, z) * faceMinusX, t[1], hex(t[2]))
	end
	-- Flat on the wall; the wall itself blocks movement.
	for _, d in area:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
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
	Parts.studs(block("CounterTop", Vector3.new(28, 1, 8), Vector3.new(0, 6.5, -6), hex(C.WoodDark)))
	block("BackWall", Vector3.new(26, 18, 2), Vector3.new(0, 9, 10), hex("#FFE2A1"))
	for _, x in { -12.5, 12.5 } do
		for _, z in { -8.5, 9 } do
			block("Post", Vector3.new(2, 20, 2), Vector3.new(x, 10, z), wood)
		end
	end
	Props.Awning(area, base * CFrame.new(0, 20.6 * k, 0), 30 * k, 22 * k, red, white)
	Parts.sign(area, "SellSign", Vector3.new(34, 8, 1.5) * k, base * CFrame.new(Vector3.new(0, 27.5, -11) * k), "SELL MUTANTS", red) -- clear of the awning
	-- The buyer stands behind the counter, about as tall as a player (Npc is ~16 studs at scale 1).
	Props.Npc(area, base * CFrame.new(0, 0, 3 * k), 0.38, hex("#2ECC71"), hex("#8E5A2E"))
	Parts.studs(block("Crate", Vector3.new(6, 6, 6), Vector3.new(18, 3, -4), wood))
	Parts.studs(block("Crate", Vector3.new(5, 5, 5), Vector3.new(19, 8.5, -4), hex(C.WoodDark)))
	Props.Flask(area, base * CFrame.new(-19 * k, 0, -4 * k), 0.9 * k, hex("#5BD95B"))
	Parts.prompt(counter, "SellPrompt", "Sell Mutants", "Mutant Buyer", 10)
end

function HubBuilder.build(world: Instance)
	local hub = Parts.folder(world, "Hub")
	local rng = Random.new(2024)
	terrain(hub, rng)
	throwZone(hub)
	leaderboards(hub)
	seller(hub)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.4, 6)
	spawn.CFrame = CFrame.new(0, 0.2, WorldConfig.SpawnZ) * CFrame.Angles(0, math.pi, 0) -- face +Z
	spawn.Color = hex("#3FA9FF")
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0
	spawn.Parent = hub
end

return HubBuilder
