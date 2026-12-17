--!strict
-- Low-level building helpers for the world generator: parts, studded blocks,
-- boxes from corners, checker floors, text signs and prompts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local Parts = {}

local NO_STUDS: { [Enum.Material]: boolean } = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
}

function Parts.hex(c: string): Color3
	return Color3.fromHex(c)
end

function Parts.folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Anchored part. Blocks get classic studs on top (one surface setting, not one part per stud).
function Parts.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.Shape = shape or Enum.PartType.Block
	if WorldConfig.UseStuds and p.Shape == Enum.PartType.Block and not NO_STUDS[p.Material] then
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
	else
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.Parent = parent
	return p
end

-- Axis-aligned block between two corners.
function Parts.box(parent: Instance, name: string, a: Vector3, b: Vector3, color: Color3, material: Enum.Material?): Part
	local lo, hi = a:Min(b), a:Max(b)
	return Parts.part(parent, name, hi - lo, CFrame.new((lo + hi) / 2), color, material)
end

-- Vertical cylinder (Roblox cylinders run along X, so rotate onto Y).
function Parts.cylinder(parent: Instance, name: string, height: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return Parts.part(parent, name, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

-- Checker floor: the base part has colour A; colour-B tiles sit on half the cells
-- (0.2 studs proud), so a checker costs half a part per cell.
function Parts.checker(parent: Instance, x0: number, z0: number, x1: number, z1: number, topY: number, tileX: number, tileZ: number, colorA: Color3, colorB: Color3)
	Parts.box(parent, "Floor", Vector3.new(x0, topY - 4, z0), Vector3.new(x1, topY, z1), colorA)
	local i = 0
	for x = x0, x1 - 0.01, tileX do
		local j = 0
		for z = z0, z1 - 0.01, tileZ do
			if (i + j) % 2 == 0 then
				local tile = Parts.box(parent, "Tile", Vector3.new(x, topY, z), Vector3.new(math.min(x + tileX, x1), topY + 0.2, math.min(z + tileZ, z1)), colorB)
				tile.CanQuery = false
			end
			j += 1
		end
		i += 1
	end
end

-- Pixel grass: base slab in `base`, then ~fill of the tile-sized cells get one of `shades`
-- (0.15 proud). Deterministic for a given rng.
function Parts.pixelFloor(parent: Instance, x0: number, z0: number, x1: number, z1: number, topY: number, tile: number, base: Color3, shades: { Color3 }, fill: number, rng: Random)
	Parts.box(parent, "Floor", Vector3.new(x0, topY - 4, z0), Vector3.new(x1, topY, z1), base)
	for x = x0, x1 - 0.01, tile do
		for z = z0, z1 - 0.01, tile do
			if rng:NextNumber() < fill then
				local shade = shades[rng:NextInteger(1, #shades)]
				local px = Parts.box(parent, "Pixel", Vector3.new(x, topY, z), Vector3.new(math.min(x + tile, x1), topY + 0.15, math.min(z + tile, z1)), shade)
				px.CanQuery = false
			end
		end
	end
end

-- Big round studs (real cylinders) on top of an XZ rectangle at height topY.
function Parts.bigStuds(parent: Instance, x0: number, z0: number, x1: number, z1: number, topY: number, color: Color3)
	local st = WorldConfig.BigStuds
	local cols = math.max(1, math.floor((x1 - x0) / st.Spacing))
	local rows = math.max(1, math.floor((z1 - z0) / st.Spacing))
	local dx, dz = (x1 - x0) / cols, (z1 - z0) / rows
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			local cf = CFrame.new(x0 + dx * (i + 0.5), topY + st.Height / 2, z0 + dz * (j + 0.5))
			local stud = Parts.cylinder(parent, "Stud", st.Height, st.Diameter, cf, color)
			stud.CanCollide = false
			stud.CanQuery = false
		end
	end
end

-- Dirt block from `bottom` up to `top`, with a grass cap above `top`, over the XZ rectangle.
function Parts.wall(parent: Instance, x0: number, z0: number, x1: number, z1: number, bottom: number, top: number, dirt: Color3, grass: Color3)
	local cap = WorldConfig.Walls.CapHeight
	Parts.box(parent, "Dirt", Vector3.new(x0, bottom, z0), Vector3.new(x1, top, z1), dirt)
	Parts.box(parent, "GrassCap", Vector3.new(x0, top, z0), Vector3.new(x1, top + cap, z1), grass)
end

-- Blocky grass hanging over the top edge of a wall face. `from`/`to` run along the
-- top edge (y = top of the cap); `out` is the face normal (points away from the wall).
function Parts.drips(parent: Instance, from: Vector3, to: Vector3, out: Vector3, grass: Color3, rng: Random, scale: number?)
	local k = scale or 1
	local length = (to - from).Magnitude
	local dir = (to - from).Unit
	local along = 0
	while along < length - 4 * k do
		local w = rng:NextNumber(5, 9) * k
		local h = rng:NextNumber(3, 9) * k
		local centre = from + dir * (along + w / 2) + out * 0.6 * k - Vector3.new(0, h / 2, 0)
		local size = if math.abs(dir.X) > 0.5 then Vector3.new(w, h, 1.4 * k) else Vector3.new(1.4 * k, h, w)
		local p = Parts.part(parent, "GrassDrip", size, CFrame.new(centre), grass)
		p.CanCollide = false
		along += w + rng:NextNumber(3, 10) * k
	end
end

-- Big outlined text on one face of a part.
function Parts.label(target: BasePart, text: string, textColor: Color3?, face: Enum.NormalId?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = textColor or Color3.new(1, 1, 1)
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
	return t
end

-- Sign board with a darker border plate behind it. cf faces the board's front (-Z) toward the reader.
function Parts.sign(parent: Instance, name: string, size: Vector3, cf: CFrame, text: string, bg: Color3, textColor: Color3?): Part
	local border = math.min(1.6, math.min(size.X, size.Y) * 0.2)
	Parts.part(parent, name .. "Border", size + Vector3.new(border, border, -size.Z * 0.3), cf * CFrame.new(0, 0, size.Z * 0.35), bg:Lerp(Color3.new(0, 0, 0), 0.45))
	local board = Parts.part(parent, name, size, cf, bg, Enum.Material.SmoothPlastic)
	board.TopSurface = Enum.SurfaceType.Smooth
	Parts.label(board, text, textColor)
	return board
end

-- Floating text above a part.
function Parts.billboard(target: BasePart, text: string, size: Vector2, offsetY: number, color: Color3?)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size.X, size.Y)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 250
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Parent = t
	t.Parent = bb
	bb.Parent = target
end

function Parts.prompt(parent: Instance, name: string, action: string, objectText: string, distance: number): ProximityPrompt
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

return Parts
