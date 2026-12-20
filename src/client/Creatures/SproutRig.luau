--!strict
-- Client-side animation of Sproutling built by MutantVisuals (no server work, no physics).
-- Idle: breathing, blinking, crown leaves swaying, small head movements, curious look-arounds.
-- Actions (preview / reveal): Walk (trot in a circle, planted paws do not slide), Happy (joyful
-- hops), Sleep (eyes shut, leaves down, slow breath), Hatch (surprise -> joy -> hops).
-- 7 emotions blend smoothly; the model is never rebuilt. All rigs share one RenderStepped
-- loop; rigs far from the camera are skipped. Ready for free roaming later: move `place`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local CreatureAnim = require(Shared.Creatures.CreatureAnim)
local SproutAnim = require(Shared.Creatures.SproutAnim)

type Emotion = CreatureConfig.SproutEmotion
type Piece = { part: BasePart, mesh: SpecialMesh?, rest: CFrame, size: Vector3, side: number }

export type Rig = {
	model: Model,
	setEmotion: (self: Rig, name: string) -> (),
	play: (self: Rig, action: string) -> (),
	currentAction: (self: Rig) -> string,
	setPivot: (self: Rig, cf: CFrame) -> (),
	destroy: (self: Rig) -> (),
}

type Eye = { eye: Piece, iris: Piece, pupil: Piece, shines: { Piece }, lash: Piece }
type Crown = { pieces: { Piece }, hinge: Vector3, axis: Vector3 }

type RigImpl = Rig & {
	cfg: any,
	k: number,
	base: number, -- body bottom height: squash and head turns pivot here
	place: CFrame, -- where the creature stands (world, on the ground)
	home: CFrame,
	circle: number,
	body: Piece,
	rigid: { Piece }, -- face patch: moves with the head
	leaves: { Piece }, -- leaf rings and sprouts: move with the head, sway with steps
	eyes: { [number]: Eye },
	brows: { [number]: { piece: Piece, low: CFrame, high: CFrame } },
	mouth: { [number]: Piece },
	mouthOpen: Piece?,
	mouthFrame: CFrame,
	crown: { [number]: Crown },
	paws: { { piece: Piece, front: number } },
	from: Emotion,
	to: Emotion,
	blendStart: number,
	baseEmotion: string,
	act: string,
	actStart: number,
	joy: boolean,
	hopStart: number?,
	hopsLeft: number,
	hopCfg: any,
	walk: number,
	sleep: number,
	gait: number,
	breath: number,
	born: number,
	last: number,
	parts: { BasePart },
	cframes: { CFrame },
}

local SproutRig = {}
local active: { [RigImpl]: boolean } = {}
local loop: RBXScriptConnection? = nil

local function piece(p: BasePart, pivot: CFrame): Piece
	return { part = p, mesh = p:FindFirstChildOfClass("SpecialMesh"), rest = pivot:ToObjectSpace(p.CFrame), size = p.Size, side = (p:GetAttribute("Side") :: number?) or 1 }
end

local function blendTo(self: RigImpl, target: Emotion, now: number)
	self.from = SproutAnim.mix(self.from, self.to, (now - self.blendStart) / self.cfg.Anim.EmotionBlend)
	self.to = target
	self.blendStart = now
end

local function hops(self: RigImpl, n: number, height: number, now: number)
	self.hopCfg = table.clone(self.cfg.Anim.Hop)
	self.hopCfg.Height = height
	self.hopsLeft = n
	self.hopStart = now
end

local function finishAction(self: RigImpl, now: number)
	self.act = "Idle"
	blendTo(self, CreatureConfig.SproutEmotions[self.baseEmotion], now)
end

