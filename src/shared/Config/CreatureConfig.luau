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

-- Sproutling face (Phase 1.3.3): eyes, lids, brows, a small mouth and the crown leaves.
export type SproutEmotion = {
	EyeOpen: number, -- lid opening (1 = rest; the lid closes from the top)
	Pupil: number, -- iris/pupil size multiplier
	LookX: number, -- iris shift right/left (studs, + = viewer's right)
	LookY: number, -- iris shift up/down (studs)
	BrowY: number, -- brow shift up/down (studs)
	BrowAngle: number, -- degrees; + lifts the inner ends (sad/worried), - lowers them (angry)
	BrowAsym: number, -- studs; + raises the left brow and lowers the right (curious)
	MouthCurve: number, -- -1 frown .. 1 smile
	MouthWidth: number, -- 0..1 length of the mouth line (0 hides it)
	MouthOpen: number, -- 0..1 size of the open mouth
	LeafLift: number, -- degrees; crown leaves perk up (+) or droop (-)
	LeafSpread: number, -- degrees outward
	LeafAsym: number, -- degrees of extra lift on the left leaf (curious)
	HeadRoll: number, -- degrees, head tilt to the side
	HeadPitch: number, -- degrees, + looks up
}

local function sproutEmotion(t: { [string]: number }): SproutEmotion
	local e = { EyeOpen = 1, Pupil = 1, LookX = 0, LookY = 0, BrowY = 0, BrowAngle = 0, BrowAsym = 0, MouthCurve = 0.35, MouthWidth = 0.75, MouthOpen = 0, LeafLift = 0, LeafSpread = 0, LeafAsym = 0, HeadRoll = 0, HeadPitch = 0 }
	local fields = e :: any
	for key, v in t do
		assert(fields[key] ~= nil, "unknown emotion field " .. key)
		fields[key] = v
	end
	return e
end

local SPROUT_EMOTIONS: { [string]: SproutEmotion } = {
	Neutral = sproutEmotion({}),
	Happy = sproutEmotion({ EyeOpen = 0.8, Pupil = 1.08, LookY = 0.01, BrowY = 0.06, BrowAngle = 6, MouthCurve = 1, MouthWidth = 1, MouthOpen = 0.6, LeafLift = 14, LeafSpread = 10, HeadPitch = 4 }),
	Curious = sproutEmotion({ EyeOpen = 1.1, Pupil = 1.15, LookX = 0.05, LookY = 0.02, BrowY = 0.03, BrowAsym = 0.07, MouthCurve = 0.1, MouthWidth = 0.35, MouthOpen = 0.3, LeafLift = 8, LeafAsym = 14, HeadRoll = 12, HeadPitch = 3 }),
	Surprised = sproutEmotion({ EyeOpen = 1.22, Pupil = 0.72, BrowY = 0.12, BrowAngle = 4, MouthCurve = 0, MouthWidth = 0, MouthOpen = 1, LeafLift = 24, LeafSpread = 18, HeadPitch = 5 }),
	Angry = sproutEmotion({ EyeOpen = 0.72, Pupil = 0.9, LookY = -0.01, BrowY = -0.05, BrowAngle = -24, MouthCurve = -0.5, MouthWidth = 0.85, MouthOpen = 0.12, LeafLift = -6, LeafSpread = -12, HeadPitch = -5 }),
	Sad = sproutEmotion({ EyeOpen = 0.82, Pupil = 1.15, LookY = -0.04, BrowY = 0.02, BrowAngle = 22, MouthCurve = -0.85, MouthWidth = 0.65, LeafLift = -32, LeafSpread = 6, HeadRoll = -4, HeadPitch = -7 }),
	Sleepy = sproutEmotion({ EyeOpen = 0.3, LookY = -0.03, BrowY = -0.02, BrowAngle = 6, MouthCurve = 0.05, MouthWidth = 0.35, MouthOpen = 0.22, LeafLift = -20, LeafSpread = 4, HeadRoll = 6, HeadPitch = -4 }),
}

-- Leaves: Count leaves spread from azimuth From to To (degrees: 0 = +X, 90 = back, -90 = face),
-- planted Inset studs inside the body surface at height Y, pointing out at Elevation degrees.
-- Bend curls the leaf along its length toward its top face (+) or away (-); Cup lifts the
-- edges; Bands split the leaf (0..1 along its length) into colour bands (Colors keys).
export type LeafRing = {
	Count: number,
	From: number,
	To: number,
	Y: number,
	Inset: number,
	Elevation: number,
	Length: number,
	Width: number,
	Thick: number,
	Bend: number,
	Cup: number,
	Wave: number,
	Twist: number,
	Bands: { number },
	Colors: { string },
}

local Sproutling = {
	Name = "Sproutling",
	Rig = "Sprout",
	-- Round organic body raised on four short paws (CreatureMesh, no horns): a negative Sink
	-- puts the bottom of the body Lift studs above the ground.
	Body = {
		Width = 2.0,
		Depth = 1.85,
		Top = 2.0,
		Sink = -0.24,
		BaseFlatten = 0.85,
		Roundness = 0.9,
		Taper = 0.16,
		TaperPower = 1.5,
		Lean = -0.04, -- crown leans a little to -X (asymmetry)
		BackBulge = 0.06,
		BulgeAngle = 1.1, -- back-right; never on the face
		Horn = { At = 0.9, Phi = 0, Radius = 0.2, Length = 0, Tilt = 0, Forward = 0 }, -- no horns
		Rings = 22,
		Segments = 32,
	},
	Material = "Plastic", -- matte; eyes stay SmoothPlastic, reflections Neon
	-- Cream face: an ellipsoid set into the body front, Proud studs out at its centre.
	Face = { Y = 1.1, Size = { 1.56, 1.12, 0.56 }, Proud = 0.045 },
	-- Eyes on the face at (±X, Y). Sclera Size, Embed = centre behind the face surface.
	-- The big amber-brown iris fills most of the eye; a dark pupil; flat reflections.
	Eye = { X = 0.36, Y = 1.2, Size = { 0.5, 0.6, 0.22 }, Embed = 0.075, Iris = { 0.42, 0.5, 0.08 }, Pupil = { 0.2, 0.26, 0.05 }, Lash = { 0.42, 0.05, 0.06 } },
	Shine = { Big = 0.13, Small = 0.06, Depth = 0.015 },
	Brow = { X = 0.37, Gap = 0.07, Size = { 0.3, 0.075, 0.1 }, Embed = 0.03, Raise = { -0.08, 0.15 } },
	-- Small mouth: a two-piece line that bends into a smile or frown, and an open "o".
	Mouth = { Y = 0.8, Segment = { 0.14, 0.042, 0.06 }, Angle = 30, Open = { 0.17, 0.15, 0.08 }, Embed = 0.012 }, -- centre under the face, front 0.018 out
	-- Paws: x, z of the front and back pair (y from the size, slightly sunk into the ground).
	Paw = { Size = { 0.46, 0.46, 0.52 }, Front = { 0.42, -0.38 }, Back = { 0.46, 0.38 }, Sink = 0.02 },
	Leaves = {
		-- Copper-red skirt low around the sides and back.
		Lower = { Count = 9, From = -50, To = 230, Y = 0.5, Inset = 0.12, Elevation = -14, Length = 0.95, Width = 0.42, Thick = 0.06, Bend = 38, Cup = 0.28, Wave = 0.05, Twist = 0, Bands = { 0.67 }, Colors = { "Copper", "CopperTip" } } :: LeafRing,
		-- Orange leaves with golden tips, higher, between the lower ones, framing the face.
		Upper = { Count = 7, From = -22, To = 202, Y = 0.92, Inset = 0.1, Elevation = 22, Length = 0.82, Width = 0.36, Thick = 0.055, Bend = 32, Cup = 0.3, Wave = 0.05, Twist = 0, Bands = { 0.5, 0.75 }, Colors = { "Leaf", "LeafMid", "LeafTip" } } :: LeafRing,
		-- Two big leaves on the crown (animated; with veins). Base = x, y, z of the leaf base.
		Crown = {
			{ Side = -1, Base = { -0.12, 1.9, 0.06 }, Azimuth = 165, Elevation = 55, Length = 1.2, Width = 0.5, Twist = 55 },
			{ Side = 1, Base = { 0.11, 1.9, 0.04 }, Azimuth = 12, Elevation = 62, Length = 1.08, Width = 0.46, Twist = -48 },
		},
		CrownLeaf = { Thick = 0.07, Bend = -30, Cup = 0.32, Wave = 0.04, Bands = { 0.5, 0.75 }, Colors = { "Leaf", "LeafMid", "LeafTip" } },
		Vein = { Width = 0.018, Height = 0.02, Side = 3 }, -- midrib + Side pairs of side veins
		-- Small decorative sprouts: buds on the back of the crown and a curled tendril.
		Buds = {
			{ Base = { -0.3, 1.78, 0.42 }, Azimuth = 120, Elevation = 40, Length = 0.34, Width = 0.17 },
			{ Base = { 0.34, 1.72, 0.4 }, Azimuth = 55, Elevation = 35, Length = 0.28, Width = 0.15 },
		},
		Tendril = { Base = { 0.02, 1.9, 0.2 }, Radius = 0.11, Turns = 1.3, Height = 0.34, Back = 0.12, Thick = 0.035 },
		Jitter = { Angle = 6, Length = 0.08, Elevation = 6 }, -- deterministic per leaf: no two alike
	},
	Colors = {
		Body = "#F5862A", -- saturated orange
		Face = "#FFE3BE", -- warm cream
		Leaf = "#E8691C", -- leaf base, deeper than the body
		LeafMid = "#F49A2A",
		LeafTip = "#FFCC45", -- golden-yellow tips
		Copper = "#B2462A", -- lower leaves
		CopperTip = "#CB6236",
		Vein = "#C2561A",
		Sprout = "#F2B83F",
		Paw = "#5A3722", -- dark brown
		White = "#FFFDF8",
		Iris = "#B0651E", -- amber-brown
		Pupil = "#2B1608",
		Brow = "#8C4318",
		Mouth = "#5A2615",
		MouthInside = "#7A2E1F",
	},
	Anim = {
		BreathPeriod = 2.4,
		BreathAmount = 0.02,
		BlinkEvery = 3.2,
		BlinkTime = 0.15,
		LeafSway = 4, -- degrees, idle sway of the crown leaves
		LeafPeriod = 2.8,
		HeadBob = 2, -- degrees, idle head movement
		LookEvery = 7, -- seconds between curious look-arounds
		LookTime = 2.4,
		LookYaw = 22, -- degrees
		LookEyes = 0.05, -- studs of iris shift while looking around
		EmotionBlend = 0.25,
		-- Trot: diagonal paws together; Stride and Lift in studs at Normal size. The body moves
		-- Stride per half Period, so planted paws do not slide.
		Walk = { Period = 0.62, Stride = 0.36, Lift = 0.16, Bob = 0.05, Roll = 4, Radius = 2.4, LeafSwing = 7, Blend = 0.25 },
		Hop = { Anticipate = 0.12, Air = 0.34, Land = 0.4, Height = 0.75, Squash = 0.16, Stretch = 0.14, LandSquash = 0.18, Wobble = 14, Damping = 6 },
		HappyHops = 3,
		HappyWiggle = 12, -- degrees of crown leaf wiggle while happy-hopping
		HatchSurprise = 0.9, -- seconds of surprise before the celebration
		HatchHops = 3,
		HatchHeight = 1.15, -- celebration hops are higher
		Sleep = { BreathPeriod = 3.6, BreathAmount = 0.04, Droop = -18, Sink = 0.05, Blend = 0.8 },
		CullDistance = 120,
	},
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
	SproutEmotions = SPROUT_EMOTIONS,
	SproutEmotionOrder = { "Neutral", "Happy", "Curious", "Surprised", "Angry", "Sad", "Sleepy" },
	SproutActions = { "Idle", "Walk", "Happy", "Sleep", "Hatch" },
	Models = { BabySlime = BabySlime, Sproutling = Sproutling },
	-- Mutant id -> model. Ids are save data: never rename them.
	ByMutantId = { SproutValley_Blob = "BabySlime", SproutValley_Hopper = "Sproutling" } :: { [string]: string },
	-- Studio-only preview stand (client side, not replicated, not in live servers).
	-- Models: the switch order; the first one is shown first.
	Preview = { Enabled = true, Position = { 18.5, 0.4, 40 }, Model = "Sproutling", Models = { "Sproutling", "BabySlime" } },
}
