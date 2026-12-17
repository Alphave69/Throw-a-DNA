--!strict
-- Builds a mutant model. Mutants listed in CreatureConfig get their hand-made model
-- (Baby Slime); the rest keep a big cartoon placeholder per archetype.
-- Size = scale, mutation = colour. No per-combination models.
-- Roblox-only (uses Instances), so it is not covered by the Lune tests; the layout maths
-- lives in CreatureAnim (tested).
local MutantConfig = require(script.Parent.Config.MutantConfig)
local SizeConfig = require(script.Parent.Config.SizeConfig)
local MutationConfig = require(script.Parent.Config.MutationConfig)
local CreatureConfig = require(script.Parent.Config.CreatureConfig)
local CreatureAnim = require(script.Parent.CreatureAnim)

local BASE_HEIGHT = 7 -- studs at Normal size, taller than a default character
local BLACK = Color3.new(0, 0, 0)

type PartSpec = { Shape: Enum.PartType, Size: Vector3, Pos: Vector3, Rot: Vector3?, Body: boolean? }

local function ball(d: number, pos: Vector3): PartSpec
	return { Shape = Enum.PartType.Ball, Size = Vector3.one * d, Pos = pos, Body = true }
end
local function block(size: Vector3, pos: Vector3, rot: Vector3?): PartSpec
	return { Shape = Enum.PartType.Block, Size = size, Pos = pos, Rot = rot, Body = true }
end

-- Body parts per archetype, y = 0 is the ground. Front faces -Z.
local SHAPES: { [string]: { PartSpec } } = {
	Blob = { ball(6, Vector3.new(0, 3, 0)) },
	Hopper = { ball(5, Vector3.new(0, 4, 0)), block(Vector3.new(1.5, 2, 4), Vector3.new(-1.5, 1, -0.5)), block(Vector3.new(1.5, 2, 4), Vector3.new(1.5, 1, -0.5)) },
	Crawler = { block(Vector3.new(7, 3, 5), Vector3.new(0, 2.5, 0)), block(Vector3.new(1, 1.5, 1), Vector3.new(-3, 0.75, -2)), block(Vector3.new(1, 1.5, 1), Vector3.new(3, 0.75, -2)), block(Vector3.new(1, 1.5, 1), Vector3.new(-3, 0.75, 2)), block(Vector3.new(1, 1.5, 1), Vector3.new(3, 0.75, 2)) },
	Flapper = { ball(5, Vector3.new(0, 4, 0)), block(Vector3.new(5, 0.6, 3), Vector3.new(-4.5, 5, 0), Vector3.new(0, 0, 25)), block(Vector3.new(5, 0.6, 3), Vector3.new(4.5, 5, 0), Vector3.new(0, 0, -25)) },
	Stomper = { block(Vector3.new(6, 4.5, 5), Vector3.new(0, 4.25, 0)), block(Vector3.new(2, 2, 2), Vector3.new(-1.7, 1, 0)), block(Vector3.new(2, 2, 2), Vector3.new(1.7, 1, 0)) },
	Spiker = { ball(5.5, Vector3.new(0, 2.75, 0)), block(Vector3.new(1, 3, 1), Vector3.new(0, 6, 0), Vector3.new(0, 0, 0)), block(Vector3.new(1, 3, 1), Vector3.new(-2.5, 5, 0), Vector3.new(0, 0, 40)), block(Vector3.new(1, 3, 1), Vector3.new(2.5, 5, 0), Vector3.new(0, 0, -40)) },
	Serpent = { ball(4, Vector3.new(0, 5, -1)), ball(3.5, Vector3.new(0, 2.5, 1.5)), ball(3, Vector3.new(0, 1.5, 4)), ball(2.2, Vector3.new(0, 1.1, 6)) },
	Titan = { block(Vector3.new(5, 5, 3.5), Vector3.new(0, 4.5, 0)), ball(3.5, Vector3.new(0, 8.5, 0)), block(Vector3.new(1.6, 5, 1.6), Vector3.new(-3.4, 4.5, 0)), block(Vector3.new(1.6, 5, 1.6), Vector3.new(3.4, 4.5, 0)), block(Vector3.new(1.6, 2, 1.6), Vector3.new(-1.3, 1, 0)), block(Vector3.new(1.6, 2, 1.6), Vector3.new(1.3, 1, 0)) },
}

