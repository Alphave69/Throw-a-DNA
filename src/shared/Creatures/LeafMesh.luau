--!strict
-- Pure geometry of plant parts (no Roblox API; covered by the Lune tests): curved leaves with
-- real thickness, raised vein ridges on a leaf, and thin curled stems (tubes).
-- A leaf is built in its own frame: X = along the leaf (base -> tip), Y = across, Z = its top
-- face (Z = X x Y). It can be cut into colour bands along its length; each band goes into its
-- own Builder, and normals are taken from the whole leaf, so band seams do not show.
-- Triangles wind counter-clockwise seen from outside.

local LeafMesh = {}

export type Vec = { number }
export type Frame = { O: Vec, X: Vec, Y: Vec, Z: Vec }
export type Builder = { Vertices: { Vec }, Normals: { Vec }, Triangles: { { number } } }
export type Mesh = { Vertices: { Vec }, Normals: { Vec }, Triangles: { { number } }, Min: Vec, Max: Vec }
export type LeafSpec = {
	Length: number,
	Width: number,
	Thick: number,
	Bend: number, -- degrees over the whole length; + curls toward the top face
	Cup: number, -- edge lift as a share of the half width
	Wave: number, -- small edge wave as a share of the half width
	Seed: number, -- phase of the wave (no two leaves alike)
}
export type Band = { From: number, To: number, Out: Builder }

local NU, NV = 12, 6 -- rows along the leaf, columns across; band cuts must fall on rows (multiples of 1/12)

-- ===== small vector helpers =====
local function v3(x: number, y: number, z: number): Vec
	return { x, y, z }
end
local function addv(a: Vec, b: Vec): Vec
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function subv(a: Vec, b: Vec): Vec
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function mul(a: Vec, s: number): Vec
	return { a[1] * s, a[2] * s, a[3] * s }
end
local function cross(a: Vec, b: Vec): Vec
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function dot(a: Vec, b: Vec): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function unit(a: Vec): Vec
	local l = math.sqrt(dot(a, a))
	if l < 1e-12 then
		return { 0, 1, 0 }
	end
	return mul(a, 1 / l)
end
LeafMesh.add, LeafMesh.sub, LeafMesh.mul, LeafMesh.cross, LeafMesh.dot, LeafMesh.unit = addv, subv, mul, cross, dot, unit

-- Point in a frame from local coordinates.
function LeafMesh.at(f: Frame, x: number, y: number, z: number): Vec
	return {
		f.O[1] + f.X[1] * x + f.Y[1] * y + f.Z[1] * z,
		f.O[2] + f.X[2] * x + f.Y[2] * y + f.Z[2] * z,
		f.O[3] + f.X[3] * x + f.Y[3] * y + f.Z[3] * z,
	}
end

-- Frame from an origin, a direction (X) and a hint for the top face (Z); Y = Z x X.
function LeafMesh.frame(o: Vec, x: Vec, zHint: Vec): Frame
	local X = unit(x)
	local Y = unit(cross(zHint, X))
	local Z = cross(X, Y)
	return { O = o, X = X, Y = Y, Z = Z }
end

-- Rotates a frame's Y and Z around its X by `deg` degrees (leaf twist).
function LeafMesh.twist(f: Frame, deg: number): Frame
	local a = math.rad(deg)
	local c, s = math.cos(a), math.sin(a)
	return { O = f.O, X = f.X, Y = addv(mul(f.Y, c), mul(f.Z, s)), Z = addv(mul(f.Z, c), mul(f.Y, -s)) }
end

function LeafMesh.builder(): Builder
	return { Vertices = {}, Normals = {}, Triangles = {} }
end

-- ===== leaf surface =====
-- Half width along the leaf: rounded base, widest at about a third, pointed tip.
function LeafMesh.halfWidth(spec: LeafSpec, u: number): number
	return spec.Width / 2 * math.sin(math.pi * (0.12 + 0.88 * u ^ 0.8))
end

-- Local (along, across, up) of the leaf surface at u (0 base .. 1 tip), v (-1 .. 1 across),
-- side +1 = top face, -1 = bottom face. The faces meet at the rim and at the tip.
local function leafLocal(spec: LeafSpec, u: number, v: number, side: number): (number, number, number)
	local B = math.rad(spec.Bend)
	local L = spec.Length
	local th = B * u
	local sx, sz
	if math.abs(B) < 1e-4 then
		sx, sz = L * u, 0
	else
		sx, sz = L * math.sin(th) / B, L * (1 - math.cos(th)) / B
	end
	local nx, nz = -math.sin(th), math.cos(th) -- normal of the curled midrib
	local w = LeafMesh.halfWidth(spec, u)
	local lift = spec.Cup * w * math.abs(v) ^ 1.4 + spec.Wave * w * v * v * math.sin(u * 9 + spec.Seed)
	local off = lift + spec.Thick / 2 * (1 - v * v) * (1 - u ^ 3) * side
	return sx + nx * off, v * w, sz + nz * off
