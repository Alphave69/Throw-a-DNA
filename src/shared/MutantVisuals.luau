--!strict
-- Builds a mutant model. Mutants listed in CreatureConfig get their hand-made model
-- (Baby Slime, Sproutling); the rest keep a big cartoon placeholder per archetype.
-- Size = scale, mutation = colour. No per-combination models.
-- Roblox-only (uses Instances), so it is not covered by the Lune tests; the layout maths
-- lives in CreatureAnim (tested).
local MutantConfig = require(script.Parent.Config.MutantConfig)
local SizeConfig = require(script.Parent.Config.SizeConfig)
local MutationConfig = require(script.Parent.Config.MutationConfig)
local CreatureConfig = require(script.Parent.Config.CreatureConfig)
local CreatureAnim = require(script.Parent.CreatureAnim)
local CreatureMesh = require(script.Parent.CreatureMesh)
local SproutShape = require(script.Parent.SproutShape)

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
-- Body: one smooth drop-shaped mesh with grown-in horns (see bodyTemplate below). Face, DNA and
-- bubbles: smooth ellipsoids (Part + SpecialMesh Sphere). Parts carry attributes for SlimeRig:
-- Role (Body/Eye/Iris/Shine/Arc/Brow/Horn/Dna/Glow/Bubble) and Side (-1/1 for paired parts).
-- See-through: the body and the soft core glow only; everything else inside is opaque, so no
-- hard-edged transparent parts are sorted against each other.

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

-- ----- Body: one smooth drop mesh with grown-in horns ---------------------------------------
-- Sources, best first: an uploaded copy of the mesh (Body.MeshAssetId), the mesh built in the
-- game with EditableMesh, and if neither is allowed, an ellipsoid body with ellipsoid horns.
-- One template per model on this machine; every slime clones it (no rebuild per slime).

type BodyTemplate = { part: BasePart, size: Vector3, centre: Vector3, mode: string }
local templates: { [string]: BodyTemplate } = {}
local noMesh: { [string]: boolean } = {} -- every mesh source failed: use the ellipsoid body

-- MeshPart from mesh data (CreatureMesh / LeafMesh layout). Yields. Shared by all creatures.
local function editableMeshPart(data: any): BasePart
	local AssetService = game:GetService("AssetService")
	local em = AssetService:CreateEditableMesh()
	-- Vertices centred on the bounds: the MeshPart draws the mesh around its own origin, so a
	-- ground-based mesh would float half its height above the part (seen in Studio, 1.3.2 #1).
	local c = Vector3.new(data.Min[1] + data.Max[1], data.Min[2] + data.Max[2], data.Min[3] + data.Max[3]) / 2
	local ids, nids = {}, {}
	for i, v in data.Vertices do
		ids[i] = em:AddVertex(Vector3.new(v[1], v[2], v[3]) - c)
		local n = data.Normals[i]
		nids[i] = em:AddNormal(Vector3.new(n[1], n[2], n[3]))
	end
	for _, t in data.Triangles do
		local f = em:AddTriangle(ids[t[1]], ids[t[2]], ids[t[3]])
		em:SetFaceNormals(f, { nids[t[1]], nids[t[2]], nids[t[3]] })
	end
	return AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
end

local function meshFromEditable(m: any): (BasePart, Vector3, Vector3)
	local data = CreatureMesh.build(m.Body, 1)
	return editableMeshPart(data), Vector3.new(data.Min[1], data.Min[2], data.Min[3]), Vector3.new(data.Max[1], data.Max[2], data.Max[3])
end

local function meshFromAsset(m: any): (BasePart, Vector3, Vector3)
	local AssetService = game:GetService("AssetService")
	local data = CreatureMesh.build(m.Body, 1) -- bounds only: the asset is this same mesh
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(m.Body.MeshAssetId), { CollisionFidelity = Enum.CollisionFidelity.Box })
	return part, Vector3.new(data.Min[1], data.Min[2], data.Min[3]), Vector3.new(data.Max[1], data.Max[2], data.Max[3])
end

-- Yields the first time for each model (mesh creation), then returns the cached template.
local function bodyTemplate(key: string, m: any): BodyTemplate?
	if noMesh[key] then
		return nil
	end
	local cached = templates[key]
	if cached then
		return cached
	end
	type Source = { name: string, make: (any) -> (BasePart, Vector3, Vector3) }
	local sources: { Source } = {}
	if m.Body.MeshAssetId ~= "" then
		table.insert(sources, { name = "asset", make = meshFromAsset })
	end
	table.insert(sources, { name = "generated", make = meshFromEditable })
	for _, src in sources do
		local ok, part, mn, mx = pcall(src.make, m)
		if ok then
			local t: BodyTemplate = { part = part, size = (mx :: Vector3) - (mn :: Vector3), centre = ((mn :: Vector3) + (mx :: Vector3)) / 2, mode = src.name }
			templates[key] = t
			print(string.format("[Creature] %s body: %s mesh", m.Name, src.name))
			return t
		end
		warn(string.format("[Creature] %s body: %s mesh unavailable (%s)", m.Name, src.name, tostring(part)))
	end
	noMesh[key] = true
	warn(string.format("[Creature] %s body: ellipsoid fallback (no custom mesh allowed here)", m.Name))
	return nil