-- Where the eyes go (centre between the eyes) per archetype.
local EYES: { [string]: Vector3 } = {
	Blob = Vector3.new(0, 4, -2.6),
	Hopper = Vector3.new(0, 5, -2.2),
	Crawler = Vector3.new(0, 3, -2.6),
	Flapper = Vector3.new(0, 5, -2.2),
	Stomper = Vector3.new(0, 5.2, -2.6),
	Spiker = Vector3.new(0, 3.5, -2.4),
	Serpent = Vector3.new(0, 5.6, -2.8),
	Titan = Vector3.new(0, 9, -1.5),
}

local MutantVisuals = {}

-- ===== Baby Slime ==========================================================================
-- Every piece is a smooth ellipsoid (Part + SpecialMesh Sphere): no blocks, no visible seams.
-- Parts carry attributes for SlimeRig: Role (Body/Eye/Iris/Shine/Arc/Brow/Horn/Dna/Bubble/Gloss)
-- and Side (-1/1 for paired parts). Only the body and horns are see-through; everything inside
-- the body is opaque, so no transparent part is ever sorted against another inside it.

type Look = { Material: Enum.Material?, Transparency: number?, Shadow: boolean?, Role: string, Side: number? }

local function ellipsoid(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, look: Look): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = look.Material or Enum.Material.SmoothPlastic
	p.Transparency = look.Transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = look.Shadow == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p:SetAttribute("Role", look.Role)
	if look.Side then
		p:SetAttribute("Side", look.Side)
	end
	p.Parent = model
	return p
end

local function v3(t: { number }, k: number): Vector3
	return Vector3.new(t[1], t[2], t[3]) * k
end

-- Thin ellipsoid from a to b (DNA strands and rungs).
local function segment(model: Model, name: string, a: Vector3, b: Vector3, thickness: number, color: Color3)
	local mid = (a + b) / 2
	ellipsoid(model, name, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt(mid, b), color, { Material = Enum.Material.Neon, Role = "Dna" })
end