local function update(self: RigImpl, now: number)
	local A = self.cfg.Anim
	local W, Sl = A.Walk, A.Sleep
	local k = self.k
	local dt = math.clamp(now - self.last, 0, 0.1)
	self.last = now
	local t = now - self.born

	-- Action timeline.
	if self.act == "Hatch" and not self.joy and now - self.actStart >= A.HatchSurprise then
		self.joy = true
		blendTo(self, CreatureConfig.SproutEmotions.Happy, now)
		hops(self, A.HatchHops, A.HatchHeight, now)
	end
	local hopping = self.hopStart ~= nil

	-- Smooth in/out of walking and sleeping.
	local walkTarget = if self.act == "Walk" then 1 else 0
	local sleepTarget = if self.act == "Sleep" then 1 else 0
	self.walk += (walkTarget - self.walk) * math.min(1, dt / W.Blend)
	self.sleep += (sleepTarget - self.sleep) * math.min(1, dt / Sl.Blend)
	local walk, sleep = self.walk, self.sleep

	-- Breathing: a continuous phase, so slowing down for sleep never jumps.
	local period = A.BreathPeriod + (Sl.BreathPeriod - A.BreathPeriod) * sleep
	local amount = A.BreathAmount + (Sl.BreathAmount - A.BreathAmount) * sleep
	self.breath = (self.breath + dt / period) % 1
	local squash = 1 + amount * math.sin(self.breath * 2 * math.pi)

	-- Hops.
	local hop = 0
	if self.hopStart then
		local s, h, done = CreatureAnim.jump(now - self.hopStart, self.hopCfg)
		squash *= s
		hop = h * k
		if done then
			self.hopsLeft -= 1
			self.hopStart = if self.hopsLeft > 0 then now else nil
			if not self.hopStart and (self.act == "Happy" or self.act == "Hatch") then
				finishAction(self, now + 0.6) -- keep smiling a moment, then back to the chosen face
			end
		end
	end

	-- Walk: trot around a circle to the creature's right; the body moves exactly as fast as
	-- the planted paws slide back, so they stay still on the ground.
	local radius = W.Radius * k
	if walk > 0.001 then
		self.gait = (self.gait + dt / W.Period) % 1
		local dist = SproutAnim.walkSpeed(W.Stride * k, W.Period) * walk * dt
		self.circle += dist / radius
		local h = self.home
		local centre = h.Position + h.RightVector * radius
		local th = self.circle
		local pos = centre + (h.RightVector * math.cos(th) + h.LookVector * -math.sin(th)) * radius
		local fwd = h.RightVector * -math.sin(th) + h.LookVector * -math.cos(th)
		self.place = CFrame.lookAt(pos, pos + fwd)
	end
	local bobY, gaitRoll = SproutAnim.bob(self.gait, W.Bob * k, W.Roll)

	-- Face.
	local e = SproutAnim.mix(self.from, self.to, (now - self.blendStart) / A.EmotionBlend)
	if sleep > 0.001 then
		e = SproutAnim.mix(e, CreatureConfig.SproutEmotions.Sleepy, sleep)
	end
	local look = SproutAnim.look(t, A.LookEvery, A.LookTime) * (1 - walk) * (1 - sleep) * (if hopping then 0 else 1)
	local idle = 1 - sleep
	local yaw = math.rad(look * A.LookYaw)
	local pitch = math.rad(e.HeadPitch + A.HeadBob * math.sin(t * 2 * math.pi / 3.7) * idle)
	local roll = math.rad(e.HeadRoll + A.HeadBob * 0.6 * math.sin(t * 2 * math.pi / 5.3) * idle + gaitRoll * walk)
	local root = self.place * CFrame.new(0, hop + bobY * walk - Sl.Sink * k * sleep, 0)
	local b = self.base
	local head = root * CFrame.new(0, b, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll) * CFrame.new(0, -b, 0)
	local w = 1 / math.sqrt(squash)

	local parts, cframes = self.parts, self.cframes
	table.clear(parts)
	table.clear(cframes)
	local function put(p: BasePart, cf: CFrame)
		table.insert(parts, p)
		table.insert(cframes, cf)
	end
	local function sq(p: Vector3): Vector3
		return Vector3.new(p.X * w, b + (p.Y - b) * squash, p.Z * w)
	end
	local function follow(rest: CFrame): CFrame
		return head * CFrame.new(sq(rest.Position)) * rest.Rotation
	end

	-- Body: stretched around its bottom (mesh body: part size; fallback: mesh scale).
	local bm = self.body.mesh
	if bm then
		bm.Scale = Vector3.new(w, squash, w)
	else
		self.body.part.Size = self.body.size * Vector3.new(w, squash, w)
	end
	put(self.body.part, follow(self.body.rest))
	for _, pc in self.rigid do
		put(pc.part, follow(pc.rest))
	end
	-- Leaf rings sway a little with the steps and the landing.
	local cy = Vector3.new(0, b + 0.6 * k, 0)
	local sway = CFrame.new(cy) * CFrame.Angles(math.rad(W.LeafSwing * 0.35 * math.sin(self.gait * 4 * math.pi) * walk), 0, math.rad(gaitRoll * 0.5 * walk)) * CFrame.new(-cy)
	for _, pc in self.leaves do
		put(pc.part, head * sway * CFrame.new(sq(pc.rest.Position)) * pc.rest.Rotation)
	end

	-- Eyes: the lid closes from the top; eyes lead the look-around.
	local blink = CreatureAnim.blink(t, A.BlinkEvery, A.BlinkTime)
	local open = e.EyeOpen * blink * (1 - sleep)
	local scaleY, shift = SproutAnim.lid(open, 0.35)
	local lookX = e.LookX + look * A.LookEyes
	for _, f in self.eyes do
		local eyeH = f.eye.size.Y
		local eyeCf = follow(f.eye.rest)
		local lidCf = eyeCf * CFrame.new(0, shift * eyeH, 0)
		local shut = open < 0.1
		local eyeMesh, irisMesh, pupilMesh = f.eye.mesh :: SpecialMesh, f.iris.mesh :: SpecialMesh, f.pupil.mesh :: SpecialMesh
		eyeMesh.Scale = Vector3.new(1, scaleY, 1)
		f.eye.part.Transparency = if shut then 1 else 0
		put(f.eye.part, lidCf)
		-- iris and pupil: never taller than the open part of the eye
		local relIris = f.eye.rest:ToObjectSpace(f.iris.rest)
		local irisY = math.min(e.Pupil, scaleY * eyeH / f.iris.size.Y * 0.92)
		irisMesh.Scale = Vector3.new(e.Pupil, math.max(irisY, 0.04), 1)
		local irisCf = lidCf * CFrame.new(relIris.X + lookX * k, relIris.Y + e.LookY * k, relIris.Z) * relIris.Rotation
		f.iris.part.Transparency = if shut then 1 else 0
		put(f.iris.part, irisCf)
		local relPupil = f.iris.rest:ToObjectSpace(f.pupil.rest)
		pupilMesh.Scale = Vector3.new(e.Pupil, math.max(math.min(e.Pupil, irisY), 0.04), 1)
		f.pupil.part.Transparency = if shut then 1 else 0
		put(f.pupil.part, irisCf * relPupil)
		for _, s in f.shines do
			local rel = f.iris.rest:ToObjectSpace(s.rest)
			s.part.Transparency = if open < 0.45 then 1 else 0
			put(s.part, irisCf * CFrame.new(rel.X * e.Pupil, rel.Y * math.min(1, irisY), rel.Z) * rel.Rotation)
		end
		f.lash.part.Transparency = if open < 0.2 then 0 else 1
		put(f.lash.part, follow(f.lash.rest))
	end

	-- Brows slide between their Low and High frames on the face and tilt.
	local B = self.cfg.Brow
	for side, br in self.brows do
		local v = e.BrowY - side * e.BrowAsym
		local rel = if v < 0 then br.piece.rest:Lerp(br.low, math.min(1, v / B.Raise[1])) else br.piece.rest:Lerp(br.high, math.min(1, v / B.Raise[2]))
		put(br.piece.part, follow(rel * CFrame.Angles(0, 0, -side * math.rad(e.BrowAngle))))
	end

	-- Mouth: two pieces bend into a smile or frown; the "o" opens below.
	local M = self.cfg.Mouth
	local len = M.Segment[1] * k * e.MouthWidth
	local a = math.rad(M.Angle) * e.MouthCurve
	for side, pc in self.mouth do
		local mesh = pc.mesh :: SpecialMesh
		mesh.Scale = Vector3.new(math.max(len / pc.size.X, 0.01), 1, 1)
		pc.part.Transparency = if e.MouthWidth < 0.08 then 1 else 0
		local rel = self.mouthFrame * CFrame.new(side * len / 2 * math.cos(a), len / 2 * math.sin(a), 0) * CFrame.Angles(0, 0, side * a)
		put(pc.part, follow(rel))
	end
	local mo = self.mouthOpen
	if mo then
		local mesh = mo.mesh :: SpecialMesh
		local o = math.max(e.MouthOpen, 0.01)
		mesh.Scale = Vector3.new(o, o, 1)
		mo.part.Transparency = if e.MouthOpen < 0.06 then 1 else 0
		put(mo.part, follow(mo.rest))
	end

	-- Crown leaves turn around their base: emotion, sway, steps, happy wiggle, sleepy droop.
	for side, c in self.crown do
		local deg = e.LeafLift + (if side < 0 then e.LeafAsym else 0)
		deg += A.LeafSway * math.sin(2 * math.pi * t / A.LeafPeriod + side * 0.9) * (1 - 0.6 * sleep)
		deg += W.LeafSwing * math.sin(self.gait * 4 * math.pi + side) * walk
		if hopping then
			deg += A.HappyWiggle * math.sin(t * 2 * math.pi * 3 + side)
		end
		deg += Sl.Droop * sleep
		local rot = CFrame.fromAxisAngle(c.axis, math.rad(deg)) * CFrame.fromAxisAngle(Vector3.zAxis, math.rad(-side * e.LeafSpread))
		local hingeCf = head * CFrame.new(sq(c.hinge)) * rot * CFrame.new(-c.hinge)
		for _, pc in c.pieces do
			put(pc.part, hingeCf * pc.rest)
		end
	end

	-- Paws: on the ground (not with the head); stepping while walking, carried along by hops.
	local feet = self.place * CFrame.new(0, hop, 0)
	for _, p in self.paws do
		local rest = p.piece.rest
		local scale = math.abs(rest.X - radius) / radius -- outer paws take longer strides
		local fwd, up = SproutAnim.paw(self.gait + SproutAnim.pawPhase(p.piece.side, p.front), W.Stride * k * scale, W.Lift * k)
		put(p.piece.part, feet * CFrame.new(rest.X, rest.Y + up * walk, rest.Z - fwd * walk) * rest.Rotation)
	end

	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function step()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	for rig in active do
		if not rig.model.Parent then
			continue
		end
		if camera and (camera.CFrame.Position - rig.place.Position).Magnitude > rig.cfg.Anim.CullDistance * math.max(1, rig.k) then
			rig.last = now
			continue
		end
		update(rig, now)
	end
