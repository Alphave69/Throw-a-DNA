--!strict
-- Six open pens in one row along the back of the plateau. Entrance faces +Z.
-- Each pen: pixel lab grass, a knee-high toy fence, an entrance with the owner sign
-- (avatar, name, income), a capacity panel and small science decor in the back corners.
-- The personal pull-up bar and DNA shop stand OUTSIDE the pen, in front of the entrance.
-- The middle of the pen stays empty: mutants will roam there (Phase 2). All sizes: WorldConfig.Plot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local TrainingConfig = require(ReplicatedStorage.Shared.Config.TrainingConfig)
local Parts = require(script.Parent.Parts)
local Props = require(script.Parent.Props)

local hex = Parts.hex
local C = WorldConfig.Palette
local FACE_PLUS_Z = CFrame.Angles(0, math.pi, 0) -- turns a part's front (-Z) toward +Z

local PlotBuilder = {}

function PlotBuilder.centerX(index: number): number
	local p = WorldConfig.Plot
	local total = p.Count * p.Width + (p.Count - 1) * p.Gap
	return -total / 2 + p.Width / 2 + (index - 1) * (p.Width + p.Gap)
end

-- Owner sign: avatar on the left, name and income on the right. PlotService fills it.
local function ownerSign(parent: Instance, cf: CFrame, accent: Color3): Part
	local s = WorldConfig.Plot.Sign
	local board = Parts.part(parent, "OwnerSign", Vector3.new(s.Width, s.Height, 0.5), cf, hex(C.Board), Enum.Material.SmoothPlastic)
	Parts.part(parent, "OwnerSignBorder", Vector3.new(s.Width + 0.6, s.Height + 0.6, 0.3), cf * CFrame.new(0, 0, 0.3), accent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.Size = UDim2.fromScale(0.3, 0.86)
	avatar.Position = UDim2.fromScale(0.02, 0.07)
	avatar.BackgroundColor3 = accent
	avatar.Image = ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = avatar
	avatar.Parent = gui
	local specs: { { Name: string, Y: number, Text: string, Color: Color3 } } = {
		{ Name = "OwnerName", Y = 0.08, Text = "Empty Lab", Color = Color3.new(1, 1, 1) },
		{ Name = "Income", Y = 0.55, Text = "", Color = hex("#5BD95B") },
	}
	for _, spec in specs do
		local t = Instance.new("TextLabel")
		t.Name = spec.Name
		t.Size = UDim2.fromScale(0.64, 0.4)
		t.Position = UDim2.fromScale(0.34, spec.Y)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = spec.Text
		t.TextColor3 = spec.Color
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Parent = t
		t.Parent = gui
	end
	gui.Parent = board
	return board
end

-- Bar at Bar.Height: a jump away for an R15 character.
local function pullUpBar(model: Model, base: CFrame, accent: Color3, plotId: number)
	local b = WorldConfig.Plot.Bar
	local metal, dark = hex("#C9D3E0"), hex("#4A4E5A")
	local pad = Parts.part(model, "PullUpBase", Vector3.new(b.Width + 1.5, 0.3, 3), base * CFrame.new(0, 0.15, 0), accent)
	for _, x in { -b.Width / 2, b.Width / 2 } do
		Parts.part(model, "PullUpPost", Vector3.new(0.5, b.Height + 0.5, 0.5), base * CFrame.new(x, (b.Height + 0.5) / 2, 0), dark)
		Parts.part(model, "PullUpCap", Vector3.new(0.8, 0.5, 0.8), base * CFrame.new(x, b.Height + 0.75, 0), accent)
	end
	Parts.part(model, "PullUpBar", Vector3.new(b.Width + 0.4, 0.35, 0.35), base * CFrame.new(0, b.Height, 0), metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	Parts.billboard(pad, string.format("PULL-UPS\n+%d STR", TrainingConfig.StrengthPerRep), Vector2.new(6, 2.2), b.Height + 2.2)
	local pp = Parts.prompt(pad, "PullUpPrompt", "Pull Up", "Pull-up Bar", 8)
	pp:SetAttribute("PlotId", plotId)
end

local function shopKiosk(model: Model, base: CFrame, accent: Color3, plotId: number)
	local s = WorldConfig.Plot.Shop
	local w, ch, roof = s.Width, s.CounterHeight, s.RoofHeight
	local white, wood = hex(C.White), hex(C.Wood)
	-- base faces +Z (toward the common area); local -Z is the customer side.
	local counter = Parts.part(model, "ShopCounter", Vector3.new(w, ch, 1.4), base * CFrame.new(0, ch / 2, -1.2), wood)
	Parts.part(model, "ShopCounterTop", Vector3.new(w + 0.4, 0.3, 1.8), base * CFrame.new(0, ch + 0.15, -1.2), accent)
	Parts.part(model, "ShopBack", Vector3.new(w, roof, 0.4), base * CFrame.new(0, roof / 2, 1.6), hex("#E8F6FF"))
	for _, x in { -(w / 2 - 0.2), w / 2 - 0.2 } do
		Parts.part(model, "ShopPost", Vector3.new(0.4, roof, 0.4), base * CFrame.new(x, roof / 2, -1.9), wood)
	end
	Props.Awning(model, base * CFrame.new(0, roof + 0.6, -0.2), w + 1, 4.4, accent, white)
	Parts.sign(model, "ShopSign", Vector3.new(w, 1.4, 0.4), base * CFrame.new(0, roof + 2.1, -2.3), "DNA SHOP", hex("#2ECC71"))
	-- Coloured flasks on the counter.
	for i, liquid in { "#FF4F6D", "#3FA9FF", "#FFE135" } do
		Props.TestTube(model, base * CFrame.new(-1.8 + (i - 1) * 1.8, ch + 0.3, -1.2), 0.12, hex(liquid))
	end
	local pp = Parts.prompt(counter, "ShopPrompt", "Open", "DNA Shop", 8)
	pp:SetAttribute("PlotId", plotId)
end

local function buildPlot(parent: Instance, index: number): Model
	local p = WorldConfig.Plot
	local cx = PlotBuilder.centerX(index)
	local hx = p.Width / 2
	local back, front = p.BackZ, p.BackZ + p.Depth
	local y = p.FloorTop
	local accent = hex(WorldConfig.PlotColors[index])
	local wood, woodDark = hex(C.Wood), hex(C.WoodDark)
	local rng = Random.new(index * 77)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model:SetAttribute("PlotId", index)

	-- Floor: a 0.4-stud step above the plateau grass.
	Parts.pixelFloor(model, cx - hx, back, cx + hx, front, y, p.PixelTile, hex(C.LabGrassA), { hex(C.LabGrassB), hex(C.GrassB) }, 0.4, rng)

	-- Knee-high fence: back and sides closed, front split by the entrance.
	local gate = p.EntranceWidth / 2
	local h, sp = p.FenceHeight, p.FencePostSpacing
	Props.Fence(model, Vector3.new(cx - hx, y, back), Vector3.new(cx + hx, y, back), h, sp, wood, woodDark)
	Props.Fence(model, Vector3.new(cx - hx, y, back), Vector3.new(cx - hx, y, front), h, sp, wood, woodDark)
	Props.Fence(model, Vector3.new(cx + hx, y, back), Vector3.new(cx + hx, y, front), h, sp, wood, woodDark)
	Props.Fence(model, Vector3.new(cx - hx, y, front), Vector3.new(cx - gate, y, front), h, sp, wood, woodDark)
	Props.Fence(model, Vector3.new(cx + gate, y, front), Vector3.new(cx + hx, y, front), h, sp, wood, woodDark)

	-- Entrance: two slim posts carrying the owner sign above head height.
	local sign = p.Sign
	local postTop = sign.Bottom + sign.Height + 0.4
	for _, side in { -1, 1 } do
		Parts.part(model, "GatePost", Vector3.new(0.8, postTop, 0.8), CFrame.new(cx + side * (gate + 0.4), postTop / 2, front), accent)
	end
	ownerSign(model, CFrame.new(cx, sign.Bottom + sign.Height / 2, front + 0.7) * FACE_PLUS_Z, accent)

	-- Capacity panel on a short post at the front fence (upgrades arrive with the Phase 2 lab system).
	local panelX = cx + hx - 5
	Parts.part(model, "CapacityPost", Vector3.new(0.5, 2.6, 0.5), CFrame.new(panelX, 1.3, front + 0.2), woodDark)
	Parts.sign(model, "CapacityPanel", Vector3.new(4.6, 1.8, 0.3), CFrame.new(panelX, 3.4, front + 0.6) * FACE_PLUS_Z, string.format("CAPACITY %d\nUPGRADE SOON", EconomyConfig.PlotCapacity), hex("#3B4A8C"))

	-- Personal training and shop, outside the pen in front of the entrance.
	pullUpBar(model, CFrame.new(cx + p.Bar.OffsetX, 0, front + p.Bar.OffsetZ), accent, index)
	shopKiosk(model, CFrame.new(cx + p.Shop.OffsetX, 0, front + p.Shop.OffsetZ) * FACE_PLUS_Z, accent, index)

	-- Small science corner in the back corners; the middle stays free.
	Props.TestTube(model, CFrame.new(cx - hx + 3, y, back + 3), 0.25, hex("#5BD95B"))
	Props.TestTube(model, CFrame.new(cx - hx + 5.5, y, back + 2.5), 0.2, hex("#FF7AB8"))
	Props.Flask(model, CFrame.new(cx + hx - 6.5, y, back + 3), 0.3, hex("#3FA9FF"))
	Props.Generator(model, CFrame.new(cx + hx - 3, y, back + 3.5), 0.3, accent)

	local spawnPoint = Parts.part(model, "SpawnPoint", Vector3.new(4, 0.2, 4), CFrame.new(cx, 0.3, front + p.SpawnOffsetZ), accent)
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	spawnPoint.CanQuery = false

	model.Parent = parent
	return model
end

-- Returns the plot models in order (index = PlotId).
function PlotBuilder.build(world: Instance): { Model }
	local folder = Parts.folder(world, "Plots")
	local plots = {}
	for i = 1, WorldConfig.Plot.Count do
		plots[i] = buildPlot(folder, i)
	end
	return plots
end

return PlotBuilder
