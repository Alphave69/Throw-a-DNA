--!strict
-- Scripted camera for the throw flight and the reveal; restores the default camera after.
local RunService = game:GetService("RunService")

local CameraController = {}

local connection: RBXScriptConnection? = nil

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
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