local function buildSlime(m: any, name: string, k: number, bodyColor: Color3?, silhouette: boolean?, withLight: boolean): Model
	local C = m.Colors
	local hex = Color3.fromHex
	local body = bodyColor or hex(C.Body)
	local glow = if bodyColor then bodyColor:Lerp(Color3.new(1, 1, 1), 0.35) else hex(C.Glow)
	local ax = CreatureAnim.axes(m.Body, k)
	local model = Instance.new("Model")
	model.Name = name

	-- Body.
	local B = m.Body
	local bodyPart = ellipsoid(model, "Body", Vector3.new(ax.A, ax.B, ax.C) * 2, CFrame.new(0, ax.CY, 0), if silhouette then BLACK else body, {
		Material = (Enum.Material :: any)[B.Material],
		Transparency = if silhouette then 0 else B.Transparency,
		Shadow = true,
		Role = "Body",
	})
	bodyPart.Reflectance = if silhouette then 0 else B.Reflectance
	bodyPart:SetAttribute("Tint", true)

	-- Horns: tilted outward, base sunk into the top of the body.
	local H = m.Horn
	for _, side in { -1, 1 } do
		local x = side * H.X * k
		local base = Vector3.new(x, CreatureAnim.topY(ax, x, 0), 0)
		local cf = CFrame.new(base) * CFrame.Angles(0, 0, -side * math.rad(H.Tilt)) * CFrame.new(0, (H.Size[2] / 2 - H.Embed) * k, 0)
		local horn = ellipsoid(model, "Horn", v3(H.Size, k), cf, if silhouette then BLACK else glow, {
			Transparency = if silhouette then 0 else B.Transparency * 0.5,
			Shadow = true,
			Role = "Horn",
			Side = side,
		})
		horn:SetAttribute("Base", base)
		horn:SetAttribute("Tint", true)
	end

	model:SetAttribute("Height", CreatureAnim.height(m, k))
	model:SetAttribute("Scale", k)
	model:SetAttribute("Rig", "Slime")
	-- Pivot on the ground under the body. No PrimaryPart: it would move the pivot to the
	-- body centre, and PivotTo/GetPivot (and SlimeRig) would place the face too low.
	model.WorldPivot = CFrame.identity
	if silhouette then
		return model
	end

	local white, iris = hex(C.White), hex(C.Iris)

	-- Eyes: white, dark iris, two highlights; happy "^" arcs (hidden) on the closed eye.
	local E = m.Eye
	local sd, id = E.Size[3] / 2 * k, E.Iris[3] / 2 * k
	for _, side in { -1, 1 } do
		local x, y = side * E.X * k, E.Y * k
		local eye = CFrame.new(x, y, CreatureAnim.frontZ(ax, x, y) + E.Embed * k) * CFrame.Angles(0, -side * math.rad(E.Yaw), 0)
		ellipsoid(model, "Eye", v3(E.Size, k), eye, white, { Role = "Eye", Side = side })
		local irisCf = eye * CFrame.new(-side * E.IrisInset * k, 0, -(sd - id * 0.3))
		ellipsoid(model, "Iris", v3(E.Iris, k), irisCf, iris, { Role = "Iris", Side = side })
		-- Highlights on the iris front: a big one upper-right and a small one lower-left (viewer side).
		local ia, ib = E.Iris[1] / 2 * k, E.Iris[2] / 2 * k
		for _, sh in { { m.Shine.Big, -0.44, 0.45 }, { m.Shine.Small, 0.4, -0.42 } } do
			local d, sx, sy = sh[1] * k, sh[2] * ia, sh[3] * ib
			local front = id * math.sqrt(math.max(0, 1 - (sx / ia) ^ 2 - (sy / ib) ^ 2))
			ellipsoid(model, "Shine", Vector3.new(d, d, d * 0.5), irisCf * CFrame.new(sx, sy, -front), white, { Material = Enum.Material.Neon, Role = "Shine", Side = side })
		end
		local A = m.HappyArc
		for _, half in { -1, 1 } do
			local ax2 = x + half * A.Length * 0.38 * k
			local cf = CFrame.new(ax2, y, CreatureAnim.frontZ(ax, ax2, y) - A.Thickness * 0.2 * k)
				* CFrame.Angles(0, -side * math.rad(E.Yaw), half * -math.rad(A.Angle))
			local arc = ellipsoid(model, "HappyArc", Vector3.new(A.Length, A.Thickness, A.Thickness) * k, cf, iris, { Role = "Arc", Side = side })
			arc.Transparency = 1
		end
	end

	-- Brows above the eyes, resting on the body surface.
	local W = m.Brow
	for _, side in { -1, 1 } do
		local x, y = side * W.X * k, (E.Y + E.Size[2] / 2 + W.Gap) * k
		-- Lies along the surface: its front (-Z) points along the body normal there.
		local z = CreatureAnim.frontZ(ax, x, y)
		local n = Vector3.new(x / ax.A ^ 2, (y - ax.CY) / ax.B ^ 2, z / ax.C ^ 2).Unit
		local p = Vector3.new(x, y, z) - n * W.Embed * k
		local cf = CFrame.lookAt(p, p + n)
		ellipsoid(model, "Brow", v3(W.Size, k), cf, hex(C.Brow), { Role = "Brow", Side = side })
	end

	-- Glowing DNA helix inside the belly: two strands of balls joined by thin segments, rungs between.
	local D = m.Dna
	local centre = v3(D.Center, k)
	model:SetAttribute("DnaCenter", centre)
	local core = hex(C.Core)
	local prev: { Vector3 }? = nil
	for i = 0, D.Levels - 1 do
		local yy = (-D.Height / 2 + D.Height * i / (D.Levels - 1)) * k
		local phi = i * math.pi / (D.Levels - 1) * 1.5
		local pts = {}
		for strand = 0, 1 do
			local a = phi + strand * math.pi
			local p = centre + Vector3.new(math.cos(a) * D.Radius * k, yy, math.sin(a) * D.Radius * k)
			pts[strand + 1] = p
			ellipsoid(model, "DnaBall", Vector3.one * D.Ball * k, CFrame.new(p), core, { Material = Enum.Material.Neon, Role = "Dna" })
		end
		segment(model, "DnaRung", pts[1], pts[2], D.Rung * k, glow)
		if prev then
			segment(model, "DnaStrand", prev[1], pts[1], D.Rung * 1.2 * k, core)
			segment(model, "DnaStrand", prev[2], pts[2], D.Rung * 1.2 * k, core)
		end
		prev = pts
	end

	-- Small opaque bubbles inside the jelly.
	for _, b in m.Bubbles do
		ellipsoid(model, "Bubble", Vector3.one * b[4] * k, CFrame.new(b[1] * k, b[2] * k, b[3] * k), hex(C.Bubble), { Role = "Bubble" })
	end

	-- Glossy highlights on the upper-left of the body, lying on the surface.
	local G = m.Gloss
	for i, size in { G.Size, G.SmallSize } do
		local d = if i == 1 then G.Dir else { G.Dir[1] - 0.22, G.Dir[2] - 0.2, G.Dir[3] }
		local px, py, pz, nx, ny, nz = CreatureAnim.surfaceAlong(ax, d[1], d[2], d[3])
		local p, n = Vector3.new(px, py, pz), Vector3.new(nx, ny, nz)
		ellipsoid(model, "Gloss", v3(size, k), CFrame.lookAt(p, p + n), white, { Transparency = G.Transparency, Role = "Gloss" })
	end

	if withLight then
		local light = Instance.new("PointLight")
		light.Color = glow
		light.Brightness = m.Light.Brightness
		light.Range = m.Light.Range * k
		light.Shadows = false
		light.Parent = bodyPart
	end
	return model