end

function LeafMesh.point(spec: LeafSpec, f: Frame, u: number, v: number, side: number): Vec
	local x, y, z = leafLocal(spec, u, v, side)
	return LeafMesh.at(f, x, y, z)
end

-- Smooth normals of a (NU+1) x (NV+1) grid of points; `flip` for the bottom face.
local function gridNormals(grid: { { Vec } }, flip: boolean): { { Vec } }
	local acc: { { Vec } } = {}
	for i = 0, NU do
		acc[i] = {}
		for j = 0, NV do
			acc[i][j] = { 0, 0, 0 }
		end
	end
	local function face(a: { number }, b: { number }, c: { number })
		local pa, pb, pc = grid[a[1]][a[2]], grid[b[1]][b[2]], grid[c[1]][c[2]]
		local n = cross(subv(pb, pa), subv(pc, pa))
		if flip then
			n = mul(n, -1)
		end
		for _, q in { a, b, c } do
			local s = acc[q[1]][q[2]]
			s[1] += n[1]
			s[2] += n[2]
			s[3] += n[3]
		end
	end
	for i = 0, NU - 1 do
		for j = 0, NV - 1 do
			face({ i, j }, { i + 1, j }, { i + 1, j + 1 })
			face({ i, j }, { i + 1, j + 1 }, { i, j + 1 })
		end
	end
	-- the tip row collapses to a point: give it the row below's normals
	for j = 0, NV do
		local s = acc[NU][j]
		if dot(s, s) < 1e-16 then
			acc[NU][j] = acc[NU - 1][j]
		end
	end
	for i = 0, NU do
		for j = 0, NV do
			acc[i][j] = unit(acc[i][j])
		end
	end
	return acc
end

-- Adds a leaf to the builders of its bands. Bands cover 0..1 in order; From/To on 1/12 rows.
function LeafMesh.leaf(spec: LeafSpec, f: Frame, bands: { Band })
	for _, side in { 1, -1 } do
		local grid: { { Vec } } = {}
		for i = 0, NU do
			grid[i] = {}
			for j = 0, NV do
				grid[i][j] = LeafMesh.point(spec, f, i / NU, -1 + 2 * j / NV, side)
			end
		end
		local normals = gridNormals(grid, side < 0)
		for _, band in bands do
			local i0, i1 = math.floor(band.From * NU + 0.5), math.floor(band.To * NU + 0.5)
			local out = band.Out
			local base = #out.Vertices
			for i = i0, i1 do
				for j = 0, NV do
					table.insert(out.Vertices, grid[i][j])
					table.insert(out.Normals, normals[i][j])
				end
			end
			local function id(i: number, j: number): number
				return base + (i - i0) * (NV + 1) + j + 1
			end
			local function tri(a: number, b: number, c: number)
				local pa, pb, pc = out.Vertices[a], out.Vertices[b], out.Vertices[c]
				local n = cross(subv(pb, pa), subv(pc, pa))
				if dot(n, n) > 1e-14 then -- the tip collapses to a point: skip zero-area triangles
					table.insert(out.Triangles, { a, b, c })
				end
			end
			for i = i0, i1 - 1 do
				for j = 0, NV - 1 do
					local a, b, c, d = id(i, j), id(i + 1, j), id(i, j + 1), id(i + 1, j + 1)
					if side > 0 then
						tri(a, b, d)
						tri(a, d, c)
					else
						tri(a, d, b)
						tri(a, c, d)
					end
				end
			end
		end
	end
end

-- Area-weighted smooth normals for the vertices added since `first` (ridges, tubes).
local function smooth(out: Builder, firstVertex: number, firstTri: number)
	for i = firstVertex, #out.Vertices do
		out.Normals[i] = { 0, 0, 0 }
	end
	for t = firstTri, #out.Triangles do
		local tri = out.Triangles[t]
		local a, b, c = out.Vertices[tri[1]], out.Vertices[tri[2]], out.Vertices[tri[3]]
		local n = cross(subv(b, a), subv(c, a))
		for _, idx in tri do
			local s = out.Normals[idx]
			s[1] += n[1]
			s[2] += n[2]
			s[3] += n[3]
		end
	end
	for i = firstVertex, #out.Vertices do
		out.Normals[i] = unit(out.Normals[i])
	end
end

