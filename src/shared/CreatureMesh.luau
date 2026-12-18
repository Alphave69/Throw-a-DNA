--!strict
-- Pure geometry of an organic slime body (no Roblox API; covered by the Lune tests).
-- One closed, smooth surface: wide soft base, gentle taper, round crown, a slight lean
-- and back bulge for asymmetry, and horns that grow out of the surface (Gaussian bumps),
-- so there is no seam between body and horns.
-- Coordinates: studs, y = 0 is the ground, the face looks along -Z. Triangles wind
-- counter-clockwise seen from outside.

local CreatureMesh = {}

export type Mesh = {
	Vertices: { { number } },
	Normals: { { number } },
	Triangles: { { number } },
	Min: { number },
	Max: { number },
}

-- Height share 0..1 for profile angle u (0 = bottom pole, pi = crown). The lower half is
-- flattened (exponent < 1 there) for a soft, wide base.
local function heightShare(u: number, flat: number): number
	local c = math.cos(u)
	if c > 0 then
		c = c ^ flat
	end
	return (1 - c) / 2
end

local function profile(shape: any, u: number): (number, number)
	local s = heightShare(u, shape.BaseFlatten)
	local r = math.sin(u) ^ shape.Roundness
	return s, r * (1 - shape.Taper * s ^ shape.TaperPower)
end

-- Body surface point without horns, for profile angle u and longitude phi (phi = -pi/2 is the face).
local function bodyPoint(shape: any, k: number, u: number, phi: number): (number, number, number)
	local s, w = profile(shape, u)
	local bulge = 1 + shape.BackBulge * 4 * s * (1 - s) * math.max(0, math.cos(phi - shape.BulgeAngle))
	local x = (shape.Width / 2 * w * bulge * math.cos(phi) + shape.Lean * s * s) * k
	local z = shape.Depth / 2 * w * bulge * math.sin(phi) * k
	local y = (-shape.Sink + (shape.Top + shape.Sink) * s) * k
	return x, y, z
end

local function hornAnchor(shape: any, k: number, side: number): ({ number }, { number })
	local h = shape.Horn
	-- anchor on the surface at the horn's height share, on the side (phi 0 = +X, pi = -X)
	local u = math.acos(1 - 2 * h.At)
	local x, y, z = bodyPoint(shape, k, u, if side > 0 then h.Phi else math.pi - h.Phi)
	local t = math.rad(h.Tilt)
	return { x, y, z }, { side * math.sin(t), math.cos(t), h.Forward }
end

-- Builds the body mesh at scale k. Lat rings x Lon segments plus two poles.
function CreatureMesh.build(shape: any, k: number): Mesh
	local lat, lon = shape.Rings, shape.Segments
	local horns = { { hornAnchor(shape, k, -1) }, { hornAnchor(shape, k, 1) } }
	local sigma, lift = shape.Horn.Radius * k, shape.Horn.Length * k
	local verts: { { number } } = {}
	local function add(x: number, y: number, z: number)
		for _, hd in horns do
			local a, d = hd[1], hd[2]
			local dist2 = (x - a[1]) ^ 2 + (y - a[2]) ^ 2 + (z - a[3]) ^ 2
			local g = math.exp(-dist2 / (sigma * sigma))
			local n = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
			x += lift * g * d[1] / n
			y += lift * g * d[2] / n
			z += lift * g * d[3] / n
		end
		table.insert(verts, { x, y, z })
	end
	local bx, by, bz = bodyPoint(shape, k, 0, 0)
	add(bx, by, bz) -- 1: bottom pole
	for i = 1, lat - 1 do
		local u = math.pi * i / lat
		for j = 0, lon - 1 do
			local x, y, z = bodyPoint(shape, k, u, 2 * math.pi * j / lon)
			add(x, y, z)
		end
	end
	local tx, ty, tz = bodyPoint(shape, k, math.pi, 0)
	add(tx, ty, tz) -- last: crown pole
	local top = #verts

	local function ring(i: number, j: number): number
		return 2 + (i - 1) * lon + (j % lon)
	end
	-- phi grows from +X toward +Z, so (ring i, j) -> (ring i, j+1) runs anticlockwise seen from +Y.
	local tris: { { number } } = {}
	for j = 0, lon - 1 do
		table.insert(tris, { 1, ring(1, j), ring(1, j + 1) })
	end
	for i = 1, lat - 2 do
		for j = 0, lon - 1 do
			local a, b, c, d = ring(i, j), ring(i, j + 1), ring(i + 1, j), ring(i + 1, j + 1)
			table.insert(tris, { a, c, b })
			table.insert(tris, { b, c, d })
		end
	end
	for j = 0, lon - 1 do
		table.insert(tris, { top, ring(lat - 1, j + 1), ring(lat - 1, j) })
	end

	-- Smooth normals: area-weighted average of the faces around each vertex.
	local normals: { { number } } = {}
	for i = 1, #verts do
		normals[i] = { 0, 0, 0 }
	end
	for _, t in tris do
		local a, b, c = verts[t[1]], verts[t[2]], verts[t[3]]
		local ux, uy, uz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local vx, vy, vz = c[1] - a[1], c[2] - a[2], c[3] - a[3]
		local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
		for _, idx in t do
			local n = normals[idx]
			n[1] += nx
			n[2] += ny
			n[3] += nz
		end
	end
	local mn, mx = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for i, n in normals do
		local l = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
		normals[i] = { n[1] / l, n[2] / l, n[3] / l }
		for a = 1, 3 do
			mn[a] = math.min(mn[a], verts[i][a])
			mx[a] = math.max(mx[a], verts[i][a])
		end
	end
	return { Vertices = verts, Normals = normals, Triangles = tris, Min = mn, Max = mx }