end

-- Overall height in studs of a mutant at a size tier (before building it).
function MutantVisuals.height(mutantId: string, sizeId: string): number
	local scale = (SizeConfig.ById[sizeId] or SizeConfig.List[1]).Scale
	local key = CreatureConfig.ByMutantId[mutantId]
	if key then
		return CreatureAnim.height(CreatureConfig.Models[key], scale)
	end
	return BASE_HEIGHT * scale
end

-- Species colour: stable per mutant id, bright and saturated.
function MutantVisuals.speciesColor(biomeIndex: number, slot: number): Color3
	return Color3.fromHSV((biomeIndex * 0.137 + slot * 0.113) % 1, 0.65, 1)
end

-- `noLight` skips the creature's PointLight (for many mutants on screen at once).
function MutantVisuals.build(mutantId: string, sizeId: string, mutationId: string, silhouette: boolean?, noLight: boolean?): Model
	local def = assert(MutantConfig.ById[mutantId], "unknown mutant " .. mutantId)
	local size = SizeConfig.ById[sizeId] or SizeConfig.List[1]
	local mutation = MutationConfig.ById[mutationId] or MutationConfig.List[1]

	local key = CreatureConfig.ByMutantId[mutantId]
	if key then
		local tint = if mutation.Color then Color3.fromHex(mutation.Color) else nil
		local model = buildSlime(CreatureConfig.Models[key], def.Name, size.Scale, tint, silhouette, not noLight)
		model:SetAttribute("Rainbow", mutation.Id == "Rainbow" and not silhouette)
		model:SetAttribute("Model", key)
		return model
	end

	local color = if mutation.Color then Color3.fromHex(mutation.Color) else MutantVisuals.speciesColor(def.BiomeIndex, def.Slot)
	local material = (Enum.Material :: any)[mutation.Material] :: Enum.Material

	local model = Instance.new("Model")
	model.Name = def.Name

	local function add(spec: PartSpec, partColor: Color3, partMaterial: Enum.Material): Part
		local p = Instance.new("Part")
		p.Shape = spec.Shape
		p.Size = spec.Size
		local rot = spec.Rot or Vector3.zero
		p.CFrame = CFrame.new(spec.Pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		p.Color = partColor
		p.Material = partMaterial
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end

	for _, spec in SHAPES[def.Archetype] do
		local p = add(spec, if silhouette then BLACK else color, if silhouette then Enum.Material.SmoothPlastic else material)
		p:SetAttribute("Tint", true)
	end
	model.WorldPivot = CFrame.identity -- pivot on the ground, so PivotTo(groundPoint) works at any scale

	if not silhouette then
		local eye = EYES[def.Archetype]
		for _, side in { -1, 1 } do
			local white = add(ball(1.6, eye + Vector3.new(side * 0.9, 0, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			white.Name = "Eye"
			local pupil = add(ball(0.8, eye + Vector3.new(side * 0.9, 0, -0.55)), BLACK, Enum.Material.SmoothPlastic)
			pupil.Name = "Pupil"
		end
	end

	-- Thick black cartoon outline.
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = if silhouette then Color3.new(1, 1, 1) else BLACK
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model

	local height = BASE_HEIGHT * size.Scale
	model:ScaleTo(size.Scale)
	model:SetAttribute("Height", height)
	model:SetAttribute("Rainbow", mutation.Id == "Rainbow" and not silhouette)
	return model
end

return MutantVisuals