end

local function setupBody(p: BasePart, color: Color3, transparency: number, B: any)
	p.Name = "Body"
	p.Color = color
	p.Material = (Enum.Material :: any)[B.Material]
	p.Transparency = transparency
	p.Reflectance = B.Reflectance
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p:SetAttribute("Role", "Body")
	p:SetAttribute("Tint", true)
end

local function buildSlime(key: string, m: any, name: string, k: number, bodyColor: Color3?, silhouette: boolean?, withLight: boolean): Model
	local C = m.Colors
	local hex = Color3.fromHex
	local B = m.Body
	local body = if silhouette then BLACK else (bodyColor or hex(C.Body))
	local glow = if bodyColor then bodyColor:Lerp(Color3.new(1, 1, 1), 0.35) else hex(C.Glow)
	local transparency = if silhouette then 0 else B.Transparency
	local model = Instance.new("Model")
	model.Name = name

	-- Body.
	local template = bodyTemplate(key, m)
	local mode = if template then "Mesh" else "Ellipsoid"
	local surf = CreatureAnim.surface(m, k, mode == "Mesh")
	local bodyPart: BasePart
	if template then
		bodyPart = template.part:Clone()
		bodyPart.Size = template.size * k
		bodyPart.CFrame = CFrame.new(template.centre * k)
		setupBody(bodyPart, body, transparency, B)
		bodyPart.Parent = model
	else
		local ax = CreatureAnim.axes(B, k)
		bodyPart = ellipsoid(model, "Body", Vector3.new(ax.A, ax.B, ax.C) * 2, CFrame.new(0, ax.CY, 0), body, { Role = "Body" })
		setupBody(bodyPart, body, transparency, B)
		-- Ellipsoid horns, tilted outward, base sunk into the top of the body.
		local H = m.FallbackHorn
		for _, side in { -1, 1 } do
			local x = side * H.X * k
			local base = Vector3.new(x, CreatureAnim.topY(ax, x, 0), 0)
			local cf = CFrame.new(base) * CFrame.Angles(0, 0, -side * math.rad(H.Tilt)) * CFrame.new(0, (H.Size[2] / 2 - H.Embed) * k, 0)
			local horn = ellipsoid(model, "Horn", v3(H.Size, k), cf, body, { Transparency = transparency, Shadow = true, Role = "Horn", Side = side })
			horn:SetAttribute("Base", base)
			horn:SetAttribute("Tint", true)
		end
	end
	model:SetAttribute("BodyMode", mode)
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
	-- Orientation lying in the surface at (x, y): front (-Z) along the outward normal.
	local function onSurface(x: number, y: number, depth: number): CFrame
		local z = surf.frontZ(x, y)
		local nx, ny, nz = surf.normal(x, y)
		local n = Vector3.new(nx, ny, nz)
		local p = Vector3.new(x, y, z) - n * depth
		return CFrame.lookAt(p, p + n)
	end

	-- Eyes: set into the face (only a soft bulge shows), dark iris, flat light reflections,
	-- happy "^" arcs (hidden) on the closed eye.
	local E = m.Eye
	local sd, id = E.Size[3] / 2 * k, E.Iris[3] / 2 * k
	for _, side in { -1, 1 } do
		local x, y = side * E.X * k, E.Y * k
		local eye = onSurface(x, y, E.Embed * k)
		ellipsoid(model, "Eye", v3(E.Size, k), eye, white, { Role = "Eye", Side = side })
		local irisCf = eye * CFrame.new(-side * E.IrisInset * k, 0, -(sd - id * 0.6))
		ellipsoid(model, "Iris", v3(E.Iris, k), irisCf, iris, { Role = "Iris", Side = side })
		-- Reflections: thin discs lying on the iris front, big upper-right, small lower-left (viewer side).
		local ia, ib = E.Iris[1] / 2 * k, E.Iris[2] / 2 * k
		for _, sh in { { m.Shine.Big, -0.42, 0.42 }, { m.Shine.Small, 0.4, -0.4 } } do
			local d, sx, sy = sh[1] * k, sh[2] * ia, sh[3] * ib
			local front = id * math.sqrt(math.max(0, 1 - (sx / ia) ^ 2 - (sy / ib) ^ 2))
			local t = m.Shine.Depth * k
			ellipsoid(model, "Shine", Vector3.new(d, d, t), irisCf * CFrame.new(sx, sy, -front + t * 0.3), white, { Material = Enum.Material.Neon, Role = "Shine", Side = side })
		end
		local A = m.HappyArc
		for _, half in { -1, 1 } do
			local hx = x + half * A.Length * 0.38 * k
			local cf = onSurface(hx, y, -A.Thickness * 0.2 * k) * CFrame.Angles(0, 0, half * -math.rad(A.Angle))
			local arc = ellipsoid(model, "HappyArc", Vector3.new(A.Length, A.Thickness, A.Thickness) * k, cf, iris, { Role = "Arc", Side = side })
			arc.Transparency = 1
		end
	end

	-- Brows above the eyes, lying flat on the body surface.
	local W = m.Brow
	for _, side in { -1, 1 } do
		local x, y = side * W.X * k, (E.Y + E.Size[2] / 2 + W.Gap) * k
		ellipsoid(model, "Brow", v3(W.Size, k), onSurface(x, y, W.Embed * k), hex(C.Brow), { Role = "Brow", Side = side })
	end

	-- Glowing DNA helix in the middle of the body: two strands of balls joined by thin
	-- segments, rungs between, wrapped in a soft glow.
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
	local G = m.CoreGlow
	local halo = ellipsoid(model, "CoreGlow", v3(G.Size, k), CFrame.new(centre), glow, { Material = Enum.Material.Neon, Transparency = G.Transparency, Role = "Glow" })

	-- Small bubbles inside the jelly.
	for _, b in m.Bubbles do
		ellipsoid(model, "Bubble", Vector3.one * b[4] * k, CFrame.new(b[1] * k, b[2] * k, b[3] * k), hex(C.Bubble), { Role = "Bubble" })
	end

	if withLight then
		-- One soft light at the core: the jelly glows from inside, the face is not lit from the front.
		local light = Instance.new("PointLight")
		light.Color = glow
		light.Brightness = m.Light.Brightness
		light.Range = math.min(m.Light.Range * k, m.Light.MaxRange) -- a Titanic must not flood the floor
		light.Shadows = false
		light.Parent = halo
	end
	return model
