--!strict
-- Reusable decoration templates. Each builds a few chunky studded blocks around a
-- ground CFrame (y = ground, front = -Z). `s` scales the whole prop.
local Parts = require(script.Parent.Parts)

local hex = Parts.hex
local P = Enum.PartType
local M = Enum.Material

type Colors = { Main: Color3, Accent: Color3, Dark: Color3 }

local Props = {}

local function blk(parent: Instance, name: string, base: CFrame, s: number, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?, rot: Vector3?): Part
	local r = rot or Vector3.zero
	local cf = base * CFrame.new(offset * s) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
	return Parts.part(parent, name, size * s, cf, color, material, shape)
end

-- Vertical cylinder helper in prop space.
local function cyl(parent: Instance, name: string, base: CFrame, s: number, height: number, diameter: number, offset: Vector3, color: Color3, material: Enum.Material?): Part
	return Parts.cylinder(parent, name, height * s, diameter * s, base * CFrame.new(offset * s), color, material)
end

local TRUNK = hex("#8A5A2B")

-- Nature ------------------------------------------------------------------

function Props.Tree(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Trunk", base, s, Vector3.new(3, 12, 3), Vector3.new(0, 6, 0), TRUNK)
	blk(parent, "Leaves", base, s, Vector3.new(14, 8, 14), Vector3.new(0, 15, 0), c.Main)
	blk(parent, "LeavesTop", base, s, Vector3.new(9, 5, 9), Vector3.new(0, 21.5, 0), c.Main:Lerp(Color3.new(1, 1, 1), 0.2))
end

function Props.Pine(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Trunk", base, s, Vector3.new(3, 8, 3), Vector3.new(0, 4, 0), TRUNK)
	blk(parent, "Layer1", base, s, Vector3.new(14, 5, 14), Vector3.new(0, 10.5, 0), c.Main)
	blk(parent, "Layer2", base, s, Vector3.new(10, 5, 10), Vector3.new(0, 15.5, 0), c.Main:Lerp(Color3.new(1, 1, 1), 0.12))
	blk(parent, "Layer3", base, s, Vector3.new(6, 5, 6), Vector3.new(0, 20.5, 0), c.Main:Lerp(Color3.new(1, 1, 1), 0.25))
end

function Props.Bush(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Bush", base, s, Vector3.new(8, 5, 8), Vector3.new(0, 2.5, 0), c.Main)
	blk(parent, "BushTop", base, s, Vector3.new(6, 4, 6), Vector3.new(2.5, 5, 1.5), c.Main:Lerp(Color3.new(1, 1, 1), 0.15))
end

function Props.Rock(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Rock", base, s, Vector3.new(10, 6, 9), Vector3.new(0, 3, 0), c.Dark)
	blk(parent, "RockTop", base, s, Vector3.new(6, 4, 6), Vector3.new(-1.5, 8, 1), c.Dark:Lerp(Color3.new(1, 1, 1), 0.15))
end

function Props.Flower(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Stem", base, s, Vector3.new(1, 6, 1), Vector3.new(0, 3, 0), hex("#3FBF3F"))
	blk(parent, "Petals", base, s, Vector3.new(4.5, 4.5, 1.5), Vector3.new(0, 7.5, 0), c.Accent)
	blk(parent, "Centre", base, s, Vector3.new(1.8, 1.8, 1.8), Vector3.new(0, 7.5, 0), hex("#FFE135"))
end

function Props.Mushroom(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Stem", base, s, Vector3.new(3, 6, 3), Vector3.new(0, 3, 0), hex("#FFF4DE"))
	blk(parent, "Cap", base, s, Vector3.new(11, 3, 11), Vector3.new(0, 7.5, 0), c.Accent)
	blk(parent, "CapTop", base, s, Vector3.new(7, 2, 7), Vector3.new(0, 10, 0), c.Accent:Lerp(Color3.new(1, 1, 1), 0.2))
end

function Props.Crystal(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Crystal", base, s, Vector3.new(3.5, 13, 3.5), Vector3.new(0, 6, 0), c.Accent, M.Glass, nil, Vector3.new(0, 20, 10))
	blk(parent, "CrystalSmall", base, s, Vector3.new(2.5, 7, 2.5), Vector3.new(3, 3, 1), c.Accent, M.Neon, nil, Vector3.new(0, -10, -20))
end

function Props.Coral(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Coral", base, s, Vector3.new(3, 10, 3), Vector3.new(0, 5, 0), c.Accent)
	blk(parent, "CoralBranch", base, s, Vector3.new(2.5, 7, 2.5), Vector3.new(3, 6, 0), c.Accent, nil, nil, Vector3.new(0, 0, -25))
	blk(parent, "CoralBranch", base, s, Vector3.new(2.5, 6, 2.5), Vector3.new(-2.8, 6.5, 1), c.Accent:Lerp(Color3.new(1, 1, 1), 0.2), nil, nil, Vector3.new(0, 0, 25))
end

function Props.Cactus(parent: Instance, base: CFrame, s: number, c: Colors)
	local green = hex("#3FA34D")
	blk(parent, "Cactus", base, s, Vector3.new(4, 14, 4), Vector3.new(0, 7, 0), green)
	blk(parent, "Arm", base, s, Vector3.new(5, 2.5, 2.5), Vector3.new(3.5, 6, 0), green)
	blk(parent, "ArmUp", base, s, Vector3.new(2.3, 5, 2.3), Vector3.new(5.5, 9, 0), green) -- thinner than Arm: no shared faces
end

function Props.Pillar(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Pillar", base, s, Vector3.new(6, 18, 6), Vector3.new(0, 9, 0), c.Dark:Lerp(Color3.new(1, 1, 1), 0.4))
	blk(parent, "PillarCap", base, s, Vector3.new(8, 2, 8), Vector3.new(0, 19, 0), c.Accent)
end

function Props.Lollipop(parent: Instance, base: CFrame, s: number, c: Colors)
	blk(parent, "Stick", base, s, Vector3.new(1, 10, 1), Vector3.new(0, 5, 0), hex("#FFFFFF"))
	blk(parent, "Candy", base, s, Vector3.new(8, 8, 8), Vector3.new(0, 13, 0), c.Accent, M.SmoothPlastic, P.Ball)
end

-- Science -----------------------------------------------------------------

function Props.TestTube(parent: Instance, base: CFrame, s: number, liquid: Color3)
	blk(parent, "Stand", base, s, Vector3.new(6, 1, 6), Vector3.new(0, 0.5, 0), hex("#4A4E5A"))
	cyl(parent, "Tube", base, s, 14, 4, Vector3.new(0, 8, 0), hex("#DDF6FF"), M.Glass).Transparency = 0.4
	cyl(parent, "Liquid", base, s, 8, 3.2, Vector3.new(0, 5.2, 0), liquid, M.Neon)
end

function Props.Flask(parent: Instance, base: CFrame, s: number, liquid: Color3)
	blk(parent, "Bulb", base, s, Vector3.new(8, 8, 8), Vector3.new(0, 4, 0), hex("#DDF6FF"), M.Glass, P.Ball).Transparency = 0.4
	blk(parent, "Liquid", base, s, Vector3.new(6, 6, 6), Vector3.new(0, 3.6, 0), liquid, M.Neon, P.Ball)
	cyl(parent, "Neck", base, s, 5, 3, Vector3.new(0, 10, 0), hex("#DDF6FF"), M.Glass).Transparency = 0.4
end

function Props.Generator(parent: Instance, base: CFrame, s: number, glow: Color3)
	blk(parent, "Base", base, s, Vector3.new(10, 2, 10), Vector3.new(0, 1, 0), hex("#4A4E5A"))
	cyl(parent, "Body", base, s, 8, 7, Vector3.new(0, 6, 0), hex("#C9D3E0"), M.SmoothPlastic)
	cyl(parent, "Coil", base, s, 1, 8.4, Vector3.new(0, 4.5, 0), glow, M.Neon)
	cyl(parent, "Coil", base, s, 1, 8.4, Vector3.new(0, 7.5, 0), glow, M.Neon)
	blk(parent, "Orb", base, s, Vector3.new(4, 4, 4), Vector3.new(0, 11.5, 0), glow, M.Neon, P.Ball)
end

-- Structures --------------------------------------------------------------

-- Toy fence along a polyline of ground points: one post per `spacing` studs (corner posts
-- are shared, never doubled) and two rails per segment. Rails end at post centres, so
-- every rail end is buried inside a post.
function Props.Fence(parent: Instance, points: { Vector3 }, height: number, spacing: number, postW: number, railW: number, wood: Color3, post: Color3)
	local postH = height
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local delta = b - a
		local length = delta.Magnitude
		local dir = delta.Unit
		local rot = CFrame.lookAt(a, b).Rotation -- -Z along the segment
		local posts = math.max(1, math.ceil(length / spacing))
		for k = if i == 1 then 0 else 1, posts do
			local p = a + dir * (length * k / posts)
			Parts.part(parent, "Post", Vector3.new(postW, postH, postW), CFrame.new(p + Vector3.new(0, postH / 2, 0)) * rot, post)
		end
		for _, h in { height * 0.35, height * 0.8 } do
			Parts.part(parent, "Rail", Vector3.new(railW, railW, length), CFrame.new(a + delta / 2 + Vector3.new(0, h, 0)) * rot, wood)
		end
	end
end

-- Striped awning roof (alternating colours) centred on cf.
function Props.Awning(parent: Instance, cf: CFrame, width: number, depth: number, a: Color3, b: Color3)
	local stripes = 4
	local w = width / stripes
	for i = 1, stripes do
		Parts.part(parent, "Awning", Vector3.new(w, 1.2, depth), cf * CFrame.new(-width / 2 + w * (i - 0.5), 0, 0), if i % 2 == 1 then a else b)
	end
end

-- Blocky cartoon NPC (~16 studs at s = 1), facing -Z.
function Props.Npc(parent: Instance, base: CFrame, s: number, shirt: Color3, hat: Color3)
	local skin = hex("#FFD7A8")
	local pants = hex("#3B4A8C")
	blk(parent, "Leg", base, s, Vector3.new(2, 5, 2), Vector3.new(-1.1, 2.5, 0), pants)
	blk(parent, "Leg", base, s, Vector3.new(2, 5, 2), Vector3.new(1.1, 2.5, 0), pants)
	blk(parent, "Torso", base, s, Vector3.new(4.4, 5, 2.4), Vector3.new(0, 7.5, 0), shirt)
	blk(parent, "Arm", base, s, Vector3.new(1.8, 5, 1.8), Vector3.new(-3.2, 7.5, 0), skin)
	blk(parent, "Arm", base, s, Vector3.new(1.8, 5, 1.8), Vector3.new(3.2, 7.5, 0), skin)
	blk(parent, "Head", base, s, Vector3.new(3.6, 3.6, 3.6), Vector3.new(0, 11.8, 0), skin)
	blk(parent, "Eye", base, s, Vector3.new(0.6, 1, 0.2), Vector3.new(-0.7, 12.2, -1.85), Color3.new(0, 0, 0))
	blk(parent, "Eye", base, s, Vector3.new(0.6, 1, 0.2), Vector3.new(0.7, 12.2, -1.85), Color3.new(0, 0, 0))
	blk(parent, "HatBrim", base, s, Vector3.new(5.2, 0.6, 5.2), Vector3.new(0, 13.9, 0), hat)
	blk(parent, "HatTop", base, s, Vector3.new(3.8, 2.5, 3.8), Vector3.new(0, 15.4, 0), hat)
end

-- Places one decoration by template name ("Tree", "Rock", ...).
function Props.place(kind: string, parent: Instance, base: CFrame, s: number, c: Colors)
	local fn = (Props :: any)[kind]
	if fn then
		fn(parent, base, s, c)
	end
end

return Props
