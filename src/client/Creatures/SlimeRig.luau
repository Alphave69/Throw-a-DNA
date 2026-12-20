--!strict
-- Client-side animation of a slime model built by MutantVisuals (no server work, no physics).
-- Idle: breathing pulse, blinking, slowly turning DNA (and horn sway on the ellipsoid fallback body). Jump: squash & stretch hop.
-- Emotions blend smoothly by moving eyes, irises and brows; the model is never rebuilt.
-- All rigs share one RenderStepped loop; rigs far from the camera are skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local CreatureAnim = require(Shared.Creatures.CreatureAnim)

type Emotion = CreatureConfig.Emotion

type Piece = { part: BasePart, mesh: SpecialMesh?, rest: CFrame, size: Vector3 }

export type Rig = {
	model: Model,
	pivot: CFrame,
	setEmotion: (self: Rig, name: string) -> (),
	jump: (self: Rig, times: number?) -> (),
	setPivot: (self: Rig, cf: CFrame) -> (),
	isJumping: (self: Rig) -> boolean,
	destroy: (self: Rig) -> (),
}

type RigImpl = Rig & {
	cfg: any,
	k: number,
	ax: CreatureAnim.Axes,
	surf: CreatureAnim.Surface,
	body: Piece,
	followers: { Piece }, -- move with the squashed body, keep their shape (gloss, bubbles)
	eyes: { [number]: { eye: Piece, iris: Piece, shines: { Piece }, arcs: { Piece }, brow: Piece } },
	horns: { { piece: Piece, base: Vector3, rel: CFrame, side: number } },
	dna: { { piece: Piece, rel: CFrame } },
	dnaCenter: Vector3,
	from: Emotion,
	to: Emotion,
	blendStart: number,
	jumpStart: number?,
	jumpsLeft: number,
	born: number,
	parts: { BasePart },
	cframes: { CFrame },
}

local SlimeRig = {}
local active: { [RigImpl]: boolean } = {}
local loop: RBXScriptConnection? = nil

local function piece(p: BasePart, pivot: CFrame): Piece
	return { part = p, mesh = p:FindFirstChildOfClass("SpecialMesh"), rest = pivot:ToObjectSpace(p.CFrame), size = p.Size }
end

local function current(self: RigImpl, now: number): Emotion
	local k = (now - self.blendStart) / self.cfg.Anim.EmotionBlend
	return CreatureAnim.blend(self.from, self.to, k)
end

local function update(self: RigImpl, now: number)
	local A = self.cfg.Anim
	local t = now - self.born
	local squash, hop = CreatureAnim.pulse(t, A.PulsePeriod, A.PulseAmount), 0
	if self.jumpStart then
		local s, h, done = CreatureAnim.jump(now - self.jumpStart, A.Jump)
		squash *= s
		hop = h * self.k
		if done then
			self.jumpsLeft -= 1
			self.jumpStart = if self.jumpsLeft > 0 then now else nil
		end
	end
	local sink = self.ax.Sink
	local base = self.pivot * CFrame.new(0, hop, 0)
	local w = 1 / math.sqrt(squash)
	local parts, cframes = self.parts, self.cframes
	table.clear(parts)
	table.clear(cframes)
	local function put(p: BasePart, cf: CFrame)
		table.insert(parts, p)
		table.insert(cframes, cf)
	end
	local function follow(rest: CFrame): CFrame
		local x, y, z = CreatureAnim.squashPoint(rest.X, rest.Y, rest.Z, squash, sink)
		return base * CFrame.new(x, y, z) * rest.Rotation
	end

	-- Body: stretch it (mesh body: part size; ellipsoid body: mesh scale), bottom stays on the ground.
	local bm = self.body.mesh
	if bm then
		bm.Scale = Vector3.new(w, squash, w)
	else
		self.body.part.Size = self.body.size * Vector3.new(w, squash, w)
	end
	put(self.body.part, follow(self.body.rest))
	for _, f in self.followers do
		put(f.part, follow(f.rest))
	end

	-- Face.
	local e = current(self, now)
	local closed = e.Closed > 0.5
	local open = if closed then 1 else e.EyeOpen * CreatureAnim.blink(t, A.BlinkEvery, A.BlinkTime)
	for side, f in self.eyes do
		local eyeCf = follow(f.eye.rest)
		local eyeMesh, irisMesh = f.eye.mesh :: SpecialMesh, f.iris.mesh :: SpecialMesh
		eyeMesh.Scale = Vector3.new(1, math.max(open, 0.05), 1)
		f.eye.part.Transparency = if closed then 1 else 0
		put(f.eye.part, eyeCf)
		-- Iris: never taller than the (possibly squinting) white of the eye.
		local relIris = f.eye.rest:ToObjectSpace(f.iris.rest)
		local irisY = math.min(e.Pupil, open * f.eye.size.Y / f.iris.size.Y * 0.88)
		irisMesh.Scale = Vector3.new(e.Pupil, math.max(irisY, 0.05), 1)
		f.iris.part.Transparency = if closed then 1 else 0
		local irisCf = eyeCf * CFrame.new(relIris.X, relIris.Y + e.LookY * self.k, relIris.Z) * relIris.Rotation
		put(f.iris.part, irisCf)
		for _, s in f.shines do
			local rel = f.iris.rest:ToObjectSpace(s.rest)
			s.part.Transparency = if closed or open < 0.45 then 1 else 0
			put(s.part, irisCf * CFrame.new(rel.X * e.Pupil, rel.Y * irisY, rel.Z) * rel.Rotation)
		end
		for _, a in f.arcs do
			a.part.Transparency = if closed then 0 else 1
			put(a.part, follow(a.rest))
		end
		-- Brow: slides on the body surface and tilts; + angle lifts the inner end.
		local r = f.brow.rest
		local embed = r.Z - self.surf.frontZ(r.X, r.Y)
		local by = r.Y + e.BrowY * self.k
		local browRest = CFrame.new(r.X, by, self.surf.frontZ(r.X, by) + embed) * r.Rotation * CFrame.Angles(0, 0, -side * math.rad(e.BrowAngle))
		put(f.brow.part, follow(browRest))
	end

	-- Horns sway around their base, slightly out of phase.
	for _, h in self.horns do
		local angle = CreatureAnim.sway(t + h.side * 0.3, A.HornSway, A.HornPeriod)
		local x, y, z = CreatureAnim.squashPoint(h.base.X, h.base.Y, h.base.Z, squash, sink)
		put(h.piece.part, base * CFrame.new(x, y, z) * CFrame.Angles(0, 0, angle) * h.rel)
	end

	-- DNA turns around its own axis.
	local cx, cy, cz = CreatureAnim.squashPoint(self.dnaCenter.X, self.dnaCenter.Y, self.dnaCenter.Z, squash, sink)
	local spin = CFrame.new(cx, cy, cz) * CFrame.Angles(0, t * A.DnaSpin * 2 * math.pi, 0)
	for _, d in self.dna do
		put(d.piece.part, base * spin * d.rel)
	end

	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function step()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local cull = nil
	for rig in active do
		cull = cull or rig.cfg.Anim.CullDistance
		if not rig.model.Parent then
			continue
		end
		if camera and (camera.CFrame.Position - rig.pivot.Position).Magnitude > (cull :: number) * math.max(1, rig.k) then -- k times bigger: looks the same from k times further
			continue
		end
		update(rig, now)
	end
