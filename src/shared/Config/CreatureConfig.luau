--!strict
-- Hand-made creature models (Phase 1.3+). Pure data: sizes in studs at the Normal size tier,
-- y = 0 is the ground, the face looks along -Z. Mutants without an entry here keep the
-- placeholder archetype model (MutantVisuals).
-- Scale reference: a default R15 character is ~5.5 studs tall, hips at ~2.6.

export type Emotion = {
	EyeOpen: number, -- eye height multiplier (1 = rest)
	Pupil: number, -- iris size multiplier
	LookY: number, -- iris shift up/down (studs)
	BrowY: number, -- brow shift up/down (studs)
	BrowAngle: number, -- degrees; + lifts the inner ends (sad/worried), - lowers them (angry)
	Closed: number, -- 0..1; above 0.5 the eyes become happy "^" arcs
}

local EMOTIONS: { [string]: Emotion } = {
	Neutral = { EyeOpen = 1, Pupil = 1, LookY = 0, BrowY = 0, BrowAngle = 0, Closed = 0 },
	Happy = { EyeOpen = 1, Pupil = 1, LookY = 0, BrowY = 0.1, BrowAngle = 6, Closed = 1 },
	Surprised = { EyeOpen = 1.12, Pupil = 0.78, LookY = 0, BrowY = 0.17, BrowAngle = 4, Closed = 0 },
	Angry = { EyeOpen = 0.82, Pupil = 1, LookY = -0.02, BrowY = -0.07, BrowAngle = -24, Closed = 0 },
	Sad = { EyeOpen = 0.84, Pupil = 1.06, LookY = -0.06, BrowY = 0.03, BrowAngle = 22, Closed = 0 },
	Confident = { EyeOpen = 0.58, Pupil = 1, LookY = 0, BrowY = -0.03, BrowAngle = -7, Closed = 0 },
}

local BabySlime = {
	Name = "Baby Slime",
	-- Body: one ellipsoid, its bottom sunk slightly into the ground for a soft flat base.
	Body = { Width = 2.6, Depth = 2.35, Top = 2.0, Sink = 0.1, Transparency = 0.18, Material = "SmoothPlastic", Reflectance = 0.05 },
	-- Eyes sit on the front surface at (±X, Y); Size = sclera ellipsoid; Embed = how far the
	-- centre sits behind the body surface; Yaw = outward turn of each eye (degrees).
	Eye = { X = 0.47, Y = 1.05, Size = { 0.72, 0.84, 0.38 }, Embed = 0.09, Yaw = 12, Iris = { 0.5, 0.6, 0.18 }, IrisInset = 0.04 },
	Shine = { Big = 0.19, Small = 0.09 }, -- eye highlights (Neon, no light)
	HappyArc = { Length = 0.36, Thickness = 0.09, Angle = 32 },
	Brow = { X = 0.47, Gap = 0.07, Size = { 0.46, 0.13, 0.16 }, Embed = 0.02 },
	Horn = { X = 0.45, Size = { 0.36, 0.58, 0.36 }, Embed = 0.12, Tilt = 14 },
	-- DNA helix inside the lower belly: Levels rungs, two strands of balls.
	Dna = { Center = { 0, 0.55, -0.55 }, Height = 0.5, Radius = 0.17, Levels = 4, Ball = 0.14, Rung = 0.065 },
	Bubbles = { { -0.95, 0.55, -0.45, 0.17 }, { 1.0, 0.75, 0.1, 0.13 }, { -0.4, 1.45, 0.6, 0.12 }, { 0.55, 0.5, 0.75, 0.15 } },
	-- Glossy highlight on the upper-left of the body: direction from the body centre, size.
	Gloss = { Dir = { 0.5, 0.62, -0.6 }, Size = { 0.46, 0.22, 0.06 }, SmallSize = { 0.16, 0.12, 0.05 }, Transparency = 0.35 },
	Light = { Brightness = 0.9, Range = 7 }, -- one soft PointLight, no shadows
	Colors = {
		Body = "#86E01F",
		Glow = "#B6FF3B",
		Core = "#F2FF8A",
		Brow = "#2A6A0C",
		Iris = "#151528",
		Bubble = "#EFFFC8",
		White = "#FFFFFF",
	},
	Anim = {
		PulsePeriod = 1.8, -- idle breathing
		PulseAmount = 0.03,
		BlinkEvery = 3.6, -- seconds between blinks
		BlinkTime = 0.16,
		HornSway = 7, -- degrees
		HornPeriod = 2.4,
		DnaSpin = 0.25, -- helix turns per second around its own axis
		EmotionBlend = 0.22, -- seconds to blend between emotions
		-- Jump: anticipation squash, air with stretch, springy landing.
		Jump = { Anticipate = 0.16, Air = 0.42, Land = 0.6, Height = 1.6, Squash = 0.22, Stretch = 0.2, LandSquash = 0.3, Wobble = 16, Damping = 5 },
		CullDistance = 120, -- rigs farther than this from the camera are not animated
	},
}

return {
	Emotions = EMOTIONS,
	EmotionOrder = { "Neutral", "Happy", "Surprised", "Angry", "Sad", "Confident" },
	Models = { BabySlime = BabySlime },
	-- Mutant id -> model. Ids are save data: never rename them.
	ByMutantId = { SproutValley_Blob = "BabySlime" } :: { [string]: string },
	-- Studio-only preview stand (client side, not replicated, not in live servers).
	Preview = { Enabled = true, Position = { 20, 0, 86 }, Model = "BabySlime" },
}
