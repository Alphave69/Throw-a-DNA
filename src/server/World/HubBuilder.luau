--!strict
-- Starting territory: checker grass, terraced dirt walls with grass caps, wall-top trees,
-- orange throw zone with the THROW DNA arch, leaderboards (left) and the mutant buyer (right).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Parts = require(script.Parent.Parts)
local Props = require(script.Parent.Props)

local hex = Parts.hex
local C = WorldConfig.Palette

local HubBuilder = {}

local function terrain(hub: Instance, rng: Random)
	local W, D = WorldConfig.Hub.Width / 2, WorldConfig.Hub.Depth
	local wall = WorldConfig.Walls
	local T, H, LH, LW = wall.Thickness, wall.Height, wall.LedgeHeight, wall.LedgeWidth
	local corridorHalf = WorldConfig.Corridor.Width / 2 + LW + T -- corridor walls own this strip
	local dirt, grass, grassB = hex(C.Dirt), hex(C.GrassA), hex(C.GrassB)
	local top = H + wall.CapHeight

	Parts.checker(hub, -W, 0, W, D, 0, WorldConfig.Hub.CheckerTile, WorldConfig.Hub.CheckerTile, grass, grassB)

	-- Tall outer walls: back, both sides, and the front on both sides of the corridor.
	Parts.wall(hub, -W - T, -T, W + T, 0, H, dirt, grass)
	Parts.wall(hub, W, 0, W + T, D, H, dirt, grass)
	Parts.wall(hub, -W - T, 0, -W, D, H, dirt, grass)
	Parts.wall(hub, corridorHalf, D, W + T, D + T, H, dirt, grass)
	Parts.wall(hub, -W - T, D, -corridorHalf, D + T, H, dirt, grass)

	-- Low grass ledges along the inside of the walls (a terrace step).
	Parts.wall(hub, -W, 0, W, LW, LH, dirt, grassB)
	Parts.wall(hub, W - LW, LW, W, D - LW, LH, dirt, grassB)
	Parts.wall(hub, -W, LW, -W + LW, D - LW, LH, dirt, grassB)
	local ledgeFromX = WorldConfig.Corridor.Width / 2 -- lines up with the corridor ledge
	Parts.wall(hub, ledgeFromX, D - LW, W, D, LH, dirt, grassB)
	Parts.wall(hub, -W, D - LW, -ledgeFromX, D, LH, dirt, grassB)

	-- Grass hanging over the tall walls' inner faces.
	Parts.drips(hub, Vector3.new(-W, top, 0), Vector3.new(W, top, 0), Vector3.new(0, 0, 1), grass, rng)
	Parts.drips(hub, Vector3.new(W, top, 0), Vector3.new(W, top, D), Vector3.new(-1, 0, 0), grass, rng)
	Parts.drips(hub, Vector3.new(-W, top, 0), Vector3.new(-W, top, D), Vector3.new(1, 0, 0), grass, rng)
	Parts.drips(hub, Vector3.new(corridorHalf, top, D), Vector3.new(W, top, D), Vector3.new(0, 0, -1), grass, rng)
	Parts.drips(hub, Vector3.new(-W, top, D), Vector3.new(-corridorHalf, top, D), Vector3.new(0, 0, -1), grass, rng)

	-- Trees on the wall tops, bushes on the ledges.
	local colors = { Main = hex(C.Leaves), Accent = hex("#FF7AB8"), Dark = hex(C.Stone) }
	for x = -W + 20, W - 20, 55 do
		Props.Tree(hub, CFrame.new(x + rng:NextNumber(-10, 10), top, -T / 2), rng:NextNumber(1.1, 1.6), colors)
	end
	for z = 30, D - 30, 60 do
		Props.Tree(hub, CFrame.new(W + T / 2, top, z + rng:NextNumber(-10, 10)), rng:NextNumber(1.1, 1.6), colors)
		Props.Tree(hub, CFrame.new(-W - T / 2, top, z + rng:NextNumber(-10, 10)), rng:NextNumber(1.1, 1.6), colors)
	end
	for _, side in { -1, 1 } do
		for x = corridorHalf + 20, W, 50 do
			Props.Tree(hub, CFrame.new(side * x, top, D + T / 2), rng:NextNumber(1.1, 1.6), colors)
		end
		for z = 40, D - 40, 45 do
			Props.Bush(hub, CFrame.new(side * (W - LW / 2), LH + wall.CapHeight, z), 1, colors)
		end
	end
end