end

-- The model must be in its rest pose (as built) when the rig is created; it may already be
-- moved with PivotTo.
function SlimeRig.new(model: Model): Rig
	assert(model:GetAttribute("Rig") == "Slime", "not a slime model")
	local cfg = assert(CreatureConfig.Models[model:GetAttribute("Model") :: string], "unknown creature model")
	local k = (model:GetAttribute("Scale") :: number?) or 1
	local pivot = model:GetPivot()
	local self = {
		model = model,
		pivot = pivot,
		cfg = cfg,
		k = k,
		ax = CreatureAnim.axes(cfg.Body, k),
		surf = CreatureAnim.surface(cfg, k, model:GetAttribute("BodyMode") == "Mesh"),
		followers = {},
		eyes = {},
		horns = {},
		dna = {},
		dnaCenter = (model:GetAttribute("DnaCenter") :: Vector3?) or Vector3.zero,
		from = CreatureConfig.Emotions.Neutral,
		to = CreatureConfig.Emotions.Neutral,
		blendStart = 0,
		jumpStart = nil,
		jumpsLeft = 0,
		born = os.clock(),
		parts = {},
		cframes = {},
	} :: any
	local eyes: { [number]: any } = {}
	local function side(p: BasePart): any
		local s = (p:GetAttribute("Side") :: number?) or 1
		eyes[s] = eyes[s] or { shines = {}, arcs = {} }
		return eyes[s]
	end
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local role = p:GetAttribute("Role")
		local pc = piece(p, pivot)
		if role == "Body" then
			self.body = pc
		elseif role == "Eye" then
			side(p).eye = pc
		elseif role == "Iris" then
			side(p).iris = pc
		elseif role == "Shine" then
			table.insert(side(p).shines, pc)
		elseif role == "Arc" then
			table.insert(side(p).arcs, pc)
		elseif role == "Brow" then
			side(p).brow = pc
		elseif role == "Horn" then
			local b = (p:GetAttribute("Base") :: Vector3?) or Vector3.zero
			table.insert(self.horns, { piece = pc, base = b, rel = CFrame.new(b):ToObjectSpace(pc.rest), side = (p:GetAttribute("Side") :: number?) or 1 })
		elseif role == "Dna" then
			table.insert(self.dna, { piece = pc, rel = CFrame.new(self.dnaCenter):ToObjectSpace(pc.rest) })
		else
			table.insert(self.followers, pc)
		end
	end
	for s, f in eyes do
		if f.eye and f.iris and f.brow then
			self.eyes[s] = f
		end
	end
	assert(self.body, "slime has no body")
	setmetatable(self, { __index = SlimeRig })
	active[self] = true
	if not loop then
		loop = RunService.RenderStepped:Connect(step)
	end
	return self
end

function SlimeRig.setEmotion(self: RigImpl, name: string)
	local target = CreatureConfig.Emotions[name]
	if not target then
		return
	end
	local now = os.clock()
	self.from = current(self, now)
	self.to = target
	self.blendStart = now
end

-- Queues `times` hops (default 1). A hop already playing is not restarted.
function SlimeRig.jump(self: RigImpl, times: number?)
	local n = math.max(1, times or 1)
	if self.jumpStart then
		self.jumpsLeft += n
	else
		self.jumpsLeft = n
		self.jumpStart = os.clock()
	end
end

function SlimeRig.isJumping(self: RigImpl): boolean
	return self.jumpStart ~= nil
end

function SlimeRig.setPivot(self: RigImpl, cf: CFrame)
	self.pivot = cf
end

function SlimeRig.destroy(self: RigImpl)
	active[self] = nil
	if next(active) == nil and loop then
		loop:Disconnect()
		loop = nil
	end
end

return SlimeRig
