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
	-- Body: one organic drop (CreatureMesh): wide soft base, gentle taper, round crown, slight
	-- lean and back bulge, horns grown out of the surface. Width/Depth = base size, Top = crown.
	Body = {
		Width = 2.5,
		Depth = 2.2,
		Top = 2.05,
		Sink = 0.1, -- bottom sunk into the ground for a soft contact
		BaseFlatten = 0.6, -- < 1 flattens the lower half
		Roundness = 0.8, -- < 1 makes the sides fuller
		Taper = 0.4, -- how much narrower the crown is than the base
		TaperPower = 1.6,
		Lean = 0.05, -- crown leans a little to +X (asymmetry)
		BackBulge = 0.05,
		BulgeAngle = 2.07, -- back-left; never on the face
		Horn = { At = 0.9, Phi = -0.25, Radius = 0.2, Length = 0.5, Tilt = 22, Forward = 0 },
		Rings = 30,
		Segments = 44,
		Transparency = 0.12,
		Material = "SmoothPlastic",
		Reflectance = 0,
		-- Optional uploaded copy of the body mesh (see TASKS: import BabySlime.obj). Empty = build
		-- the mesh in the game (EditableMesh), and if that is not allowed, an ellipsoid body.
		MeshAssetId = "",
	},
	-- Ellipsoid horns, only for the ellipsoid fallback body.
	FallbackHorn = { X = 0.45, Size = { 0.34, 0.52, 0.34 }, Embed = 0.12, Tilt = 18 },
	-- Eyes sit in the front surface at (±X, Y); Size = sclera ellipsoid; Embed = how far the
	-- centre sits behind the body surface (most of the eye is inside: only a soft bulge shows).
	Eye = { X = 0.45, Y = 1.15, Size = { 0.7, 0.82, 0.3 }, Embed = 0.07, Yaw = 12, Iris = { 0.48, 0.58, 0.1 }, IrisInset = 0.04 },
	Shine = { Big = 0.17, Small = 0.08, Depth = 0.02 }, -- flat light reflections on the iris
	HappyArc = { Length = 0.36, Thickness = 0.08, Angle = 32 },
	Brow = { X = 0.45, Gap = 0.08, Size = { 0.44, 0.12, 0.14 }, Embed = 0.035 },
	-- DNA helix in the middle of the body, wrapped in a soft glow.
	Dna = { Center = { 0, 0.88, -0.3 }, Height = 0.56, Radius = 0.17, Levels = 4, Ball = 0.13, Rung = 0.06 },
	CoreGlow = { Size = { 0.85, 1.0, 0.85 }, Transparency = 0.82 },
	-- x, y, z, diameter
	Bubbles = { { -0.7, 0.45, -0.4, 0.14 }, { 0.75, 0.6, 0.05, 0.11 }, { -0.35, 1.35, 0.45, 0.1 }, { 0.45, 0.4, 0.55, 0.13 }, { -0.55, 0.9, 0.2, 0.08 }, { 0.3, 1.55, -0.2, 0.07 } },
	Light = { Brightness = 0.35, Range = 5, MaxRange = 8 }, -- one soft PointLight, no shadows; range capped at any size
	Colors = {
		Body = "#7FD82A",
		Glow = "#C4FF5A",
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
		HornSway = 7, -- degrees (ellipsoid fallback horns only; mesh horns are part of the body)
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
	Preview = { Enabled = true, Position = { 18.5, 0.4, 40 }, Model = "BabySlime" },
}
