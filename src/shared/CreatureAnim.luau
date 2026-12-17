--!strict
-- Pure animation math for creature rigs (no Roblox API, covered by the Lune tests).
-- Squash & stretch: `squash` scales the body height; width and depth get 1/sqrt(squash),
-- so the volume stays the same.
local CreatureConfig = require(script.Parent.Config.CreatureConfig)

type Emotion = CreatureConfig.Emotion

local CreatureAnim = {}

export type Axes = { A: number, B: number, C: number, CY: number, Sink: number }

-- Body ellipsoid semi-axes and centre height for a body config at a scale.
function CreatureAnim.axes(body: { Width: number, Depth: number, Top: number, Sink: number }, scale: number): Axes
	local b = (body.Top + body.Sink) / 2 * scale
	return { A = body.Width / 2 * scale, B = b, C = body.Depth / 2 * scale, CY = b - body.Sink * scale, Sink = body.Sink * scale }
end

-- z of the body's front surface (negative z) at (x, y); 0 outside the silhouette.
function CreatureAnim.frontZ(ax: Axes, x: number, y: number): number
	local k = 1 - (x / ax.A) ^ 2 - ((y - ax.CY) / ax.B) ^ 2
	return -ax.C * math.sqrt(math.max(0, k))
end

-- y of the body's top surface at (x, z).
function CreatureAnim.topY(ax: Axes, x: number, z: number): number
	local k = 1 - (x / ax.A) ^ 2 - (z / ax.C) ^ 2
	return ax.CY + ax.B * math.sqrt(math.max(0, k))
end

-- Point on the body surface in direction (dx, dy, dz) from the body centre, and the outward
-- surface normal there (both as numbers: px, py, pz, nx, ny, nz).
function CreatureAnim.surfaceAlong(ax: Axes, dx: number, dy: number, dz: number): (number, number, number, number, number, number)
	local t = 1 / math.sqrt((dx / ax.A) ^ 2 + (dy / ax.B) ^ 2 + (dz / ax.C) ^ 2)
	local px, py, pz = dx * t, dy * t, dz * t
	local nx, ny, nz = px / ax.A ^ 2, py / ax.B ^ 2, pz / ax.C ^ 2
	local n = math.sqrt(nx * nx + ny * ny + nz * nz)
	return px, py + ax.CY, pz, nx / n, ny / n, nz / n
end

-- Overall height (horn tips) of a slime-type model at a scale.
function CreatureAnim.height(m: any, scale: number): number
	local ax = CreatureAnim.axes(m.Body, scale)
	local h = m.Horn
	local base = CreatureAnim.topY(ax, h.X * scale, 0)
	return base + (h.Size[2] - h.Embed) * scale * math.cos(math.rad(h.Tilt))
end

-- Moves a rest-pose point with the squashed body; the bottom stays on the ground.
function CreatureAnim.squashPoint(x: number, y: number, z: number, squash: number, sink: number): (number, number, number)
	local w = 1 / math.sqrt(squash)
	return x * w, (y + sink) * squash - sink, z * w
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

export type JumpConfig = {
	Anticipate: number,
	Air: number,
	Land: number,
	Height: number,
	Squash: number,
	Stretch: number,
	LandSquash: number,
	Wobble: number,
	Damping: number,
}

function CreatureAnim.jumpDuration(j: JumpConfig): number
	return j.Anticipate + j.Air + j.Land
end

-- Jump pose at time t since the start: squash, hop height, finished.
-- Continuous at every phase change; returns the exact rest pose (1, 0) at the end.
function CreatureAnim.jump(t: number, j: JumpConfig): (number, number, boolean)
	if t <= 0 then
		return 1, 0, false
	end
	if t < j.Anticipate then
		return 1 - j.Squash * math.sin(t / j.Anticipate * math.pi / 2), 0, false
	end
	t -= j.Anticipate
	if t < j.Air then
		local u = t / j.Air
		local h = 4 * j.Height * u * (1 - u)
		if u < 0.15 then
			return lerp(1 - j.Squash, 1 + j.Stretch, u / 0.15), h, false
		end
		return lerp(1 + j.Stretch, 1, math.min(1, (u - 0.15) / 0.45)), h, false
	end
	t -= j.Air
	if t < j.Land then
		return 1 - j.LandSquash * math.exp(-j.Damping * t) * math.sin(j.Wobble * t), 0, false
	end
	return 1, 0, true
end

-- Idle breathing.
function CreatureAnim.pulse(t: number, period: number, amount: number): number
	return 1 + amount * math.sin(t / period * 2 * math.pi)
end

-- Eye openness multiplier for periodic blinking: 1 most of the time, down to 0 mid-blink.
function CreatureAnim.blink(t: number, every: number, duration: number): number
	local phase = t % every
	if phase >= duration then
		return 1
	end
	return math.abs(phase / duration * 2 - 1)
end

-- Horn sway angle in radians.
function CreatureAnim.sway(t: number, degrees: number, period: number): number
	return math.rad(degrees) * math.sin(t / period * 2 * math.pi)
end

function CreatureAnim.blend(a: Emotion, b: Emotion, k: number): Emotion
	k = math.clamp(k, 0, 1)
	return {
		EyeOpen = lerp(a.EyeOpen, b.EyeOpen, k),
		Pupil = lerp(a.Pupil, b.Pupil, k),
		LookY = lerp(a.LookY, b.LookY, k),
		BrowY = lerp(a.BrowY, b.BrowY, k),
		BrowAngle = lerp(a.BrowAngle, b.BrowAngle, k),
		Closed = lerp(a.Closed, b.Closed, k),
	}
end

return CreatureAnim