end

-- Profile angle u for a height y (the height share grows monotonically with u).
local function solveU(shape: any, k: number, y: number): number
	local s = (y / k + shape.Sink) / (shape.Top + shape.Sink)
	local lo, hi = 0, math.pi
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if heightShare(mid, shape.BaseFlatten) < s then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) / 2
end

-- z of the front surface (negative) at (x, y), horns ignored (they are far from the face).
function CreatureMesh.frontZ(shape: any, k: number, x: number, y: number): number
	local u = solveU(shape, k, y)
	local s, w = profile(shape, u)
	local cx = shape.Lean * s * s * k
	local a, c = shape.Width / 2 * w * k, shape.Depth / 2 * w * k
	if a <= 0 then
		return 0
	end
	local q = 1 - ((x - cx) / a) ^ 2
	return -c * math.sqrt(math.max(0, q))
end

-- Outward unit normal of the front surface at (x, y), by finite differences.
function CreatureMesh.frontNormal(shape: any, k: number, x: number, y: number): (number, number, number)
	local e = 0.01 * k
	local dzdx = (CreatureMesh.frontZ(shape, k, x + e, y) - CreatureMesh.frontZ(shape, k, x - e, y)) / (2 * e)
	local dzdy = (CreatureMesh.frontZ(shape, k, x, y + e) - CreatureMesh.frontZ(shape, k, x, y - e)) / (2 * e)
	-- surface z = f(x, y); outward (toward -Z) normal = (dzdx, dzdy, -1) normalised
	local l = math.sqrt(dzdx * dzdx + dzdy * dzdy + 1)
	return dzdx / l, dzdy / l, -1 / l
end

-- Is (x, y, z) inside the body (horns ignored) with a margin, in studs?
function CreatureMesh.inside(shape: any, k: number, x: number, y: number, z: number, margin: number): boolean
	if y < 0 or y > shape.Top * k then
		return false
	end
	local u = solveU(shape, k, y)
	local s, w = profile(shape, u)
	local a, c = shape.Width / 2 * w * k - margin, shape.Depth / 2 * w * k - margin
	if a <= 0 or c <= 0 then
		return false
	end
	return ((x - shape.Lean * s * s * k) / a) ^ 2 + (z / c) ^ 2 < 1
end

-- Horizontal cross-section at height y: half-width a (x), half-depth c (z) and centre x
-- (the lean). For planting things (leaves) on the surface.
function CreatureMesh.radii(shape: any, k: number, y: number): (number, number, number)
	local u = solveU(shape, k, y)
	local s, w = profile(shape, u)
	return shape.Width / 2 * w * k, shape.Depth / 2 * w * k, shape.Lean * s * s * k
end

return CreatureMesh