-- Raised vein along a path of (u, v) points on the leaf's top face: a thin triangular ridge,
-- its base edges just under the surface (no face lies on the leaf surface: no Z-fighting).
function LeafMesh.ridge(spec: LeafSpec, f: Frame, path: { { number } }, width: number, height: number, out: Builder)
	local firstV, firstT = #out.Vertices + 1, #out.Triangles + 1
	local n = #path
	local e = 1e-3
	for k, p in path do
		local u, v = p[1], p[2]
		local s = LeafMesh.point(spec, f, u, v, 1)
		local du = subv(LeafMesh.point(spec, f, math.min(u + e, 1), v, 1), LeafMesh.point(spec, f, math.max(u - e, 0), v, 1))
		local dv = subv(LeafMesh.point(spec, f, u, math.min(v + e, 1), 1), LeafMesh.point(spec, f, u, math.max(v - e, -1), 1))
		local normal = unit(cross(du, dv))
		local nxt, prv = path[math.min(k + 1, n)], path[math.max(k - 1, 1)]
		local dir = unit(subv(LeafMesh.point(spec, f, nxt[1], nxt[2], 1), LeafMesh.point(spec, f, prv[1], prv[2], 1)))
		local sideDir = unit(cross(normal, dir))
		local taper = if k == n then 0.35 else 1
		table.insert(out.Vertices, addv(addv(s, mul(sideDir, width * taper)), mul(normal, -height * 0.4)))
		table.insert(out.Vertices, addv(s, mul(normal, height * taper)))
		table.insert(out.Vertices, addv(addv(s, mul(sideDir, -width * taper)), mul(normal, -height * 0.4)))
	end
	local function id(k: number, m: number): number
		return firstV + (k - 1) * 3 + m
	end
	for k = 1, n - 1 do
		-- left slope (0 -> 1) and right slope (1 -> 2), seen from above
		table.insert(out.Triangles, { id(k, 0), id(k + 1, 1), id(k + 1, 0) })
		table.insert(out.Triangles, { id(k, 0), id(k, 1), id(k + 1, 1) })
		table.insert(out.Triangles, { id(k, 1), id(k + 1, 2), id(k + 1, 1) })
		table.insert(out.Triangles, { id(k, 1), id(k, 2), id(k + 1, 2) })
	end
	table.insert(out.Triangles, { id(1, 0), id(1, 2), id(1, 1) })
	table.insert(out.Triangles, { id(n, 0), id(n, 1), id(n, 2) })
	smooth(out, firstV, firstT)
end

-- Midrib plus `pairs` pairs of side veins curving to the edges.
function LeafMesh.veins(spec: LeafSpec, f: Frame, pairs: number, width: number, height: number, out: Builder)
	local mid = {}
	for i = 0, 10 do
		table.insert(mid, { 0.04 + 0.86 * i / 10, 0 })
	end
	LeafMesh.ridge(spec, f, mid, width, height, out)
	for p = 1, pairs do
		local u0 = 0.15 + 0.55 * (p - 0.5) / pairs
		for _, sgn in { -1, 1 } do
			local path = {}
			for i = 0, 5 do
				local t = i / 5
				table.insert(path, { u0 + 0.16 * t, sgn * 0.72 * t ^ 0.8 })
			end
			LeafMesh.ridge(spec, f, path, width * 0.7, height * 0.8, out)
		end
	end
end

-- Thin closed tube along `points` (centre line), radius tapering from r0 to r1.
function LeafMesh.tube(points: { Vec }, r0: number, r1: number, out: Builder)
	local firstV, firstT = #out.Vertices + 1, #out.Triangles + 1
	local SIDES = 6
	local n = #points
	for k, p in points do
		local nxt, prv = points[math.min(k + 1, n)], points[math.max(k - 1, 1)]
		local t = unit(subv(nxt, prv))
		local ref = if math.abs(t[2]) < 0.9 then v3(0, 1, 0) else v3(1, 0, 0)
		local b1 = unit(cross(t, ref))
		local b2 = cross(t, b1)
		local r = r0 + (r1 - r0) * (k - 1) / (n - 1)
		for s = 0, SIDES - 1 do
			local a = 2 * math.pi * s / SIDES
			table.insert(out.Vertices, addv(p, addv(mul(b1, math.cos(a) * r), mul(b2, math.sin(a) * r))))
		end
	end
	local function id(k: number, s: number): number
		return firstV + (k - 1) * SIDES + (s % SIDES)
	end
	for k = 1, n - 1 do
		for s = 0, SIDES - 1 do
			table.insert(out.Triangles, { id(k, s), id(k, s + 1), id(k + 1, s + 1) })
			table.insert(out.Triangles, { id(k, s), id(k + 1, s + 1), id(k + 1, s) })
		end
	end
	-- caps: fan at both ends
	for s = 1, SIDES - 2 do
		table.insert(out.Triangles, { id(1, 0), id(1, s + 1), id(1, s) })
		table.insert(out.Triangles, { id(n, 0), id(n, s), id(n, s + 1) })
	end
	smooth(out, firstV, firstT)
end

-- Bounds, ready for an EditableMesh.
function LeafMesh.finish(b: Builder): Mesh
	local mn, mx = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, p in b.Vertices do
		for a = 1, 3 do
			mn[a] = math.min(mn[a], p[a])
			mx[a] = math.max(mx[a], p[a])
		end
	end
	return { Vertices = b.Vertices, Normals = b.Normals, Triangles = b.Triangles, Min = mn, Max = mx }
end

return LeafMesh
