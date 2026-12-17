--!strict
-- Low-level building helpers for the world generator: parts, studded blocks,
-- boxes from corners, checker floors, text signs and prompts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local Parts = {}

function Parts.hex(c: string): Color3
	return Color3.fromHex(c)
end

function Parts.folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Anchored smooth part. Studs are opt-in per part (Parts.studs) unless WorldConfig.UseStuds.
function Parts.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Plastic -- matte: SmoothPlastic reads as glossy toy plastic
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if WorldConfig.UseStuds and p.Shape == Enum.PartType.Block then
		p.TopSurface = Enum.SurfaceType.Studs
	end
	p.Parent = parent
	return p
end

-- Classic toy studs on a block's top face (a surface setting, not extra parts).
function Parts.studs(p: Part): Part
	p.TopSurface = Enum.SurfaceType.Studs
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
-- `bottom` (default topY - 4) lets a raised layer sit ON a floor instead of sinking into it,
-- so its side faces never share a plane with the floor's side faces.
function Parts.checker(parent: Instance, x0: number, z0: number, x1: number, z1: number, topY: number, tileX: number, tileZ: number, colorA: Color3, colorB: Color3, bottom: number?)
	Parts.box(parent, "Floor", Vector3.new(x0, bottom or (topY - 4), z0), Vector3.new(x1, topY, z1), colorA)
	local i = 0
	for x = x0, x1 - 0.01, tileX do
		local j = 0
		for z = z0, z1 - 0.01, tileZ do
			if (i + j) % 2 == 0 then
				local tile = Parts.box(parent, "Tile", Vector3.new(x, topY, z), Vector3.new(math.min(x + tileX, x1), topY + 0.2, math.min(z + tileZ, z1)), colorB)
				tile.CanQuery = false
				tile.CastShadow = false -- 0.2-stud relief: shadow would only add speckle
			end
			j += 1
		end
		i += 1
	end
end

-- Pixel grass: base slab in `base`, then ~fill of the tile-sized cells get one of `shades`
-- (0.15 proud, so no face is shared with the slab top). Deterministic for a given rng.
function Parts.pixelFloor(parent: Instance, x0: number, z0: number, x1: number, z1: number, topY: number, tile: number, base: Color3, shades: { Color3 }, fill: number, rng: Random)
	Parts.box(parent, "Floor", Vector3.new(x0, topY - 4, z0), Vector3.new(x1, topY, z1), base)
	for x = x0, x1 - 0.01, tile do
		for z = z0, z1 - 0.01, tile do
			if rng:NextNumber() < fill then
				local shade = shades[rng:NextInteger(1, #shades)]
				-- Inset 0.02 per side: pixel faces never line up with the slab's or props' faces.
				local px = Parts.box(parent, "Pixel", Vector3.new(x + 0.02, topY, z + 0.02), Vector3.new(math.min(x + tile, x1) - 0.02, topY + 0.15, math.min(z + tile, z1) - 0.02), shade)
				px.CanQuery = false
				px.CastShadow = false
			end
		end
	end
end

-- Dirt from `bottom` to `top` in soft horizontal strata, with a grass cap above `top`.
-- Strata touch each other only through hidden inner faces.
function Parts.wall(parent: Instance, x0: number, z0: number, x1: number, z1: number, bottom: number, top: number, dirt: Color3, grass: Color3)
	local w = WorldConfig.Walls
	local band = dirt:Lerp(Color3.new(0, 0, 0), w.DirtBandShade)
	local y, i = top, 0
	while y > bottom do
		local y0 = math.max(bottom, y - w.DirtBand)
		if y0 - bottom < 1 then
			y0 = bottom -- no sliver at the bottom
		end
		Parts.box(parent, "Dirt", Vector3.new(x0, y0, z0), Vector3.new(x1, y, z1), if i % 2 == 0 then dirt else band)
		y, i = y0, i + 1
	end
	Parts.box(parent, "GrassCap", Vector3.new(x0, top, z0), Vector3.new(x1, top + w.CapHeight, z1), grass)
end

-- Flat round pebbles on a vertical dirt face. `face` sits on the face plane, LookVector = outward
-- normal; pebbles fill width x height around it (face-local X/Y). Discs stand Proud of the face
-- and are embedded the rest of their thickness, so no pebble face lies on the wall's plane.
-- `skip(p)` drops pebbles whose centre is covered by something (panels, props).
function Parts.pebbles(parent: Instance, face: CFrame, width: number, height: number, dirt: Color3, rng: Random, skip: ((Vector3) -> boolean)?)
	local cfg = WorldConfig.Walls.Pebbles
	local dark, light = dirt:Lerp(Color3.new(0, 0, 0), cfg.Dark), dirt:Lerp(Color3.new(1, 1, 1), cfg.Light)
	local thick = cfg.Proud * 2
	for _ = 1, math.floor(width * height * cfg.PerArea) do
		local d = rng:NextNumber(cfg.Diameter[1], cfg.Diameter[2])
		local m = d / 2 + 0.1 -- whole disc on the face
		local x = rng:NextNumber(-width / 2 + m, width / 2 - m)
		local y = rng:NextNumber(-height / 2 + m, height / 2 - m)
		local cf = face * CFrame.new(x, y, -(cfg.Proud - thick / 2)) * CFrame.Angles(0, math.rad(90), 0) -- disc axis (X) along the normal
		if not (skip and skip(cf.Position)) then
			local p = Parts.part(parent, "Pebble", Vector3.new(thick, d, d), cf, if rng:NextNumber() < 0.7 then dark else light, nil, Enum.PartType.Cylinder)
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
		end
	end
end

-- Rounded grass lip along an exposed cap edge, from a to b (horizontal, at the cap's mid height).
-- Slightly fatter than the cap, so its top never shares the cap's top plane.
function Parts.lip(parent: Instance, a: Vector3, b: Vector3, grass: Color3)
	local d = WorldConfig.Walls.CapHeight * WorldConfig.Walls.LipScale
	local mid = (a + b) / 2
	local look = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0) -- cylinder axis (X) along a->b
	local lip = Parts.part(parent, "GrassLip", Vector3.new((b - a).Magnitude, d, d), look, grass, nil, Enum.PartType.Cylinder)
	lip.CanQuery = false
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
