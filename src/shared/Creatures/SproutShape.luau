--!strict
-- Pure layout and geometry of Sproutling (no Roblox API; covered by the Lune tests).
-- MutantVisuals turns the plan into parts, SproutRig animates them.
-- Coordinates: studs at scale k, y = 0 is the ground, the face looks along -Z. Everything is
-- linear in k, so one set of meshes built at k = 1 serves every size tier.
-- Frames follow Roblox's CFrame.lookAt convention for things on the face: -Z (look) along the
-- outward normal, X = up x Z, Y = Z x X (MutantVisuals uses CFrame.fromMatrix(O, X, Y, Z)).
local CreatureMesh = require(script.Parent.CreatureMesh)
local CreatureAnim = require(script.Parent.CreatureAnim)
local LeafMesh = require(script.Parent.LeafMesh)

type Vec = LeafMesh.Vec
type Frame = LeafMesh.Frame
type LeafSpec = LeafMesh.LeafSpec

local SproutShape = {}

local add, sub, mul, cross, unit = LeafMesh.add, LeafMesh.sub, LeafMesh.mul, LeafMesh.cross, LeafMesh.unit
local UP: Vec = { 0, 1, 0 }

-- Deterministic -1..1 noise: every leaf a little different, the same in every build.
local function jitter(i: number, salt: number): number
	local x = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
	return (x - math.floor(x)) * 2 - 1
end

local function v3(t: { number }, k: number): Vec
	return { t[1] * k, t[2] * k, t[3] * k }
end

export type Surface = {
	frontZ: (x: number, y: number) -> number,
	normal: (x: number, y: number) -> (number, number, number),
	patch: { Centre: Vec, Size: Vec },
}

-- Front surface the face features sit on: the body front with the cream face patch on it.
-- mesh = the CreatureMesh body; otherwise the fallback ellipsoid body.
function SproutShape.surface(m: any, k: number, mesh: boolean): Surface
	local B = m.Body
	local body: (number, number) -> number
	if mesh then
		body = function(x: number, y: number): number
			return CreatureMesh.frontZ(B, k, x, y)
		end
	else
		local ax = CreatureAnim.axes(B, k)
		body = function(x: number, y: number): number
			return CreatureAnim.frontZ(ax, x, y)
		end
	end
	local F = m.Face
	local a, b, c = F.Size[1] / 2 * k, F.Size[2] / 2 * k, F.Size[3] / 2 * k
	local yc = F.Y * k
	local zc = body(0, yc) - F.Proud * k + c
	local function frontZ(x: number, y: number): number
		local z = body(x, y)
		local q = 1 - (x / a) ^ 2 - ((y - yc) / b) ^ 2
		if q > 0 then
			z = math.min(z, zc - c * math.sqrt(q))
		end
		return z
	end
	local function normal(x: number, y: number): (number, number, number)
		local e = 0.01 * k
		local dzdx = (frontZ(x + e, y) - frontZ(x - e, y)) / (2 * e)
		local dzdy = (frontZ(x, y + e) - frontZ(x, y - e)) / (2 * e)
		local l = math.sqrt(dzdx * dzdx + dzdy * dzdy + 1)
		return dzdx / l, dzdy / l, -1 / l
	end
	return { frontZ = frontZ, normal = normal, patch = { Centre = { 0, yc, zc }, Size = { 2 * a, 2 * b, 2 * c } } }
end

-- Frame on the face at (x, y), `depth` studs into the body along the normal.
function SproutShape.onFace(surf: Surface, x: number, y: number, depth: number): Frame
	local nx, ny, nz = surf.normal(x, y)
	local n = { nx, ny, nz }
	local o = sub({ x, y, surf.frontZ(x, y) }, mul(n, depth))
	local Z = mul(n, -1)
	local X = unit(cross(UP, Z))
	return { O = o, X = X, Y = cross(Z, X), Z = Z }
end

-- Same axes, moved by (x, y, z) in the frame.
local function shift(f: Frame, x: number, y: number, z: number): Frame
	return { O = LeafMesh.at(f, x, y, z), X = f.X, Y = f.Y, Z = f.Z }
end

export type Ellipsoid = {
	Name: string,
	Role: string,
	Size: Vec,
	Frame: Frame,
	Color: string,
	Material: string?, -- default: the model's Material
	Side: number?,
	Front: number?,
	Hidden: boolean?,
}

export type LeafPlan = {
	Group: string, -- mesh group prefix (bands add 1, 2, 3)
	Spec: LeafSpec,
	Frame: Frame,
	Bands: { number },
	Colors: { string },
	Side: number?, -- crown leaves: animated per side
	Veins: boolean?,
}

