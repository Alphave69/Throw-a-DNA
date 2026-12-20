--!strict
-- Pure animation math for Sproutling (no Roblox API; covered by the Lune tests).
-- Walk is a trot: diagonal paws move together. A planted paw moves back relative to the body
-- at exactly the body's speed, so it stays still on the ground (no sliding).
local CreatureConfig = require(script.Parent.Parent.Config.CreatureConfig)

type SproutEmotion = CreatureConfig.SproutEmotion

local SproutAnim = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
SproutAnim.smooth = smooth

-- Emotion between a and b (t clamped to 0..1).
function SproutAnim.mix(a: SproutEmotion, b: SproutEmotion, t: number): SproutEmotion
	t = math.clamp(t, 0, 1)
	local out = {} :: any
	for key, v in a :: any do
		out[key] = lerp(v, (b :: any)[key], t)
	end
	return out
end

-- Phase offset of a paw: front-left with back-right, front-right with back-left.
function SproutAnim.pawPhase(side: number, front: number): number
	return if side * front < 0 then 0 else 0.5
end

-- Paw offset at gait phase p (0..1): forward (along the walk direction) and up, in studs.
-- First half: planted, sliding back under the body by one stride. Second half: lifted and
-- swung forward on an arc.
function SproutAnim.paw(p: number, stride: number, lift: number): (number, number)
	p = p % 1
	if p < 0.5 then
		return stride * (0.5 - p / 0.5), 0
	end
	local s = (p - 0.5) / 0.5
	return stride * (-0.5 + (1 - math.cos(math.pi * s)) / 2), lift * math.sin(math.pi * s)
end

-- Body speed that matches the planted paws: one stride per half period.
function SproutAnim.walkSpeed(stride: number, period: number): number
	return stride / (period * 0.5)
end

-- Body bob (studs, down at mid-stance of each pair) and roll (degrees) at gait phase p.
function SproutAnim.bob(p: number, bob: number, roll: number): (number, number)
	return -bob * (1 + math.cos(4 * math.pi * (p - 0.25))) / 2, roll * math.sin(2 * math.pi * p)
end

-- Curious look-around: every `every` seconds, turn to one side, hold, turn back. -1..1.
function SproutAnim.look(t: number, every: number, duration: number): number
	local tau = t % every
	if tau >= duration then
		return 0
	end
	local dir = if math.floor(t / every) % 2 == 0 then 1 else -1
	return dir * smooth(tau / 0.45) * smooth((duration - tau) / 0.45)
end

-- Lid: eye height multiplier and the vertical shift of its centre (in eye heights) so the
-- lid closes from the top down to `pivot` (share of the eye height below the centre).
function SproutAnim.lid(open: number, pivot: number): (number, number)
	open = math.max(open, 0)
	return math.max(open, 0.04), -pivot * (1 - math.min(open, 1))
end

return SproutAnim
