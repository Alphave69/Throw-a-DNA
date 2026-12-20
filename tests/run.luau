--!strict
-- Find a Mutant tests (configs, pure rules, creature geometry). Run from the repo root: lune run tests/run.luau
local fs = require("@lune/fs")
local Shim = require("./shim")
local Shared = Shim.root("src/shared")
local Format = Shim.require(Shared.Format)
local Stats = Shim.require(Shared.Stats)
local Loadout = Shim.require(Shared.Loadout)
local PlayerSchema = Shim.require(Shared.PlayerSchema)
local Validate = Shim.require(Shared.Validate)
local RarityConfig = Shim.require(Shared.Config.RarityConfig)
local SizeConfig = Shim.require(Shared.Config.SizeConfig)
local VariantConfig = Shim.require(Shared.Config.VariantConfig)
local MutantConfig = Shim.require(Shared.Config.MutantConfig)
local AbilityConfig = Shim.require(Shared.Config.AbilityConfig)
local StatConfig = Shim.require(Shared.Config.StatConfig)
local EquipmentConfig = Shim.require(Shared.Config.EquipmentConfig)
local ZoneConfig = Shim.require(Shared.Config.ZoneConfig)
local NetworkConfig = Shim.require(Shared.Config.NetworkConfig)
local DevConfig = Shim.require(Shared.Config.DevConfig)
local CreatureConfig = Shim.require(Shared.Config.CreatureConfig)
local CreatureAnim = Shim.require(Shared.Creatures.CreatureAnim)
local CreatureMesh = Shim.require(Shared.Creatures.CreatureMesh)
local SproutShape = Shim.require(Shared.Creatures.SproutShape)
local SproutAnim = Shim.require(Shared.Creatures.SproutAnim)
local LeafMesh = Shim.require(Shared.Creatures.LeafMesh)

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local results = { pcall(fn) }
	local ok, err = results[1], results[2]
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function near(a: number, b: number, eps: number, what: string)
	assert(math.abs(a - b) <= eps, string.format("%s: expected %.6f, got %.6f", what, b, a))
end

-- ===== Content configs ======================================================================