end

-- The model must be in its rest pose (as built) when the rig is created; it may already be
-- moved with PivotTo.
function SproutRig.new(model: Model): Rig
	assert(model:GetAttribute("Rig") == "Sprout", "not a Sproutling model")
	local cfg = assert(CreatureConfig.Models[model:GetAttribute("Model") :: string], "unknown creature model") :: any
	local k = (model:GetAttribute("Scale") :: number?) or 1
	local pivot = model:GetPivot()
	local now = os.clock()
	local neutral = CreatureConfig.SproutEmotions.Neutral
	local self = {
		model = model,
		cfg = cfg,
		k = k,
		base = -cfg.Body.Sink * k,
		place = pivot,
		home = pivot,
		circle = math.pi,
		rigid = {},
		leaves = {},
		eyes = {},
		brows = {},
		mouth = {},
		mouthFrame = (model:GetAttribute("MouthFrame") :: CFrame?) or CFrame.identity,
		crown = {},
		paws = {},
		from = neutral,
		to = neutral,
		blendStart = now,
		baseEmotion = "Neutral",
		act = "Idle",
		actStart = now,
		joy = false,
		hopStart = nil,
		hopsLeft = 0,
		hopCfg = cfg.Anim.Hop,
		walk = 0,
		sleep = 0,
		gait = 0,
		breath = 0,
		born = now,
		last = now,
		parts = {},
		cframes = {},
	} :: any
	local eyes: { [number]: any } = {}
	local function eyeOf(side: number): any
		eyes[side] = eyes[side] or { shines = {} }
		return eyes[side]
	end
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local role = p:GetAttribute("Role")
		local pc = piece(p, pivot)
		if role == "Body" then
			self.body = pc
		elseif role == "Face" then
			table.insert(self.rigid, pc)
		elseif role == "Leaves" then
			table.insert(self.leaves, pc)
		elseif role == "Crown" then
			local c = self.crown[pc.side]
			if not c then
				c = { pieces = {}, hinge = p:GetAttribute("Hinge") :: Vector3, axis = p:GetAttribute("Axis") :: Vector3 }
				self.crown[pc.side] = c
			end
			table.insert(c.pieces, pc)
		elseif role == "Eye" then
			eyeOf(pc.side).eye = pc
		elseif role == "Iris" then
			eyeOf(pc.side).iris = pc
		elseif role == "Pupil" then
			eyeOf(pc.side).pupil = pc
		elseif role == "Shine" then
			table.insert(eyeOf(pc.side).shines, pc)
		elseif role == "Lash" then
			eyeOf(pc.side).lash = pc
		elseif role == "Brow" then
			self.brows[pc.side] = { piece = pc, low = p:GetAttribute("BrowLow") :: CFrame, high = p:GetAttribute("BrowHigh") :: CFrame }
		elseif role == "Mouth" then
			self.mouth[pc.side] = pc
		elseif role == "MouthOpen" then
			self.mouthOpen = pc
		elseif role == "Paw" then
			table.insert(self.paws, { piece = pc, front = (p:GetAttribute("Front") :: number?) or 1 })
		end
	end
	for side, f in eyes do
		if f.eye and f.iris and f.pupil and f.lash then
			self.eyes[side] = f
		end
	end
	assert(self.body, "Sproutling has no body")
	setmetatable(self, { __index = SproutRig })
	active[self] = true
	if not loop then
		loop = RunService.RenderStepped:Connect(step)
	end
	return self
