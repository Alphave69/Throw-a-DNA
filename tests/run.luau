--!strict
-- Find a Mutant tests (configs, pure rules, asset wiring). Run from the repo root: lune run tests/run.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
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
local AssetConfig = Shim.require(Shared.Config.AssetConfig)
local Mounts = Shim.require(Shared.Mounts)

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

-- ===== Imported Blender assets and visual mutations =========================================

local function readJson(path: string): any
	return serde.decode("json", fs.readFile(path))
end

test("no runtime mesh generation in the game (EditableMesh exhausted the memory budget)", function()
	local function scan(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				scan(path)
			else
				local src = fs.readFile(path)
				assert(not string.find(src, "EditableMesh", 1, true), path .. " generates meshes at runtime")
			end
		end
	end
	scan("src")
end)

test("every mutant has an imported-asset entry with existing Blender sources", function()
	for _, m in MutantConfig.List do
		local a = AssetConfig.Mutants[m.Model]
		assert(a, "asset entry: " .. m.Id)
		assert(fs.isFile(a.Source), "Blender FBX exists: " .. a.Source)
		assert(string.match(a.File, "^assets/roblox/Mutants/") and string.sub(a.File, -5) == ".rbxm", "import target: " .. a.File)
		for _, clip in a.Animations do
			assert(table.find(m.Animations, clip), "clip listed on the mutant: " .. clip)
			assert(fs.isFile("assets/mutants/" .. m.Model .. "/animations/" .. m.Model .. "_" .. clip .. ".fbx"), "clip FBX: " .. clip)
		end
	end
	local project = readJson("default.project.json")
	assert(project.tree.ReplicatedStorage.Assets["$path"] == "assets/roblox", "Rojo maps the imports to ReplicatedStorage.Assets")
	assert(fs.isDir("assets/roblox/Mutants") and fs.isDir("assets/roblox/Mutations"), "import folders exist")
end)

test("Baby Slime looks cover every Blender part; emotions name real parts", function()
	local looks = AssetConfig.Mutants.BabySlime.Looks
	for _, name in { "Body", "Brow_L", "Brow_R", "Bubbles", "CoreGlow", "Dna", "DnaRungs", "Eye_L", "Eye_R", "HappyArc_L", "HappyArc_R", "Iris_L", "Iris_R", "Shine_L", "Shine_R" } do
		local l = looks[name]
		assert(l and string.match(l.Color, "^#%x%x%x%x%x%x$"), "look for " .. name)
	end
	for e, spec in AssetConfig.Mutants.BabySlime.Emotions do
		for _, n in spec.Show do
			assert(looks[n], e .. " shows " .. n)
		end
		for _, n in spec.Hide do
			assert(looks[n], e .. " hides " .. n)
		end
	end
end)

test("Orange Horns: config matches the Blender build, files exist, Sproutling wears them", function()
	local cfg = AssetConfig.Mutations.OrangeHorns
	local built = readJson("assets/equipment/OrangeHorns/mounts.json")
	near(cfg.HeadWidth, built.HeadWidth, 1e-9, "head width")
	near(cfg.Sink, built.Sink, 1e-9, "sink")
	for name, p in built.Parts do
		local c = cfg.Parts[name]
		assert(c, "part in config: " .. name)
		near(c.MountX, p.MountX, 1e-4, name .. " mount")
		for i = 1, 3 do
			near(c.BaseOffset[i], p.BaseOffset[i], 1e-4, name .. " base offset")
			near(c.Size[i], p.Size[i], 1e-4, name .. " size")
		end
	end
	assert(fs.isFile(cfg.Source) and fs.isFile("assets/equipment/OrangeHorns/textures/OrangeHorns_Albedo.png"), "FBX and texture")
	assert(built.triangles <= 4000, "light mesh: " .. built.triangles)
	assert(MutantConfig.ById.Sproutling.Mutation == "OrangeHorns" and cfg.BodyPart == "Head", "Sproutling -> horns on the head")
end)

test("horns sit on the head: base on its mount, symmetric, grow from the base with size", function()
	local cfg = AssetConfig.Mutations.OrangeHorns
	local head = { 1.2, 1.2, 1.2 }
	local function basePoint(place: any, name: string, s: number): { number }
		local p = cfg.Parts[name]
		return {
			place.Center[1] + p.BaseOffset[1] * s,
			place.Center[2] - place.Size[2] / 2 + p.BaseOffset[2] * s,
			place.Center[3] + p.BaseOffset[3] * s,
		}
	end
	for _, size in SizeConfig.List do
		local l = Mounts.place(cfg, "Horn_L", head, size.EquipScale) :: any
		local r = Mounts.place(cfg, "Horn_R", head, size.EquipScale) :: any
		local bl, br = basePoint(l, "Horn_L", size.EquipScale), basePoint(r, "Horn_R", size.EquipScale)
		near(bl[1], -0.3, 1e-3, "left base x at " .. size.Id)
		near(br[1], 0.3, 1e-3, "right base x at " .. size.Id)
		near(bl[2], 0.6 - cfg.Sink, 1e-3, "base sunk into the head top at " .. size.Id)
		near(l.Center[1], -r.Center[1], 1e-9, "mirror")
		near(l.Size[2], cfg.Parts.Horn_L.Size[2] * size.EquipScale, 1e-9, "height scales with size")
	end
	-- a bigger head (R15 head scale) scales everything, positions included
	local big = Mounts.place(cfg, "Horn_L", { 2.4, 2.4, 2.4 }, 1) :: any
	local normal = Mounts.place(cfg, "Horn_L", head, 1) :: any
	near(big.Center[1], 2 * normal.Center[1], 1e-9, "head scale")
	assert(Mounts.place(cfg, "Tail", head, 1) == nil, "unknown part")
end)

test("debug tools are Studio-only; preview and equipment are separate tabs", function()
	assert(string.find(fs.readFile("src/client/Controllers/DebugMenuController.luau"), "RunService:IsStudio()", 1, true), "guarded by IsStudio")
	local main = fs.readFile("src/client/Main.client.luau")
	assert(string.find(main, '"DebugMenuController"', 1, true) and string.find(main, '"RainbowController"', 1, true), "registered")
	assert(string.find(fs.readFile("src/server/Main.server.luau"), '"MutationVisualService"', 1, true), "mutation visuals registered")
	assert(string.find(fs.readFile("TASKS.md"), "Phase " .. Shim.require(Shared.Config.BuildInfo).Phase, 1, true), "BuildInfo phase is in TASKS.md")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
