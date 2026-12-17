--!strict
-- Builds the Phase 1 block-out world from config: hub road, 6 labs, training zone,
-- throw pad and 22 biomes x 3 zones. Big, bright placeholder shapes only.
-- Scale reference: a default R15 character is ~5.5 studs tall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local WorldConfig = require(Config.WorldConfig)
local BiomeConfig = require(Config.BiomeConfig)
local ZoneConfig = require(Config.ZoneConfig)
local TrainingConfig = require(Config.TrainingConfig)

local WorldBuilder = {}

-- Filled by build(); read by PlotService / TrainingService / ThrowService.
WorldBuilder.Plots = {} :: { Model }
WorldBuilder.ThrowPad = (nil :: any) :: BasePart

local function hex(c: string): Color3
	return Color3.fromHex(c)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Big text with a thick outline, on the -Z (Front) face of the part.
local function label(target: BasePart, text: string, textColor: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = textColor or Color3.new(1, 1, 1)
	t.Name = "Text"
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 6
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = t
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = t
	t.Parent = gui
	gui.Parent = target
end

local function sign(parent: Instance, name: string, size: Vector3, cf: CFrame, text: string, bg: Color3): Part
	local p = part(parent, name, size, cf, bg)
	label(p, text)
	return p
end

local function prompt(parent: Instance, name: string, action: string, objectText: string, distance: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = objectText
	pp.HoldDuration = 0
	pp.MaxActivationDistance = distance
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

local function buildHub(world: Instance)
	local hub = folder(world, "Hub")
	local c = WorldConfig
	local hubCenterZ = c.RoadStartZ + c.HubLength / 2
	part(hub, "Ground", Vector3.new(c.HubWidth, 4, c.HubLength), CFrame.new(0, -2, hubCenterZ), hex("#8EE06A"), Enum.Material.Grass)

	local roadLength = c.ThrowOriginZ - c.RoadStartZ
	local roadZ = c.RoadStartZ + roadLength / 2
	part(hub, "Road", Vector3.new(c.RoadWidth, 1, roadLength), CFrame.new(0, 0.5, roadZ), hex("#4A4E5A"), Enum.Material.Concrete)
	for z = c.RoadStartZ + 10, c.ThrowOriginZ - 10, 24 do
		part(hub, "Stripe", Vector3.new(2, 0.2, 12), CFrame.new(0, 1.1, z), hex("#FFE135"), Enum.Material.Neon)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.new(0, 1.5, c.RoadStartZ + 14) * CFrame.Angles(0, math.pi, 0) -- face +Z
	spawn.Color = hex("#3FA9FF")
	spawn.Material = Enum.Material.Neon
	spawn.Duration = 0
	spawn.Parent = hub

	sign(hub, "WelcomeSign", Vector3.new(60, 16, 2), CFrame.new(0, 22, c.RoadStartZ + 34), "THROW DNA FOR MUTANTS", hex("#FF4F6D"))
end

local function buildPlots(world: Instance)
	local plotsFolder = folder(world, "Plots")
	local c = WorldConfig
	local s = c.PlotSize
	local colors = { "#FF7AB8", "#3FA9FF", "#FFB627", "#5BD95B", "#B05CFF", "#FF6A00" }
	local id = 0
	for row, z in c.PlotRowsZ do
		for _, side in { -1, 1 } do
			id += 1
			local x = side * c.PlotCenterX
			local model = Instance.new("Model")
			model.Name = "Plot" .. id
			model:SetAttribute("PlotId", id)
			local accent = hex(colors[id])

			local floor = part(model, "Floor", Vector3.new(s, 1, s), CFrame.new(x, 0.5, z), hex("#F2F5FA"), Enum.Material.SmoothPlastic)
			model.PrimaryPart = floor
			-- Coloured border rails.
			for _, r in {
				{ Vector3.new(s, 3, 2), Vector3.new(0, 2, s / 2 - 1) },
				{ Vector3.new(s, 3, 2), Vector3.new(0, 2, -s / 2 + 1) },
				{ Vector3.new(2, 3, s), Vector3.new(s / 2 - 1, 2, 0) },
				{ Vector3.new(2, 3, s), Vector3.new(-s / 2 + 1, 2, 0) },
			} do
				part(model, "Rail", r[1], CFrame.new(x, 0, z) + r[2], accent)
			end
			-- Entrance gap on the road side.
			local gapX = x - side * (s / 2 - 1)
			for _, p in model:GetChildren() do
				if p.Name == "Rail" and math.abs((p :: BasePart).Position.X - gapX) < 0.01 then
					(p :: BasePart).Size = Vector3.new(2, 3, s - 24)
				end
			end

			-- 12 mutant display slots (4 x 3), used in Phase 2.
			local slots = folder(model, "Slots")
			local n = 0
			for gx = 0, 3 do
				for gz = 0, 2 do
					n += 1
					local slot = part(slots, "Slot" .. n, Vector3.new(10, 0.4, 10), CFrame.new(x + (gx - 1.5) * 16, 1.2, z + (gz - 1) * 22), accent:Lerp(Color3.new(1, 1, 1), 0.5))
					slot:SetAttribute("SlotIndex", n)
				end
			end

			-- Owner sign facing the road.
			local signCf = CFrame.new(x - side * (s / 2 + 2), 14, z + 20) * CFrame.Angles(0, side * math.pi / 2, 0)
			sign(model, "OwnerSign", Vector3.new(36, 12, 1.5), signCf, "Empty Lab", accent)
			part(model, "SignPost", Vector3.new(2, 14, 2), CFrame.new(x - side * (s / 2 + 2), 4, z + 20), hex("#4A4E5A"))

			local spawnPart = part(model, "SpawnPoint", Vector3.new(6, 1, 6), CFrame.new(x, 1.5, z), accent, Enum.Material.Neon)
			spawnPart.CanCollide = false
			spawnPart.Transparency = 0.5

			model:SetAttribute("Row", row)
			model.Parent = plotsFolder
			WorldBuilder.Plots[id] = model
		end
	end
end

-- Placeholder shapes per training machine: { size, offset, shape? }.
local MACHINE_SHAPES: { [string]: { { any } } } = {
	Dumbbell = { { Vector3.new(16, 2, 2), Vector3.new(0, 6, 0), Enum.PartType.Cylinder }, { Vector3.new(3, 9, 9), Vector3.new(-7, 6, 0), Enum.PartType.Cylinder }, { Vector3.new(3, 9, 9), Vector3.new(7, 6, 0), Enum.PartType.Cylinder } },
	Bench = { { Vector3.new(6, 3, 14), Vector3.new(0, 3.5, 0) }, { Vector3.new(18, 1.5, 1.5), Vector3.new(0, 10, -3), Enum.PartType.Cylinder }, { Vector3.new(1.5, 9, 1.5), Vector3.new(-6, 6, -3) }, { Vector3.new(1.5, 9, 1.5), Vector3.new(6, 6, -3) } },
	PunchBag = { { Vector3.new(14, 2, 2), Vector3.new(0, 20, 0) }, { Vector3.new(2, 20, 2), Vector3.new(-6, 10, 0) }, { Vector3.new(10, 6, 6), Vector3.new(0, 11, 0), Enum.PartType.Cylinder } },
	Treadmill = { { Vector3.new(8, 2, 18), Vector3.new(0, 2, 0) }, { Vector3.new(1.5, 10, 1.5), Vector3.new(-4, 6, -8) }, { Vector3.new(1.5, 10, 1.5), Vector3.new(4, 6, -8) }, { Vector3.new(9.5, 3, 1.5), Vector3.new(0, 11, -8) } },
	GeneSquat = { { Vector3.new(2, 18, 2), Vector3.new(-7, 9, 0) }, { Vector3.new(2, 18, 2), Vector3.new(7, 9, 0) }, { Vector3.new(20, 1.5, 1.5), Vector3.new(0, 12, 0), Enum.PartType.Cylinder }, { Vector3.new(3, 10, 10), Vector3.new(-9.5, 12, 0), Enum.PartType.Cylinder }, { Vector3.new(3, 10, 10), Vector3.new(9.5, 12, 0), Enum.PartType.Cylinder } },
}

local function buildTraining(world: Instance)
	local training = folder(world, "Training")
	local z = WorldConfig.TrainingCenterZ
	part(training, "Floor", Vector3.new(200, 1, 90), CFrame.new(0, 0.6, z), hex("#FFB627"), Enum.Material.SmoothPlastic)
	sign(training, "Sign", Vector3.new(70, 16, 2), CFrame.new(0, 30, z + 40), "TRAINING ZONE", hex("#FF6A00"))

	local count = #TrainingConfig.List
	for i, equip in TrainingConfig.List do
		local x = (i - (count + 1) / 2) * 36
		local model = Instance.new("Model")
		model.Name = equip.Id
		local base = part(model, "Base", Vector3.new(24, 1, 24), CFrame.new(x, 1.5, z), hex(equip.Color):Lerp(Color3.new(1, 1, 1), 0.4))
		model.PrimaryPart = base
		for _, spec in MACHINE_SHAPES[equip.Id] or ({} :: { { any } }) do
			part(model, "Shape", spec[1], CFrame.new(x, 2, z) + spec[2], hex(equip.Color), Enum.Material.SmoothPlastic, spec[3])
		end
		-- Floating name above the machine.
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromScale(18, 5)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 26, 0)
		bb.LightInfluence = 0
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = string.format("%s\n+%d Strength", equip.DisplayName, equip.StrengthPerRep)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Parent = t
		t.Parent = bb
		bb.Parent = base

		local pp = prompt(base, "TrainPrompt", "Train", equip.DisplayName, 16)
		pp:SetAttribute("EquipmentId", equip.Id)
		model.Parent = training
	end
end

local function buildThrowPad(world: Instance)
	local pad = folder(world, "ThrowArea")
	local z = WorldConfig.ThrowPadZ
	local disc = part(pad, "ThrowPad", Vector3.new(2, 32, 32), CFrame.new(0, 1.5, z) * CFrame.Angles(0, 0, math.rad(90)), hex("#FF4F6D"), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	part(pad, "Ring", Vector3.new(1.6, 38, 38), CFrame.new(0, 1.2, z) * CFrame.Angles(0, 0, math.rad(90)), hex("#FFE135"), Enum.Material.Neon, Enum.PartType.Cylinder)
	-- Big arrow pointing down range (+Z).
	part(pad, "ArrowBody", Vector3.new(6, 1, 20), CFrame.new(0, 2.6, z + 4), hex("#FFFFFF"))
	part(pad, "ArrowHead", Vector3.new(12, 1, 12), CFrame.new(0, 2.6, z + 14) * CFrame.Angles(0, math.rad(45), 0), hex("#FFFFFF"))
	sign(pad, "Sign", Vector3.new(50, 14, 2), CFrame.new(0, 26, z - 22), "THROW DNA HERE!", hex("#B05CFF"))
	prompt(disc, "ThrowPrompt", "Throw DNA", "Throw Pad", 20)
	WorldBuilder.ThrowPad = disc
end

local function buildBiomes(world: Instance)
	local biomes = folder(world, "Biomes")
	local w = WorldConfig.BiomeWidth
	local originZ = WorldConfig.ThrowOriginZ
	for _, biome in BiomeConfig.List do
		local bf = folder(biomes, string.format("%02d_%s", biome.Index, biome.Id))
		local ground, accent = hex(biome.GroundColor), hex(biome.AccentColor)
		local material = (Enum.Material :: any)[biome.Material] :: Enum.Material
		local rng = Random.new(biome.Index * 1000)

		for zi = 1, ZoneConfig.ZonesPerBiome do
			local zone = ZoneConfig.List[(biome.Index - 1) * ZoneConfig.ZonesPerBiome + zi]
			local len = zone.EndDistance - zone.StartDistance
			local cz = originZ + zone.StartDistance + len / 2
			local floor = part(bf, "Zone" .. zone.Index, Vector3.new(w, 4, len), CFrame.new(0, -2, cz), ground:Lerp(Color3.new(1, 1, 1), (zi - 1) * 0.12), material)
			floor:SetAttribute("ZoneIndex", zone.Index)
			-- Zone marker line + sign at the start of each zone.
			part(bf, "ZoneLine", Vector3.new(w, 0.4, 3), CFrame.new(0, 0.2, originZ + zone.StartDistance + 1.5), accent, Enum.Material.Neon)
			sign(bf, "ZoneSign", Vector3.new(36, 14, 1.5), CFrame.new(-w / 2 + 30, 12, originZ + zone.StartDistance + 4), string.format("ZONE %d\nLevel %d+", zone.Index, zone.RequiredLevel), accent:Lerp(Color3.new(0, 0, 0), 0.25))

			-- Big decorative props away from the centre lane.
			for _ = 1, 4 do
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local x = side * rng:NextNumber(40, w / 2 - 20)
				local pz = cz + rng:NextNumber(-len / 2 + 15, len / 2 - 15)
				local h = rng:NextNumber(14, 34)
				if rng:NextNumber() < 0.5 then
					part(bf, "PropStem", Vector3.new(4, h, 4), CFrame.new(x, h / 2, pz), ground:Lerp(Color3.new(0, 0, 0), 0.35))
					part(bf, "PropTop", Vector3.one * h * 0.8, CFrame.new(x, h, pz), accent, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
				else
					part(bf, "PropRock", Vector3.new(h, h * 0.8, h), CFrame.new(x, h * 0.3, pz) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(10)), accent:Lerp(ground, 0.5))
				end
			end
		end

		-- Arch with the biome name at the biome start.
		local startZ = originZ + ZoneConfig.List[(biome.Index - 1) * ZoneConfig.ZonesPerBiome + 1].StartDistance
		for _, side in { -1, 1 } do
			part(bf, "ArchPillar", Vector3.new(10, 60, 10), CFrame.new(side * (w / 2 - 15), 30, startZ), accent)
		end
		sign(bf, "BiomeSign", Vector3.new(w - 20, 24, 4), CFrame.new(0, 66, startZ), string.format("%d. %s", biome.Index, string.upper(biome.Name)), accent:Lerp(Color3.new(0, 0, 0), 0.2))
	end
end

function WorldBuilder.build()
	local old = workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "World"
	buildHub(world)
	buildPlots(world)
	buildTraining(world)
	buildThrowPad(world)
	buildBiomes(world)
	world.Parent = workspace
end

return WorldBuilder