end

-- The resting face (Neutral, Happy, ...). Actions take over the face while they play.
function SproutRig.setEmotion(self: RigImpl, name: string)
	local target = CreatureConfig.SproutEmotions[name]
	if not target then
		return
	end
	self.baseEmotion = name
	if self.act == "Idle" or self.act == "Walk" or self.act == "Sleep" then
		blendTo(self, target, os.clock())
	end
end

-- Idle, Walk, Happy, Sleep or Hatch.
function SproutRig.play(self: RigImpl, action: string)
	local now = os.clock()
	local A = self.cfg.Anim
	self.act = action
	self.actStart = now
	self.joy = false
	if action == "Happy" then
		blendTo(self, CreatureConfig.SproutEmotions.Happy, now)
		hops(self, A.HappyHops, A.Hop.Height, now)
	elseif action == "Hatch" then
		blendTo(self, CreatureConfig.SproutEmotions.Surprised, now)
	elseif action == "Walk" or action == "Sleep" or action == "Idle" then
		blendTo(self, CreatureConfig.SproutEmotions[self.baseEmotion], now)
	else
		self.act = "Idle"
	end
end

function SproutRig.currentAction(self: RigImpl): string
	return self.act
end

-- Stand somewhere else (the walk circle starts from here).
function SproutRig.setPivot(self: RigImpl, cf: CFrame)
	self.place = cf
	self.home = cf
	self.circle = math.pi
end

function SproutRig.destroy(self: RigImpl)
	active[self] = nil
	if next(active) == nil and loop then
		loop:Disconnect()
		loop = nil
	end
end

return SproutRig