export type Plan = {
	Parts: { Ellipsoid },
	Leaves: { LeafPlan },
	Tendril: { Vec },
	TendrilThick: number,
	Brows: { [number]: { Low: Frame, Rest: Frame, High: Frame } },
	Mouth: Frame,
	Crown: { [number]: { Hinge: Vec, Axis: Vec } },
	Surface: Surface,
}

-- Leaf frame from a base point, azimuth/elevation (degrees) and the up hint of its top face.
local function aimed(base: Vec, azimuth: number, elevation: number, twist: number): Frame
	local p, e = math.rad(azimuth), math.rad(elevation)
	local o = { math.cos(p), 0, math.sin(p) }
	local x = add(mul(o, math.cos(e)), mul(UP, math.sin(e)))
	local zHint = add(mul(o, -math.sin(e)), mul(UP, math.cos(e)))
	return LeafMesh.twist(LeafMesh.frame(base, x, zHint), twist)
end

local function ring(m: any, k: number, name: string, R: any, salt: number, out: { LeafPlan })
	local B, J = m.Body, m.Leaves.Jitter
	for i = 0, R.Count - 1 do
		local t = if R.Count > 1 then i / (R.Count - 1) else 0.5
		local phi = math.rad(R.From + (R.To - R.From) * t + J.Angle * jitter(i, salt))
		local y = R.Y * k
		local a, c, cx = CreatureMesh.radii(B, k, y)
		local surface = { cx + a * math.cos(phi), y, c * math.sin(phi) }
		local o = unit({ math.cos(phi) / a, 0, math.sin(phi) / c }) -- outward normal of the cross-section
		local base = sub(surface, mul(o, R.Inset * k))
		local el = math.rad(R.Elevation + J.Elevation * jitter(i, salt + 1))
		local x = add(mul(o, math.cos(el)), mul(UP, math.sin(el)))
		local zHint = add(mul(o, -math.sin(el)), mul(UP, math.cos(el)))
		local f = LeafMesh.twist(LeafMesh.frame(base, x, zHint), R.Twist + 8 * jitter(i, salt + 2))
		local len = 1 + J.Length * jitter(i, salt + 3)
		table.insert(out, {
			Group = name,
			Spec = { Length = R.Length * len * k, Width = R.Width * len * k, Thick = R.Thick * k, Bend = R.Bend, Cup = R.Cup, Wave = R.Wave, Seed = i * 1.7 + salt },
			Frame = f,
			Bands = R.Bands,
			Colors = R.Colors,
		})
	end
end