local function throwZone(hub: Instance)
	local zone = WorldConfig.ThrowZone
	local x = zone.Width / 2
	local area = Parts.folder(hub, "ThrowZone")
	-- Orange checker raised slightly above the grass so the border is crisp.
	Parts.checker(area, -x, zone.ZMin, x, zone.ZMax, 0.4, zone.CheckerTile, zone.CheckerTile, hex(C.OrangeA), hex(C.OrangeB))
	local glow = hex(C.OrangeGlow)
	for _, edge in {
		{ Vector3.new(-x - 1, 0, zone.ZMin - 1), Vector3.new(x + 1, 0.9, zone.ZMin) },
		{ Vector3.new(-x - 1, 0, zone.ZMin), Vector3.new(-x, 0.9, zone.ZMax) },
		{ Vector3.new(x, 0, zone.ZMin), Vector3.new(x + 1, 0.9, zone.ZMax) },
	} do
		local strip = Parts.box(area, "GlowEdge", edge[1], edge[2], glow, Enum.Material.Neon)
		strip.CanCollide = false
	end

	-- THROW DNA arch over the corridor entrance.
	local pillarX = x + 8
	for _, side in { -1, 1 } do
		Parts.box(area, "ArchPillar", Vector3.new(side * pillarX - 4, 0, zone.ZMax - 6), Vector3.new(side * pillarX + 4, 46, zone.ZMax + 2), hex(C.OrangeA))
	end
	Parts.box(area, "ArchBeam", Vector3.new(-pillarX - 5, 46, zone.ZMax - 7), Vector3.new(pillarX + 5, 50, zone.ZMax + 3), hex(C.Wood))
	Parts.sign(area, "ThrowSign", Vector3.new(pillarX * 2 - 14, 18, 1.5), CFrame.new(0, 38, zone.ZMax - 7.5), "THROW DNA!", hex("#FF4F6D"))
end

local function leaderboards(hub: Instance)
	local lb = WorldConfig.Leaderboards
	local area = Parts.folder(hub, "Leaderboards")
	local titles = { { "Richest Players", "#2ECC71" }, { "Highest Level", "#3FA9FF" }, { "Rarest Mutants", "#B05CFF" } }
	for i, t in titles do
		local x = lb.X + (i - 2) * (lb.Width + lb.Gap)
		for _, side in { -1, 1 } do
			Parts.box(area, "Post", Vector3.new(x + side * (lb.Width / 2 - 3) - 1.5, 0, lb.Z), Vector3.new(x + side * (lb.Width / 2 - 3) + 1.5, 40, lb.Z + 3), hex(C.WoodDark))
		end
		local header = Parts.sign(area, "Header", Vector3.new(lb.Width, 7, 1.5), CFrame.new(x, 40, lb.Z), t[1], hex(t[2]))
		header.Name = "Header"
		-- Body: no fake standings. The global ranking system is not implemented yet.
		Parts.sign(area, "Body", Vector3.new(lb.Width, 22, 1.5), CFrame.new(x, 26, lb.Z), "Coming soon!", hex(C.Board), hex("#B8C2CC"))
	end
end

local function seller(hub: Instance)
	local pos = WorldConfig.Seller
	local area = Parts.folder(hub, "MutantBuyer")
	local base = CFrame.new(pos.X, 0, pos.Z)
	local red, white, wood = hex("#FF4F6D"), hex(C.White), hex(C.Wood)
	-- Stall: counter in front, back wall, corner posts, striped awning, big sign.
	local counter = Parts.part(area, "Counter", Vector3.new(26, 6, 6), base * CFrame.new(0, 3, -6), wood)
	Parts.part(area, "CounterTop", Vector3.new(28, 1, 8), base * CFrame.new(0, 6.5, -6), hex(C.WoodDark))
	Parts.part(area, "BackWall", Vector3.new(26, 18, 2), base * CFrame.new(0, 9, 10), hex("#FFE2A1"))
	for _, x in { -12.5, 12.5 } do
		for _, z in { -8.5, 9 } do
			Parts.part(area, "Post", Vector3.new(2, 20, 2), base * CFrame.new(x, 10, z), wood)
		end
	end
	Props.Awning(area, base * CFrame.new(0, 20.6, 0), 30, 22, red, white)
	Parts.sign(area, "SellSign", Vector3.new(34, 8, 1.5), base * CFrame.new(0, 26, -11), "SELL MUTANTS", red)
	-- The buyer stands behind the counter.
	Props.Npc(area, base * CFrame.new(0, 0, 3), 1.15, hex("#2ECC71"), hex("#8E5A2E"))
	-- Decor: crates and a cage.
	Parts.part(area, "Crate", Vector3.new(6, 6, 6), base * CFrame.new(18, 3, -4), wood)
	Parts.part(area, "Crate", Vector3.new(5, 5, 5), base * CFrame.new(19, 8.5, -4), hex(C.WoodDark))
	Props.Flask(area, base * CFrame.new(-19, 0, -4), 0.9, hex("#5BD95B"))
	Parts.prompt(counter, "SellPrompt", "Sell Mutants", "Mutant Buyer", 18)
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
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(0, 0.7, WorldConfig.SpawnZ) * CFrame.Angles(0, math.pi, 0) -- face +Z
	spawn.Color = hex("#3FA9FF")
	spawn.TopSurface = Enum.SurfaceType.Studs
	spawn.Duration = 0
	spawn.Parent = hub
end

return HubBuilder