end

-- ===== Sproutling ==========================================================================
-- Body and leaves: meshes from SproutShape (EditableMesh), one MeshPart per colour band, so
-- dozens of leaves cost a handful of parts; the two crown leaves are separate (animated).
-- Face, eyes, mouth, paws: smooth ellipsoids. Matte materials, no lights, no particles.
-- Parts carry Role (Body/Face/Leaves/Crown/Eye/Iris/Pupil/Shine/Lash/Brow/Mouth/MouthOpen/Paw),
-- Side, Front (paws), Hinge/Axis (crown leaves) and BrowLow/BrowHigh (brows) for SproutRig.

type SproutPiece = { name: string, role: string, color: string, side: number?, part: BasePart, size: Vector3, centre: Vector3 }
local sproutTemplates: { [string]: { SproutPiece } } = {}

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end
local function frameCf(f: any): CFrame
	return CFrame.fromMatrix(vec(f.O), vec(f.X), vec(f.Y), vec(f.Z))
end

-- Yields the first time for each model, then returns the cached pieces (nil: no meshes allowed).
local function sproutTemplate(key: string, m: any): { SproutPiece }?
	if noMesh[key] then
		return nil
	end
	local cached = sproutTemplates[key]
	if cached then
		return cached
	end
	local ok, result = pcall(function(): { SproutPiece }
		local pieces = {}
		for _, g in SproutShape.meshes(m, 1) do
			local d = g.Mesh
			local mn, mx = vec(d.Min), vec(d.Max)
			table.insert(pieces, { name = g.Name, role = g.Role, color = g.Color, side = g.Side, part = editableMeshPart(d), size = mx - mn, centre = (mn + mx) / 2 })
		end
		return pieces
	end)
	if ok then
		sproutTemplates[key] = result
		print(string.format("[Creature] %s body: generated mesh (%d mesh parts)", m.Name, #result))
		return result
	end
	noMesh[key] = true
	warn(string.format("[Creature] %s body: simple fallback, no custom mesh allowed here (%s)", m.Name, tostring(result)))
	return nil
end

local function buildSprout(key: string, m: any, name: string, k: number, tint: Color3?, silhouette: boolean?): Model
	local C = m.Colors
	local material = (Enum.Material :: any)[m.Material] :: Enum.Material
	-- Palette: a mutation colour tints the body and leaves (face, eyes and paws stay).
	local function color(keyName: string, tinted: boolean): Color3
		local c = Color3.fromHex(C[keyName])
		if silhouette then
			return BLACK
		end
		if tint and tinted then
			return if keyName == "Body" then tint else c:Lerp(tint, 0.55)
		end
		return c
	end
	local model = Instance.new("Model")
	model.Name = name
	local template = sproutTemplate(key, m)
	local plan = SproutShape.plan(m, k, template ~= nil)

	local function setup(p: BasePart, role: string, side: number?, shadow: boolean)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = shadow
		p:SetAttribute("Role", role)
		if side then
			p:SetAttribute("Side", side)
		end
	end
	local function crownAttrs(p: BasePart, side: number)
		local c = plan.Crown[side]
		p:SetAttribute("Hinge", vec(c.Hinge))
		p:SetAttribute("Axis", vec(c.Axis))
	end

	if template then
		for _, piece in template do
			local p = piece.part:Clone()
			p.Name = piece.name
			p.Size = piece.size * k
			p.CFrame = CFrame.new(piece.centre * k)
			p.Color = color(piece.color, piece.color ~= "Vein")
			p.Material = material
			setup(p, piece.role, piece.side, true)
			p:SetAttribute("Tint", piece.color ~= "Vein")
			if piece.role == "Crown" then
				crownAttrs(p, piece.side :: number)
			end
			p.Parent = model
		end
	else
		local ax = CreatureAnim.axes(m.Body, k)
		local body = ellipsoid(model, "Body", Vector3.new(ax.A, ax.B, ax.C) * 2, CFrame.new(0, ax.CY, 0), color("Body", true), { Material = material, Shadow = true, Role = "Body" })
		body:SetAttribute("Tint", true)
		for _, leaf in plan.Leaves do
			local centre, f, size = SproutShape.fallbackLeaf(leaf)
			local role = if leaf.Side then "Crown" else "Leaves"
			local mid = leaf.Colors[math.min(2, #leaf.Colors)]
			local p = ellipsoid(model, leaf.Group, vec(size), CFrame.fromMatrix(vec(centre), vec(f.X), vec(f.Y), vec(f.Z)), color(mid, true), { Material = material, Shadow = true, Role = role, Side = leaf.Side })
			p:SetAttribute("Tint", true)
			if leaf.Side then
				crownAttrs(p, leaf.Side)
			end
		end
	end

	for _, e in plan.Parts do
		local isFace = e.Role ~= "Paw" and e.Role ~= "Face"
		if silhouette and (isFace or e.Role == "Face") then
			continue -- the silhouette is the outline only
		end
		local mat = if e.Material then (Enum.Material :: any)[e.Material] :: Enum.Material else material
		local p = ellipsoid(model, e.Name, vec(e.Size), frameCf(e.Frame), color(e.Color, false), { Material = mat, Shadow = not isFace, Role = e.Role, Side = e.Side })
		if e.Front then
			p:SetAttribute("Front", e.Front)
		end
		if e.Hidden then
			p.Transparency = 1
		end
		if e.Role == "Brow" then
			local b = plan.Brows[e.Side :: number]
			p:SetAttribute("BrowLow", frameCf(b.Low))
			p:SetAttribute("BrowHigh", frameCf(b.High))
		end
	end

	model:SetAttribute("MouthFrame", frameCf(plan.Mouth))
	model:SetAttribute("BodyMode", if template then "Mesh" else "Ellipsoid")
	model:SetAttribute("Height", SproutShape.height(m, k))
	model:SetAttribute("Scale", k)
	model:SetAttribute("Rig", "Sprout")
	model.WorldPivot = CFrame.identity -- pivot on the ground (no PrimaryPart)
	return model
end

-- Overall height in studs of a mutant at a size tier (before building it).
function MutantVisuals.height(mutantId: string, sizeId: string): number
	local scale = (SizeConfig.ById[sizeId] or SizeConfig.List[1]).Scale
	local key = CreatureConfig.ByMutantId[mutantId]
	if key then
		local m = CreatureConfig.Models[key] :: any
		return if m.Rig == "Sprout" then SproutShape.height(m, scale) else CreatureAnim.height(m, scale)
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
		local m = CreatureConfig.Models[key] :: any
		local model = if m.Rig == "Sprout" then buildSprout(key, m, def.Name, size.Scale, tint, silhouette) else buildSlime(key, m, def.Name, size.Scale, tint, silhouette, not noLight)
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
		p.CanQuery = false -- giant sizes must not catch the camera or clicks
		p.CanTouch = false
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