function SproutShape.plan(m: any, k: number, mesh: boolean): Plan
	local surf = SproutShape.surface(m, k, mesh)
	local parts: { Ellipsoid } = {}
	local function part(e: Ellipsoid)
		table.insert(parts, e)
	end

	-- Cream face patch (axis-aligned ellipsoid set into the body front).
	local P = surf.patch
	part({ Name = "Face", Role = "Face", Size = P.Size, Frame = { O = P.Centre, X = { 1, 0, 0 }, Y = { 0, 1, 0 }, Z = { 0, 0, 1 } }, Color = "Face" })

	-- Eyes: sclera, big amber iris, dark pupil, flat reflections, a closed-eye lash line (hidden).
	local E, S = m.Eye, m.Shine
	local sd, id, pd = E.Size[3] / 2 * k, E.Iris[3] / 2 * k, E.Pupil[3] / 2 * k
	local ia, ib = E.Iris[1] / 2 * k, E.Iris[2] / 2 * k
	local pa, pb = E.Pupil[1] / 2 * k, E.Pupil[2] / 2 * k
	local irisZ, pupilZ = -(sd - id * 0.6), -(sd - id * 0.6) - (id - pd * 0.5)
	-- front of iris + pupil at (sx, sy) in the eye frame (more negative = nearer the viewer)
	local function frontAt(sx: number, sy: number): number
		local z = irisZ - id * math.sqrt(math.max(0, 1 - (sx / ia) ^ 2 - (sy / ib) ^ 2))
		local q = 1 - (sx / pa) ^ 2 - (sy / pb) ^ 2
		if q > 0 then
			z = math.min(z, pupilZ - pd * math.sqrt(q))
		end
		return z
	end
	for _, side in { -1, 1 } do
		local eye = SproutShape.onFace(surf, side * E.X * k, E.Y * k, E.Embed * k)
		part({ Name = "Eye", Role = "Eye", Size = v3(E.Size, k), Frame = eye, Color = "White", Material = "SmoothPlastic", Side = side })
		part({ Name = "Iris", Role = "Iris", Size = v3(E.Iris, k), Frame = shift(eye, 0, 0, irisZ), Color = "Iris", Material = "SmoothPlastic", Side = side })
		part({ Name = "Pupil", Role = "Pupil", Size = v3(E.Pupil, k), Frame = shift(eye, 0, 0, pupilZ), Color = "Pupil", Material = "SmoothPlastic", Side = side })
		for _, sh in { { S.Big, -0.32, 0.34 }, { S.Small, 0.3, -0.32 } } do
			local d, sx, sy = sh[1] * k, sh[2] * ia, sh[3] * ib
			local t = S.Depth * k
			part({ Name = "Shine", Role = "Shine", Size = { d, d, t }, Frame = shift(eye, sx, sy, frontAt(sx, sy) + t * 0.3), Color = "White", Material = "Neon", Side = side })
		end
		local lid = -0.35 * E.Size[2] * k -- the lid closes down to here
		part({ Name = "Lash", Role = "Lash", Size = v3(E.Lash, k), Frame = shift(eye, 0, lid, -sd + E.Lash[3] * 0.3 * k), Color = "Pupil", Material = "SmoothPlastic", Side = side, Hidden = true })
	end

	-- Brows above the eyes; the rig moves them between the Low and High frames.
	local W = m.Brow
	local brows = {}
	for _, side in { -1, 1 } do
		local x, y = side * W.X * k, (E.Y + E.Size[2] / 2 + W.Gap) * k
		local rest = SproutShape.onFace(surf, x, y, W.Embed * k)
		brows[side] = { Low = SproutShape.onFace(surf, x, y + W.Raise[1] * k, W.Embed * k), Rest = rest, High = SproutShape.onFace(surf, x, y + W.Raise[2] * k, W.Embed * k) }
		part({ Name = "Brow", Role = "Brow", Size = v3(W.Size, k), Frame = rest, Color = "Brow", Side = side })
	end

	-- Small mouth: two line pieces (rest = gentle smile) and the open "o" (hidden at rest).
	local M = m.Mouth
	local mouth = SproutShape.onFace(surf, 0, M.Y * k, M.Embed * k)
	local len = M.Segment[1] * k * 0.75
	local a = math.rad(M.Angle * 0.35)
	for _, side in { -1, 1 } do
		local c, s = math.cos(a), math.sin(a)
		local f = shift(mouth, side * len / 2 * c, len / 2 * s, 0)
		-- rotate X/Y around Z by side * a
		local X = add(mul(mouth.X, c), mul(mouth.Y, side * s))
		local Y = add(mul(mouth.Y, c), mul(mouth.X, -side * s))
		part({ Name = "Mouth", Role = "Mouth", Size = { len, M.Segment[2] * k, M.Segment[3] * k }, Frame = { O = f.O, X = X, Y = Y, Z = mouth.Z }, Color = "Mouth", Material = "SmoothPlastic", Side = side })
	end
	part({ Name = "MouthOpen", Role = "MouthOpen", Size = v3(M.Open, k), Frame = shift(mouth, 0, -0.02 * k, 0), Color = "MouthInside", Material = "SmoothPlastic", Hidden = true })

	-- Four short paws, tops tucked under the body, bottoms just into the ground.
	local W2 = m.Paw
	local py = (W2.Size[2] / 2 - W2.Sink) * k
	for _, pos in { { W2.Front, 1 }, { W2.Back, -1 } } do
		for _, side in { -1, 1 } do
			local f = { O = { side * pos[1][1] * k, py, pos[1][2] * k }, X = { 1, 0, 0 }, Y = { 0, 1, 0 }, Z = { 0, 0, 1 } }
			part({ Name = "Paw", Role = "Paw", Size = v3(W2.Size, k), Frame = f, Color = "Paw", Side = side, Front = pos[2] })
		end
	end

	-- Leaves: copper skirt, orange/golden ring, two big crown leaves, small buds.
	local L = m.Leaves
	local leaves: { LeafPlan } = {}
	ring(m, k, "Lower", L.Lower, 1, leaves)
	ring(m, k, "Upper", L.Upper, 5, leaves)
	local C = L.CrownLeaf
	local crown = {}
	for i, c in L.Crown do
		local f = aimed(v3(c.Base, k), c.Azimuth, c.Elevation, c.Twist)
		table.insert(leaves, {
			Group = "Crown" .. (if c.Side < 0 then "L" else "R"),
			Spec = { Length = c.Length * k, Width = c.Width * k, Thick = C.Thick * k, Bend = C.Bend, Cup = C.Cup, Wave = C.Wave, Seed = i * 2.3 },
			Frame = f,
			Bands = C.Bands,
			Colors = C.Colors,
			Side = c.Side,
			Veins = true,
		})
		-- hinge at the base; +angle around Axis lifts the leaf (Axis = -Y of the leaf frame)
		crown[c.Side] = { Hinge = f.O, Axis = mul(f.Y, -1) }
	end
	for i, b in L.Buds do
		local f = aimed(v3(b.Base, k), b.Azimuth, b.Elevation, 0)
		table.insert(leaves, {
			Group = "Sprouts",
			Spec = { Length = b.Length * k, Width = b.Width * k, Thick = 0.04 * k, Bend = 25, Cup = 0.3, Wave = 0, Seed = i },
			Frame = f,
			Bands = {},
			Colors = { "Sprout" },
		})
	end

	-- Curled tendril on the crown: rises and curls back.
	local T = L.Tendril
	local pts = {}
	local base = v3(T.Base, k)
	for i = 0, 14 do
		local t = i / 14
		local ang = T.Turns * 2 * math.pi * t
		local r = T.Radius * k * t
		table.insert(pts, add(base, { r * math.sin(ang), T.Height * k * t ^ 0.8, T.Back * k * t + r * (1 - math.cos(ang)) }))
	end

	return { Parts = parts, Leaves = leaves, Tendril = pts, TendrilThick = T.Thick * k, Brows = brows, Mouth = mouth, Crown = crown, Surface = surf }