test("16 rarities in the exact order, rarer = lower weight", function()
	local order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Eternal", "Cosmic", "Supreme", "Sovereign", "Astral", "Godly", "Omega" }
	assert(#RarityConfig.List == 16, "count")
	for i, id in order do
		local r = RarityConfig.List[i]
		assert(r.Id == id and r.Index == i and RarityConfig.ById[id] == r, "order at " .. i)
		assert(i == 1 or r.Weight < RarityConfig.List[i - 1].Weight, "weight falls at " .. id)
	end
	assert(RarityConfig.Status == "Preliminary", "chances are not approved")
end)

test("7 sizes in order, model and mutation part grow with size", function()
	local order = { "Normal", "Big", "Huge", "Giant", "Massive", "Gigantic", "Titanic" }
	for i, id in order do
		local s = SizeConfig.List[i]
		assert(s.Id == id and s.Index == i and SizeConfig.ById[id] == s, "order at " .. i)
		if i > 1 then
			local p = SizeConfig.List[i - 1]
			assert(s.Scale >= p.Scale * 1.3 and s.EquipScale > p.EquipScale and s.Weight < p.Weight, "grows: " .. id)
		end
	end
	assert(SizeConfig.List[1].Scale == 1 and SizeConfig.List[1].EquipScale == 1, "Normal = approved size")
end)

test("variants: Normal first, Rainbow/Ruby/Solar present, valid looks", function()
	assert(VariantConfig.List[1].Id == "Normal" and VariantConfig.List[1].Color == nil, "Normal keeps species colours")
	for _, id in { "Rainbow", "Ruby", "Solar" } do
		local v = VariantConfig.ById[id]
		assert(v and v.Color and string.match(v.Color, "^#%x%x%x%x%x%x$") and v.Weight > 0, id)
	end
end)

test("only Baby Slime (Common) and Sproutling (Uncommon); every reference resolves", function()
	assert(#MutantConfig.List == 2, "no other mutants without approval")
	assert(MutantConfig.ById.BabySlime.Rarity == "Common" and MutantConfig.ById.Sproutling.Rarity == "Uncommon", "rarities")
	assert(table.find(MutantConfig.ById.Sproutling.BodyParts, "Head"), "Sproutling horns go on the head")
	for _, m in MutantConfig.List do
		assert(RarityConfig.ById[m.Rarity] and ZoneConfig.ById[m.Origin], "rarity/origin: " .. m.Id)
		assert(CreatureConfig.Models[m.Model], "model: " .. m.Id)
		assert(AbilityConfig.ById[m.ActiveAbility].Kind == "Active" and AbilityConfig.ById[m.HelperAbility].Kind == "Helper", "abilities: " .. m.Id)
		assert(#m.BodyParts > 0 and #m.Animations > 0, "parts/animations: " .. m.Id)
		for _, s in m.BaseStats do
			assert(StatConfig.ById[s.Stat], "stat " .. s.Stat)
		end
		for _, part in m.BodyParts do
			assert(EquipmentConfig.ById[part], "body part has a base slot: " .. part)
		end
	end
	for _, a in { "Idle", "Walk", "Happy", "Curious", "Surprised", "Angry", "Sad", "Sleep", "Hatch" } do
		assert(fs.isFile("assets/mutants/Sproutling/animations/Sproutling_" .. a .. ".fbx"), "Blender animation exists: " .. a)
	end
end)

test("5 free base slots + 3 extra locked behind a feature; no invented Game Pass id", function()
	local base = { "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
	for i, id in base do
		local s = EquipmentConfig.Slots[i]
		assert(s.Id == id and s.BodyPart == id and s.Feature == nil, id)
	end
	assert(#EquipmentConfig.Slots == 8, "8 slots")
	for i = 6, 8 do
		assert(EquipmentConfig.Slots[i].Feature == EquipmentConfig.ExtraSlotsFeature and EquipmentConfig.Slots[i].BodyPart == nil, "extra " .. i)
	end
	assert(EquipmentConfig.ExtraSlotsPass.GamePassId == nil, "Game Pass id stays empty until the owner creates it")
end)

test("Forest is the first, default location", function()
	assert(ZoneConfig.List[1].Id == "Forest" and ZoneConfig.List[1].Default, "Forest")
	assert(ZoneConfig.MaxZones == 50 and #ZoneConfig.List <= ZoneConfig.MaxZones, "max 50")
end)

test("every client->server remote has a rate limit", function()
	local seen = {}
	for _, r in NetworkConfig.List do
		assert(not seen[r.Name], "duplicate " .. r.Name)
		seen[r.Name] = true
		assert(r.Kind == "Event" or r.Kind == "Function", r.Name)
		if r.Kind == "Function" then
			assert(type(r.MinInterval) == "number" and r.MinInterval > 0, "rate limit: " .. r.Name)
		end
	end
	for _, m in DevConfig.StudioMutants do
		assert(MutantConfig.ById[m[1]] and SizeConfig.ById[m[2]] and VariantConfig.ById[m[3]], "studio mutant " .. m[1])
	end
end)

-- ===== Stats ================================================================================

test("stats: base values with no modifiers, add then multiply, clamped", function()
	local s = Stats.compute({})
	for _, id in StatConfig.Order do
		assert(s[id] == StatConfig.ById[id].Base, "base " .. id)
	end
	s = Stats.compute({
		{ Stat = "MovementSpeed", Kind = "Add", Value = 4 },
		{ Stat = "MovementSpeed", Kind = "Mul", Value = 0.1 },
		{ Stat = "MovementSpeed", Kind = "Mul", Value = 0.15 },
		{ Stat = "Defense", Kind = "Add", Value = 99 },
		{ Stat = "NotAStat", Kind = "Add", Value = 1 },
	})
	near(s.MovementSpeed, (16 + 4) * 1.25, 1e-9, "(base + add) * (1 + sum mul)")
	assert(s.Defense == StatConfig.ById.Defense.Max, "clamped to max")
	assert(s.NotAStat == nil, "unknown stats ignored")
	-- order of modifiers does not matter
	local a = Stats.compute({ { Stat = "Luck", Kind = "Mul", Value = 0.5 }, { Stat = "Luck", Kind = "Add", Value = 1 } })
	local b = Stats.compute({ { Stat = "Luck", Kind = "Add", Value = 1 }, { Stat = "Luck", Kind = "Mul", Value = 0.5 } })
	assert(a.Luck == b.Luck and a.Luck == 3, "order independent")
end)

-- ===== Player data ==========================================================================

test("schema: new save, old save without Version, newer save refused, corrupt refused", function()
	local d = PlayerSchema.migrate(nil) :: any
	assert(d.Version == PlayerSchema.Current and d.Coins == 0 and d.NextUid == 1, "default")
	assert(d.Progress.Zones.Forest and d.Progress.Tutorial.Step == 0, "Forest unlocked, tutorial not started")
	local old = PlayerSchema.migrate({ Coins = 50, Mutants = { ["7"] = { Species = "Sproutling", Size = "Big", Variant = "Ruby", Obtained = 1 } }, Progress = { Bosses = { Boss1 = true } } }) :: any
	assert(old.Coins == 50 and old.Mutants["7"].Species == "Sproutling", "keeps values")
	assert(old.Progress.Bosses.Boss1 and old.Progress.Zones.Forest and old.Gear.Tools, "fills nested defaults, keeps nested values")
	assert(old.NextUid == 8, "uids never reused")
	local newer, why = PlayerSchema.migrate({ Version = PlayerSchema.Current + 1, Coins = 1 })
	assert(newer == nil and why, "never load (and later overwrite) a newer save")
	assert(PlayerSchema.migrate("garbage") == nil, "corrupt")
	for v = 0, PlayerSchema.Current - 1 do
		assert(PlayerSchema.Migrations[v], "migration from v" .. v)
	end
end)

test("schema: broken references are dropped, owned mutants are kept", function()
	local d = PlayerSchema.migrate({
		Version = 1,
		Mutants = { ["1"] = { Species = "Sproutling", Size = "Normal", Variant = "Normal", Obtained = 1 }, ["2"] = { Species = "Removed", Size = "Normal", Variant = "Normal", Obtained = 1 } },
		Equipped = { Head = "1", LeftArm = "99", OldSlot = "1" },
		Appearance = { Head = "2", RightArm = "1" },
	}) :: any
	assert(d.Equipped.Head == "1" and d.Equipped.LeftArm == nil and d.Equipped.OldSlot == nil, "equipped refs")
	assert(d.Appearance.Head == "2" and d.Appearance.RightArm == nil, "appearance only where something is equipped")
	assert(d.Mutants["2"], "unknown species kept in the save (never delete owned data)")
	assert(#Loadout.modifiers(d) == #MutantConfig.ById.Sproutling.BaseStats, "unknown species gives no stats")
end)

-- ===== Equipment and appearance =============================================================

local function fresh(): any
	local d = PlayerSchema.default()
	Loadout.grant(d, "Sproutling", "Normal", "Normal", 0) -- 1
	Loadout.grant(d, "Sproutling", "Titanic", "Rainbow", 0) -- 2
	Loadout.grant(d, "BabySlime", "Big", "Ruby", 0) -- 3
	return d
end

test("grant: unique uids, invalid ids refused", function()
	local d = fresh()
	assert(d.Mutants["1"] and d.Mutants["2"] and d.Mutants["3"] and d.NextUid == 4, "uids")
	assert(not pcall(Loadout.grant, d, "Dragon", "Normal", "Normal", 0), "unknown species")
	assert(not pcall(Loadout.grant, d, "BabySlime", "Huge2", "Normal", 0), "unknown size")
end)

test("equip: ownership, body part, one slot per instance, locked extra slots", function()
	local d = fresh()
	assert(Loadout.equip(d, "Head", "1"), "Sproutling on the head")
	assert(not Loadout.equip(d, "Head", "3"), "Baby Slime does not fit the head")
	assert(not Loadout.equip(d, "LeftArm", "1"), "Sproutling does not fit an arm")
	assert(not Loadout.equip(d, "Head", "42"), "not owned")
	assert(not Loadout.equip(d, "Tail", "1"), "no such slot")
	assert(Loadout.equip(d, "LeftArm", "3"), "Baby Slime on an arm")
	assert(not Loadout.equip(d, "RightArm", "3"), "same instance twice")
	assert(not Loadout.equip(d, "Extra1", "2"), "extra slot locked without the feature")
	d.Features[EquipmentConfig.ExtraSlotsFeature] = true
	assert(Loadout.equip(d, "Extra1", "2"), "second head mutation in an extra slot")
	assert(Loadout.bodyPart(d, "Extra1") == "Head", "worn on the head")
	local stats = Stats.compute(Loadout.modifiers(d))
	assert(stats.MovementSpeed == 16 + 2, "both Sproutlings count: " .. stats.MovementSpeed)
	assert(Loadout.equip(d, "Head", nil) and d.Equipped.Head == nil, "unequip")
end)

test("appearance: looks only, owned and fitting, never changes stats", function()
	local d = fresh()
	Loadout.equip(d, "Head", "1")
	local before = Stats.compute(Loadout.modifiers(d))
	assert(not Loadout.setAppearance(d, "LeftArm", "3"), "nothing equipped there")
	assert(not Loadout.setAppearance(d, "Head", "3"), "Baby Slime look does not fit the head")
	assert(not Loadout.setAppearance(d, "Head", "77"), "locked (not owned) look")
	assert(Loadout.setAppearance(d, "Head", "2"), "Rainbow Titanic Sproutling look")
	local shown = Loadout.shown(d, "Head") :: any
	assert(shown.Size == "Titanic" and shown.Variant == "Rainbow", "size and variant come from the owned instance")
	local after = Stats.compute(Loadout.modifiers(d))
	for _, id in StatConfig.Order do
		assert(before[id] == after[id], "cosmetic does not count: " .. id)
	end
	Loadout.equip(d, "Head", "1")
	assert(d.Appearance.Head == nil, "re-equip resets to the default look")
	Loadout.setAppearance(d, "Head", "2")
	Loadout.equip(d, "Head", nil)
	assert(d.Appearance.Head == nil, "unequip clears the look")
end)

test("remote input validation", function()
	assert(Validate.id("Head") == "Head" and Validate.id("12") == "12", "ok")
	for _, bad in { 5, "", "Head!", string.rep("a", 40), {}, true } :: { any } do
		assert(Validate.id(bad) == nil, "rejects " .. tostring(bad))
	end
	assert(Validate.id("123456789012345", 12) == nil, "max length")
end)

-- ===== Utilities and repository rules =======================================================

test("number abbreviation", function()
	assert(Format.abbreviate(999) == "999", Format.abbreviate(999))
	assert(Format.abbreviate(1234) == "1.23K", Format.abbreviate(1234))
	assert(Format.abbreviate(5e6) == "5.00M", Format.abbreviate(5e6))
	assert(Format.abbreviate(123456789) == "123M", Format.abbreviate(123456789))
end)

test("src uses only Roblox instance requires (no require-by-string)", function()
	local function scan(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				scan(path)
			elseif string.find(fs.readFile(path), 'require%(%s*"') then
				error(path .. " uses a string require")
			end
		end
	end
	scan("src")
end)

local R15_HEIGHT = 5.5
local Slime = CreatureConfig.Models.BabySlime

test("Baby Slime is 35-45% of an R15 character, top above the knees", function()
	local h = CreatureAnim.height(Slime, 1)
	assert(h >= 0.35 * R15_HEIGHT and h <= 0.45 * R15_HEIGHT, "height " .. h)
	assert(Slime.Body.Top > 1.5, "body top above the knees")
	-- size tiers scale everything evenly
	near(CreatureAnim.height(Slime, 2), 2 * h, 1e-6, "scales linearly")
end)

test("size tiers scale Baby Slime evenly; preview stand on the test platform; glow capped", function()
	local mesh = CreatureMesh.build(Slime.Body, 1)
	local k = SizeConfig.ById.Titanic.Scale
	local width = (mesh.Max[1] - mesh.Min[1]) * k
	assert(width > 15 and width < 40, "Titanic width " .. width)
	local L = Slime.Light
	assert(math.min(L.Range * k, L.MaxRange) <= 10 and L.Brightness <= 0.5, "light never floods the floor")
	assert(Slime.CoreGlow.Transparency >= 0.8, "soft inner glow")
	local P, half = CreatureConfig.Preview.Position, DevConfig.Platform.Size[1] / 2
	assert(math.abs(P[1]) + width / 2 < half and math.abs(P[3]) + width / 2 < half, "Titanic fits on the platform")
end)

test("Baby Slime body mesh: closed, outward, light, drop-shaped with grown-in horns", function()
	local B = Slime.Body
	local mesh = CreatureMesh.build(B, 1)
	local V, T = mesh.Vertices, mesh.Triangles
	assert(#T <= 3000, "triangle budget " .. #T)
	local function v(i: number): (number, number, number)
		return V[i][1], V[i][2], V[i][3]
	end
	local edges: { [string]: number } = {}
	local volume = 0
	for _, tri in T do
		local a, b, c = tri[1], tri[2], tri[3]
		for _, e in { { a, b }, { b, c }, { c, a } } do
			local key = math.min(e[1], e[2]) .. ":" .. math.max(e[1], e[2])
			edges[key] = (edges[key] or 0) + 1
		end
		local ax, ay, az = v(a)
		local bx, by, bz = v(b)
		local cx, cy, cz = v(c)
		volume += (ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx)) / 6
	end
	for key, n in edges do
		assert(n == 2, "closed surface, edge " .. key)
	end
	assert(volume > 0, "triangles wind outward")
	-- drop: wide base, narrow crown; horns rise above the round top as part of the same surface
	assert(mesh.Max[2] > B.Top + 0.1, "horns grow out of the crown")
	assert(-CreatureMesh.frontZ(B, 1, 0, 0.3) > -CreatureMesh.frontZ(B, 1, 0, B.Top * 0.85) + 0.3, "wide base, tapered top")
	assert(math.abs(mesh.Max[1] + mesh.Min[1]) > 0.005, "slight natural asymmetry")
	assert(mesh.Min[2] < 0 and mesh.Min[2] > -0.2, "sits on the ground, a little sunk")
end)

test("assets/BabySlime.obj matches the generator (for Studio import)", function()
	local obj = require("./slime_obj")
	assert(fs.readFile(obj.path) == obj.text(), "stale obj: run lune run tests/slime_obj.luau write")
end)

test("DNA core and bubbles stay inside the jelly; face sits flush on the front", function()
	local B = Slime.Body
	local D = Slime.Dna
	local r = D.Radius + D.Ball / 2
	for _, y in { -D.Height / 2 - D.Ball / 2, D.Height / 2 + D.Ball / 2 } do
		for _, c in { { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
			assert(CreatureMesh.inside(B, 1, D.Center[1] + c[1], D.Center[2] + y, D.Center[3] + c[2], 0.03), "DNA inside")
		end
	end
	local h = B.Top
	assert(D.Center[2] > 0.35 * h and D.Center[2] < 0.55 * h, "DNA in the middle of the body")
	for i, b in Slime.Bubbles do
		assert(CreatureMesh.inside(B, 1, b[1], b[2], b[3], b[4] / 2 + 0.02), "bubble " .. i .. " inside")
	end
	local E = Slime.Eye
	assert(CreatureMesh.frontZ(B, 1, E.X, E.Y) < -0.5, "eyes on the face")
	assert(E.X > E.Size[1] / 2, "eyes do not overlap each other")
	assert(E.Size[3] / 2 - E.Embed <= 0.1, "eyes barely stand out of the body")
	assert(Slime.Shine.Depth <= 0.03, "reflections are flat")
	assert(CreatureMesh.frontZ(B, 1, Slime.Brow.X, E.Y + E.Size[2] / 2 + Slime.Brow.Gap) < 0, "brows on the body")
	for _, forbidden in { "Mouth", "Nose", "Arm", "Leg", "Paw", "Limb" } do
		assert(Slime[forbidden] == nil, "no " .. forbidden)
	end
end)

test("six emotions, neutral is the rest face, blending is smooth", function()
	assert(#CreatureConfig.EmotionOrder == 6, "six")
	for _, name in CreatureConfig.EmotionOrder do
		local e = CreatureConfig.Emotions[name]
		assert(e, "emotion " .. name)
		for _, f in { "EyeOpen", "Pupil", "LookY", "BrowY", "BrowAngle", "Closed" } do
			assert(type(e[f]) == "number", name .. "." .. f)
		end
	end
	local n, a = CreatureConfig.Emotions.Neutral, CreatureConfig.Emotions.Angry
	assert(n.EyeOpen == 1 and n.Closed == 0 and n.BrowAngle == 0, "neutral rest")
	assert(a.BrowAngle < 0 and CreatureConfig.Emotions.Sad.BrowAngle > 0, "angry inner brows down, sad up")
	assert(CreatureConfig.Emotions.Happy.Closed > 0.5 and CreatureConfig.Emotions.Confident.EyeOpen < 0.8, "happy closed, confident squints")
	local half = CreatureAnim.blend(n, a, 0.5)
	near(half.BrowAngle, a.BrowAngle / 2, 1e-9, "blend midway")
	near(CreatureAnim.blend(n, a, 2).BrowAngle, a.BrowAngle, 1e-9, "blend clamps")
end)

test("jump: squash, stretch, springy landing, continuous, ends at rest", function()
	local J = Slime.Anim.Jump
	local total = CreatureAnim.jumpDuration(J)
	local s0, h0 = CreatureAnim.jump(0, J)
	assert(s0 == 1 and h0 == 0, "starts at rest")
	local minS, maxS, maxH = 1, 1, 0
	local prevS, prevH = s0, h0
	local dt = 1 / 480
	for i = 1, math.ceil(total / dt) + 10 do
		local s, h = CreatureAnim.jump(i * dt, J)
		assert(math.abs(s - prevS) < 0.05 and math.abs(h - prevH) < 0.05, "continuous at t=" .. i * dt)
		assert(h >= 0, "never below ground")
		minS, maxS, maxH = math.min(minS, s), math.max(maxS, s), math.max(maxH, h)
		prevS, prevH = s, h
	end
	local s1, h1, done = CreatureAnim.jump(total + 0.01, J)
	assert(done and s1 == 1 and h1 == 0, "ends at rest")
	assert(minS <= 1 - J.Squash + 0.01, "squashes")
	assert(maxS >= 1 + J.Stretch - 0.01, "stretches")
	near(maxH, J.Height, 0.01, "hop height")
	-- volume kept: width * width * height = 1
	local x, y, z = CreatureAnim.squashPoint(1, 0, 1, 0.8, 0.1)
	near(x * z * 0.8, 1, 1e-9, "volume")
	near(y, (0 + 0.1) * 0.8 - 0.1, 1e-9, "bottom stays on the ground")
end)

test("idle: blink and pulse stay in range", function()
	local A = Slime.Anim
	assert(CreatureAnim.blink(A.BlinkTime * 2, A.BlinkEvery, A.BlinkTime) == 1, "open between blinks")
	near(CreatureAnim.blink(A.BlinkTime / 2, A.BlinkEvery, A.BlinkTime), 0, 1e-9, "closed mid-blink")
	for t = 0, 5, 0.05 do
		local p = CreatureAnim.pulse(t, A.PulsePeriod, A.PulseAmount)
		assert(p >= 1 - A.PulseAmount - 1e-9 and p <= 1 + A.PulseAmount + 1e-9, "pulse")
	end
end)

test("generated body mesh is centred on its bounds (no floating body)", function()
	-- A MeshPart draws its mesh around its origin; ground-based vertices made the body float in 1.3.2 #1.
	local src = fs.readFile("src/shared/Creatures/MutantVisuals.luau")
	assert(string.find(src, "em:AddVertex(Vector3.new(v[1], v[2], v[3]) - c)", 1, true), "vertices centred")
	local obj = fs.readFile("assets/BabySlime.obj")
	local lo, hi = math.huge, -math.huge
	for y in string.gmatch(obj, "\nv %S+ (%S+) %S+") do
		local n = tonumber(y) :: number
		lo, hi = math.min(lo, n), math.max(hi, n)
	end
	assert(math.abs(lo + hi) < 0.01, "obj centred on its bounds")
end)

test("creature models pivot on the ground (no PrimaryPart)", function()
	-- With a PrimaryPart, GetPivot/PivotTo use the body centre and the rig puts the face too low.
	assert(not string.find(fs.readFile("src/shared/Creatures/MutantVisuals.luau"), "PrimaryPart =", 1, true), "no PrimaryPart")
end)

-- Sproutling (Phase 1.3.3)
local Sprout = CreatureConfig.Models.Sproutling

test("Sproutling uses its own rig; both creatures in the preview", function()
	assert(MutantConfig.ById.Sproutling.Model == "Sproutling" and Sprout.Rig == "Sprout", "mapped to its rig")
	assert(table.find(CreatureConfig.Preview.Models, "Sproutling") and table.find(CreatureConfig.Preview.Models, "BabySlime"), "both in the preview")
end)

test("Sproutling: about Baby Slime's size, scales linearly, light mesh", function()
	local h, hs = SproutShape.height(Sprout, 1), CreatureAnim.height(Slime, 1)
	assert(h >= 0.9 * hs and h <= 1.35 * hs, "height " .. h .. " vs slime " .. hs)
	near(SproutShape.height(Sprout, 3), 3 * h, 1e-6, "height scales")
	local g1, g2 = SproutShape.meshes(Sprout, 1), SproutShape.meshes(Sprout, 2)
	local tris = 0
	for i, g in g1 do
		tris += #g.Mesh.Triangles
		near(g2[i].Mesh.Vertices[1][2], 2 * g.Mesh.Vertices[1][2], 1e-6, "mesh scales: " .. g.Name)
		local wrong = 0
		for _, t in g.Mesh.Triangles do
			local a, b, c = g.Mesh.Vertices[t[1]], g.Mesh.Vertices[t[2]], g.Mesh.Vertices[t[3]]
			local n = LeafMesh.cross(LeafMesh.sub(b, a), LeafMesh.sub(c, a))
			local vn = LeafMesh.add(LeafMesh.add(g.Mesh.Normals[t[1]], g.Mesh.Normals[t[2]]), g.Mesh.Normals[t[3]])
			if LeafMesh.dot(n, n) > 1e-12 and LeafMesh.dot(n, vn) <= 0 then
				wrong += 1
			end
		end
		assert(wrong == 0, "winding matches normals: " .. g.Name)
	end
	assert(tris <= 9000, "triangle budget " .. tris)
	assert(#g1 <= 20, "few mesh parts " .. #g1)
end)

test("Sproutling: leaves and paws grow out of the body, face stays clear", function()
	local plan = SproutShape.plan(Sprout, 1, true)
	for _, l in plan.Leaves do
		for j = 0, 6 do
			local p = LeafMesh.point(l.Spec, l.Frame, 0, -1 + j / 3, 1)
			assert(CreatureMesh.inside(Sprout.Body, 1, p[1], p[2], p[3], 0), "leaf base inside the body")
		end
	end
	local paws = 0
	for _, part in plan.Parts do
		local o = part.Frame.O
		if part.Role == "Paw" then
			paws += 1
			assert(CreatureMesh.inside(Sprout.Body, 1, o[1], o[2] + part.Size[2] / 2 - 0.03, o[3], 0), "paw top inside")
			assert(o[2] - part.Size[2] / 2 <= 0.01, "paw reaches the ground")
		elseif part.Role == "Eye" or part.Role == "Brow" or part.Role == "Mouth" then
			-- features sit on the face (outward is -Z there, frame -Z is the outward normal)
			local tip = LeafMesh.sub(o, LeafMesh.mul(part.Frame.Z, part.Size[3] / 2))
			local proud = plan.Surface.frontZ(tip[1], tip[2]) - tip[3]
			assert(proud > 0 and proud <= 0.08, part.Role .. " shows but barely protrudes: " .. proud)
		end
	end
	assert(paws == 4, "four paws")
	-- no side or upper leaf tip hangs in front of the face
	for _, l in plan.Leaves do
		if l.Group == "Lower" or l.Group == "Upper" then
			local tip = LeafMesh.point(l.Spec, l.Frame, 1, 0, 1)
			local P = plan.Surface.patch
			local overFace = math.abs(tip[1]) < P.Size[1] / 2 and math.abs(tip[2] - P.Centre[2]) < P.Size[2] / 2 and tip[3] < 0
			assert(not overFace, "leaf over the face")
		end
	end
end)

test("Sproutling palette: orange body, golden tips, copper lower leaves, not green", function()
	local function rgb(hex: string): (number, number, number)
		return tonumber(hex:sub(2, 3), 16) :: number, tonumber(hex:sub(4, 5), 16) :: number, tonumber(hex:sub(6, 7), 16) :: number
	end
	for _, key in { "Body", "Leaf", "LeafMid", "LeafTip", "Copper", "CopperTip" } do
		local r, g, b = rgb(Sprout.Colors[key])
		assert(r > g and g >= b, key .. " is warm, not green")
	end
	local r, g = rgb(Sprout.Colors.Body)
	assert(g / r > 0.4 and g / r < 0.65, "body is orange")
end)

test("Sproutling: seven complete emotions, smooth blending", function()
	assert(#CreatureConfig.SproutEmotionOrder == 7, "seven")
	local N = CreatureConfig.SproutEmotions.Neutral
	for _, name in CreatureConfig.SproutEmotionOrder do
		local e = CreatureConfig.SproutEmotions[name]
		assert(e, name)
		for key, v in N :: any do
			assert(type((e :: any)[key]) == "number", name .. "." .. key)
		end
		local half = SproutAnim.mix(N, e, 0.5) :: any
		for key, v in N :: any do
			near(half[key], (v + (e :: any)[key]) / 2, 1e-9, "midway " .. name .. "." .. key)
		end
	end
	assert(CreatureConfig.SproutEmotions.Sleepy.EyeOpen < 0.5 and CreatureConfig.SproutEmotions.Sad.LeafLift < 0, "sleepy eyes, sad leaves droop")
end)

test("Sproutling walk: planted paws do not slide, diagonal pairs, look and lids are continuous", function()
	local W = Sprout.Anim.Walk
	local v = SproutAnim.walkSpeed(W.Stride, W.Period)
	for i = 0, 40 do
		local p = i / 100 -- stance half
		local x1 = SproutAnim.paw(p, W.Stride, W.Lift)
		local x2, y2 = SproutAnim.paw(p + 0.001, W.Stride, W.Lift)
		assert(y2 == 0, "planted")
		near((x1 - x2) / (0.001 * W.Period), v, 1e-6, "paw moves back at body speed")
	end
	for p = 0, 1, 0.01 do
		local xa, ya = SproutAnim.paw(p, W.Stride, W.Lift)
		local xb, yb = SproutAnim.paw(p + 1e-4, W.Stride, W.Lift)
		assert(math.abs(xa - xb) < 0.01 and math.abs(ya - yb) < 0.01 and ya >= 0, "continuous, above the ground")
	end
	assert(SproutAnim.pawPhase(1, 1) == SproutAnim.pawPhase(-1, -1) and SproutAnim.pawPhase(1, 1) ~= SproutAnim.pawPhase(1, -1), "trot")
	local A = Sprout.Anim
	for t = 0, 30, 0.01 do
		assert(math.abs(SproutAnim.look(t, A.LookEvery, A.LookTime) - SproutAnim.look(t + 0.01, A.LookEvery, A.LookTime)) < 0.05, "look is smooth")
	end
	local s0 = SproutAnim.lid(1, 0.1)
	local s1 = SproutAnim.lid(0, 0.1)
	assert(s0 == 1 and s1 > 0 and s1 < 0.1, "lid open and closed")
end)

test("creature preview is Studio-only and client-only", function()
	local src = fs.readFile("src/client/Controllers/CreaturePreviewController.luau")
	assert(string.find(src, "RunService:IsStudio()", 1, true), "guarded by IsStudio")
	assert(string.find(fs.readFile("src/client/Main.client.luau"), '"CreaturePreviewController"', 1, true), "registered")
	assert(string.find(fs.readFile("TASKS.md"), "Phase " .. Shim.require(Shared.Config.BuildInfo).Phase, 1, true), "BuildInfo phase is in TASKS.md")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
