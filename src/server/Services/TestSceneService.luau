--!strict
-- Minimal technical test scene: a flat platform and a spawn, plain Parts (allowed for
-- technical scenes only). The real Forest will be modular Blender assets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)

local TestSceneService = {}

function TestSceneService.Init()
	local P = DevConfig.Platform
	local folder = Instance.new("Folder")
	folder.Name = "TestScene"
	local ground = Instance.new("Part")
	ground.Name = "Platform"
	ground.Anchored = true
	ground.Size = Vector3.new(P.Size[1], P.Size[2], P.Size[3])
	ground.CFrame = CFrame.new(0, -P.Size[2] / 2, 0)
	ground.Color = Color3.fromHex(P.Color)
	ground.Material = Enum.Material.SmoothPlastic
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.Parent = folder
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 0.5, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Parent = folder
	folder.Parent = workspace
end

return TestSceneService
