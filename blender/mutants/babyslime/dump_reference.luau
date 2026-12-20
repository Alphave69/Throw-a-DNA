-- NOTE: runs only on the prototype branch claude/phase-1-2-world (it needs the code-built slime that
-- Find a Mutant no longer has). reference.json next to this file is already dumped and kept.
-- Dumps the in-game Baby Slime (real MutantVisuals, Roblox services stubbed) for the Blender build:
-- its config and every part of the Normal-size model at rest. Run from the repo root after
--   rojo build default.project.json -o game.rbxl
--   lune run blender/mutants/babyslime/dump_reference.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local place = roblox.deserializePlace(fs.readFile("game.rbxl"))
local T = 0
local stepFn
local stats = { verts = 0, tris = 0, normals = 0 }
local RunService = { RenderStepped = { Connect = function(_, f) stepFn = f; return { Disconnect = function() end } end }, Heartbeat = { Connect = function() end }, IsStudio = function() return true end }
local AssetService = {
	CreateEditableMesh = function()
		local n = 0
		return {
			AddVertex = function(_, v) stats.verts += 1; return stats.verts end,
			AddNormal = function(_, v) stats.normals += 1; return stats.normals end,
			AddTriangle = function(_, a, b, c) assert(a and b and c); stats.tris += 1; return stats.tris end,
			SetFaceNormals = function(_, f, ids) assert(#ids == 3) end,
		}
	end,
	CreateMeshPartAsync = function(_, content, opts)
		assert(content == "OBJ", "content from object")
		return roblox.Instance.new("MeshPart")
	end,
}
local game = { GetService = function(_, n)
	if n == "RunService" then return RunService end
	if n == "AssetService" then return AssetService end
	return place:GetService(n)
end }
local workspace = { CurrentCamera = nil, BulkMoveTo = function(_, parts, cfs) for i, p in parts do p.CFrame = cfs[i] end end }
local cache = {}
local env
local function req(m)
	if cache[m] then return cache[m] end
	local e = setmetatable({ script = m }, { __index = env })
	local r = luau.load(m.Source, { debugName = m:GetFullName(), environment = e, injectGlobals = false })()
	cache[m] = r
	return r
end
-- Lune 0.8.9 CFrame.lookAt mirrors Y/Z; use a correct one (Roblox's own is right).
local CF = setmetatable({ lookAt = function(at, target, up)
	local f = (target - at).Unit
	local r = f:Cross(up or roblox.Vector3.new(0, 1, 0)).Unit
	local u = r:Cross(f)
	return roblox.CFrame.fromMatrix(at, r, u, -f)
end }, { __index = roblox.CFrame })
env = { game = game, workspace = workspace, require = req, Instance = roblox.Instance, Vector3 = roblox.Vector3, CFrame = CF, Color3 = roblox.Color3, Enum = roblox.Enum,
	Content = { fromObject = function() return "OBJ" end, fromUri = function(u) return u end },
	math = math, string = string, table = table, type = type, typeof = typeof, pairs = pairs, ipairs = ipairs, tostring = tostring, tonumber = tonumber, error = error, assert = assert,
	setmetatable = setmetatable, print = print, warn = print, select = select, pcall = pcall, next = next, os = { clock = function() return T end } }
local MV = req(place:GetService("ReplicatedStorage").Shared.Creatures.MutantVisuals)
local Config = req(place:GetService("ReplicatedStorage").Shared.Config.CreatureConfig)
local m = MV.build("BabySlime", "Normal", "Normal", false)
local function export(m)
local parts = {}
for _, p in m:GetChildren() do
	if p:IsA("BasePart") then
		local cf, s, c = p.CFrame, p.Size, p.Color
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		if mesh then s = s * mesh.Scale end
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		table.insert(parts, { name = p.Name, role = p:GetAttribute("Role"), side = p:GetAttribute("Side"), p = { cf.X, cf.Y, cf.Z }, s = { s.X, s.Y, s.Z },
			r = { r.X, r.Y, r.Z }, u = { u.X, u.Y, u.Z }, l = { l.X, l.Y, l.Z }, t = p.Transparency, col = { c.R, c.G, c.B }, mat = tostring(p.Material) })
	end
end
return parts
end
local parts = export(m)
-- Poses from the real SlimeRig: every part's placement per emotion, through a jump, and mid-blink.
local Rig = req(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Creatures.SlimeRig)
m.Parent = roblox.Instance.new("Folder")
local proxy = setmetatable({ GetPivot = function() return roblox.CFrame.new() end }, { __index = function(_, k)
	local v = m[k]
	if type(v) == "function" then return function(_, ...) return v(m, ...) end end
	return v
end })
local rig = Rig.new(proxy)
local poses, order = {}, {}
T = 0.05
for _, e in { "Neutral", "Happy", "Surprised", "Angry", "Sad", "Confident" } do
	rig:setEmotion(e); T += 1.0; stepFn(); poses[e] = export(m); table.insert(order, e)
end
rig:setEmotion("Neutral"); T += 1; stepFn()
local t0 = T
rig:jump()
for _, dt in { 0.1, 0.3, 0.62 } do T = t0 + dt; stepFn(); local k = "Jump " .. dt; poses[k] = export(m); table.insert(order, k) end
T = 10 * 3.6 + 0.08; stepFn(); poses.Blink = export(m); table.insert(order, "Blink")
local out = { config = Config.Models.BabySlime, parts = parts, height = m:GetAttribute("Height"), poses = poses, poseOrder = order }
fs.writeFile("blender/mutants/babyslime/reference.json", serde.encode("json", out, true))
print("[dump] Baby Slime parts:", #parts)
