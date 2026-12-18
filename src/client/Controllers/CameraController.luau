--!strict
-- Scripted camera for the throw flight and the reveal; restores the default camera after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)

local CameraController = {}

local connection: RBXScriptConnection? = nil
local tween: Tween? = nil

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if tween then
		tween:Cancel()
		tween = nil
	end
end

-- Throw mode: ease the camera behind and above the character, looking down the valley (+Z).
function CameraController.aim(root: BasePart, valleyY: number)
	stop()
	local a = ThrowConfig.AimCamera
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local p = root.Position
	local goal = CFrame.lookAt(p + Vector3.new(0, a.Up, -a.Back), Vector3.new(p.X, valleyY, p.Z + a.LookAhead))
	local t = TweenService:Create(camera, TweenInfo.new(a.TweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal })
	tween = t
	t:Play()
end

function CameraController.follow(part: BasePart)
	stop()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	connection = RunService.RenderStepped:Connect(function()
		if part.Parent then
			local p = part.Position
			camera.CFrame = CFrame.lookAt(p + Vector3.new(0, 30, -60), p)
		end
	end)
end

function CameraController.focus(position: Vector3, height: number)
	stop()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local target = position + Vector3.new(0, height * 0.5, 0)
	local distance = math.max(30, height * 3)
	camera.CFrame = CFrame.lookAt(target + Vector3.new(0, distance * 0.35, -distance), target)
end

function CameraController.reset()
	stop()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end

return CameraController
