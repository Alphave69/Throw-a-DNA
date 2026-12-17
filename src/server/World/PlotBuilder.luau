--!strict
-- Six open, fenced labs in one row along the back of the hub. Entrance faces +Z.
-- Each lab: grass checker floor, toy fence, gate with owner sign (avatar, name, income),
-- personal pull-up bar, personal DNA shop kiosk, capacity panel on the fence, science decor.
-- The middle stays empty: mutants will roam there (Phase 2).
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
	local total = p.Count * p.Size + (p.Count - 1) * p.Gap
	return -total / 2 + p.Size / 2 + (index - 1) * (p.Size + p.Gap)
end

-- Owner sign: avatar on the left, name and income on the right. PlotService fills it.
local function ownerSign(parent: Instance, cf: CFrame, accent: Color3): Part
	local board = Parts.part(parent, "OwnerSign", Vector3.new(30, 11, 1.5), cf, hex(C.Board), Enum.Material.SmoothPlastic)
	Parts.part(parent, "OwnerSignBorder", Vector3.new(31.6, 12.6, 1.1), cf * CFrame.new(0, 0, 0.5), accent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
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
		stroke.Thickness = 5
		stroke.Parent = t
		t.Parent = gui
	end
	gui.Parent = board
	return board
end

local function pullUpBar(model: Model, base: CFrame, accent: Color3, plotId: number)
	local metal, dark = hex("#C9D3E0"), hex("#4A4E5A")
	local pad = Parts.part(model, "PullUpBase", Vector3.new(20, 1, 10), base * CFrame.new(0, 0.5, 0), accent)
	for _, x in { -8, 8 } do
		Parts.part(model, "PullUpPost", Vector3.new(2.4, 18, 2.4), base * CFrame.new(x, 10, 0), dark)
		Parts.part(model, "PullUpCap", Vector3.new(3.4, 2, 3.4), base * CFrame.new(x, 20, 0), accent)
	end
	Parts.part(model, "PullUpBar", Vector3.new(16, 1.4, 1.4), base * CFrame.new(0, 18.5, 0), metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	Parts.billboard(pad, string.format("PULL-UPS\n+%d STR", TrainingConfig.StrengthPerRep), Vector2.new(16, 6), 26)
	local pp = Parts.prompt(pad, "PullUpPrompt", "Pull Up", "Pull-up Bar", 14)
	pp:SetAttribute("PlotId", plotId)
end

local function shopKiosk(model: Model, base: CFrame, accent: Color3, plotId: number)
	local white, wood = hex(C.White), hex(C.Wood)
	-- base faces +Z (toward the common area); local -Z is the customer side.
	local counter = Parts.part(model, "ShopCounter", Vector3.new(16, 5, 5), base * CFrame.new(0, 2.5, -3), wood)
	Parts.part(model, "ShopCounterTop", Vector3.new(17, 1, 6), base * CFrame.new(0, 5.5, -3), accent)
	Parts.part(model, "ShopBack", Vector3.new(16, 15, 1.5), base * CFrame.new(0, 7.5, 5), hex("#E8F6FF"))
	for _, x in { -7.5, 7.5 } do
		Parts.part(model, "ShopPost", Vector3.new(1.5, 15, 1.5), base * CFrame.new(x, 7.5, -5), wood)
	end
	Props.Awning(model, base * CFrame.new(0, 15.6, 0), 18, 12, accent, white)
	Parts.sign(model, "ShopSign", Vector3.new(18, 5, 1.2), base * CFrame.new(0, 19.5, -6), "DNA SHOP", hex("#2ECC71"))
	-- Coloured flasks on the counter.
	for i, liquid in { "#FF4F6D", "#3FA9FF", "#FFE135" } do
		Props.TestTube(model, base * CFrame.new(-5 + (i - 1) * 5, 6, -3), 0.35, hex(liquid))
	end
	local pp = Parts.prompt(counter, "ShopPrompt", "Open", "DNA Shop", 14)
	pp:SetAttribute("PlotId", plotId)
end

local function buildPlot(parent: Instance, index: number): Model
	local p = WorldConfig.Plot
	local cx, cz, half = PlotBuilder.centerX(index), p.CenterZ, p.Size / 2
	local accent = hex(WorldConfig.PlotColors[index])
	local wood, woodDark = hex(C.Wood), hex(C.WoodDark)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model:SetAttribute("PlotId", index)

	-- Floor, 1 stud above the hub grass.
	Parts.checker(model, cx - half, cz - half, cx + half, cz + half, 1, p.CheckerTile, p.CheckerTile, hex(C.LabGrassA), hex(C.LabGrassB))

	-- Fence: back and sides closed, front split by the entrance.
	local y = 1
	local front, back = cz + half, cz - half
	local gate = p.EntranceWidth / 2
	Props.Fence(model, Vector3.new(cx - half, y, back), Vector3.new(cx + half, y, back), p.FenceHeight, wood, woodDark)
	Props.Fence(model, Vector3.new(cx - half, y, back), Vector3.new(cx - half, y, front), p.FenceHeight, wood, woodDark)
	Props.Fence(model, Vector3.new(cx + half, y, back), Vector3.new(cx + half, y, front), p.FenceHeight, wood, woodDark)
	Props.Fence(model, Vector3.new(cx - half, y, front), Vector3.new(cx - gate, y, front), p.FenceHeight, wood, woodDark)
	Props.Fence(model, Vector3.new(cx + gate, y, front), Vector3.new(cx + half, y, front), p.FenceHeight, wood, woodDark)

	-- Gate with the owner sign facing the common area.
	for _, side in { -1, 1 } do
		Parts.part(model, "GatePost", Vector3.new(3, 22, 3), CFrame.new(cx + side * (gate + 1.5), y + 11, front), accent)
	end
	Parts.part(model, "GateBeam", Vector3.new(p.EntranceWidth + 6, 3, 3), CFrame.new(cx, y + 23.5, front), accent)
	ownerSign(model, CFrame.new(cx, y + 31, front + 1) * FACE_PLUS_Z, accent)

	-- Capacity panel on the front fence (upgrades arrive with the Phase 2 lab system).
	Parts.sign(model, "CapacityPanel", Vector3.new(20, 8, 1), CFrame.new(cx + half - 13, y + 7, front + 1.6) * FACE_PLUS_Z, string.format("CAPACITY %d\nUPGRADE SOON", EconomyConfig.PlotCapacity), hex("#3B4A8C"))

	-- Personal training and shop, just inside the front fence.
	pullUpBar(model, CFrame.new(cx + 24, y, front - 14), accent, index)
	shopKiosk(model, CFrame.new(cx - 24, y, front - 14) * FACE_PLUS_Z, accent, index)

	-- Science corner along the back fence.
	Props.TestTube(model, CFrame.new(cx - 32, y, back + 8), 1, hex("#5BD95B"))
	Props.TestTube(model, CFrame.new(cx - 25, y, back + 6), 0.8, hex("#FF7AB8"))
	Props.Flask(model, CFrame.new(cx + 22, y, back + 7), 1, hex("#3FA9FF"))
	Props.Generator(model, CFrame.new(cx + 31, y, back + 9), 1, accent)

	local spawnPoint = Parts.part(model, "SpawnPoint", Vector3.new(6, 0.2, 6), CFrame.new(cx, y + 0.3, front - 8), accent)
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