end

export type Group = { Name: string, Role: string, Color: string, Side: number?, Mesh: LeafMesh.Mesh }

-- All meshes of the model at scale k: body, leaf colour bands, crown leaves (per side, with
-- veins), sprouts. Leaves of one colour band share one mesh (one part).
function SproutShape.meshes(m: any, k: number): { Group }
	local plan = SproutShape.plan(m, k, true)
	local builders: { [string]: LeafMesh.Builder } = {}
	local order: { { name: string, role: string, color: string, side: number? } } = {}
	local function get(name: string, role: string, color: string, side: number?): LeafMesh.Builder
		local b = builders[name]
		if not b then
			b = LeafMesh.builder()
			builders[name] = b
			table.insert(order, { name = name, role = role, color = color, side = side })
		end
		return b
	end
	for _, leaf in plan.Leaves do
		local role = if leaf.Side then "Crown" else "Leaves"
		local bands: { LeafMesh.Band } = {}
		local cuts = { 0 }
		for _, c in leaf.Bands do
			table.insert(cuts, c)
		end
		table.insert(cuts, 1)
		for i = 1, #cuts - 1 do
			table.insert(bands, { From = cuts[i], To = cuts[i + 1], Out = get(leaf.Group .. i, role, leaf.Colors[i], leaf.Side) })
		end
		LeafMesh.leaf(leaf.Spec, leaf.Frame, bands)
		if leaf.Veins then
			local V = m.Leaves.Vein
			LeafMesh.veins(leaf.Spec, leaf.Frame, V.Side, V.Width * k, V.Height * k, get(leaf.Group .. "Vein", role, "Vein", leaf.Side))
		end
	end
	LeafMesh.tube(plan.Tendril, plan.TendrilThick, plan.TendrilThick * 0.4, get("Sprouts1", "Leaves", "Sprout"))
	local groups: { Group } = { { Name = "Body", Role = "Body", Color = "Body", Mesh = CreatureMesh.build(m.Body, k) :: any } }
	for _, o in order do
		table.insert(groups, { Name = o.name, Role = o.role, Color = o.color, Side = o.side, Mesh = LeafMesh.finish(builders[o.name]) })
	end
	return groups
end

-- Fallback leaf (no custom meshes allowed): one ellipsoid along the curled leaf.
-- Returns centre, frame (X across, Y = top face, Z along the leaf) and size.
function SproutShape.fallbackLeaf(leaf: LeafPlan): (Vec, Frame, Vec)
	local s, f = leaf.Spec, leaf.Frame
	local h = math.rad(s.Bend) / 2
	local along = add(mul(f.X, math.cos(h)), mul(f.Z, math.sin(h)))
	local top = add(mul(f.Z, math.cos(h)), mul(f.X, -math.sin(h)))
	local centre = LeafMesh.point(s, f, 0.5, 0, 0)
	return centre, { O = centre, X = f.Y, Y = top, Z = along }, { s.Width * 0.85, s.Thick * 1.5, s.Length * 0.9 }
end

-- Overall height (crown leaf tips) at a scale.
local heights: { [any]: number } = {}
function SproutShape.height(m: any, scale: number): number
	local h = heights[m]
	if not h then
		local top = 0
		for _, g in SproutShape.meshes(m, 1) do
			top = math.max(top, g.Mesh.Max[2])
		end
		h = top
		heights[m] = top
	end
	return (h :: number) * scale
end

return SproutShape
