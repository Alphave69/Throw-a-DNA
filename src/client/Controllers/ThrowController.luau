--!strict
-- Throw flow on the client: timing slider -> server resolves -> flight -> reveal.
-- The slider is only a display: the server computes accuracy from its own clock.
-- Walking onto the orange strip starts throw mode: the character stops and faces the valley,
-- movement/jumping/turning are locked, the camera eases forward, then the timing slider runs.
-- Controls and camera always come back: after the throw, on error, on death, or after
-- ThrowConfig.MaxLockSeconds at the latest. To throw again the player walks out (past the
-- server's padding) and back in. The server checks zone, session and cooldown itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Formulas = require(Shared.Formulas)
local CapsuleConfig = require(Shared.Config.CapsuleConfig)
local ThrowConfig = require(Shared.Config.ThrowConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local UIController = require(script.Parent.UIController)
local CameraController = require(script.Parent.CameraController)
local EffectsController = require(script.Parent.EffectsController)
local RevealController = require(script.Parent.RevealController)

local Remotes = ReplicatedStorage.Remotes
local player = Players.LocalPlayer

local ThrowController = {}

local armed = true
local aborted = false -- set when the character dies mid-throw; ends the slider early

local function buildSlider(): (Frame, Frame)
	local frame = UIController.panel(UIController.Gui, UDim2.fromOffset(700, 190), UDim2.new(0.5, -350, 1, -260), Color3.fromHex("#1F2233"))
	UIController.text(frame, "TAP / CLICK / SPACE TO THROW!", UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 8), Color3.fromHex("#FFE135"))
	local bar = UIController.panel(frame, UDim2.new(1, -40, 0, 70), UDim2.fromOffset(20, 64), Color3.new(1, 1, 1))
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#FF4F6D")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("#5BD95B")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#FF4F6D")),
	})
	gradient.Parent = bar
	local marker = UIController.panel(bar, UDim2.new(0, 14, 1, 24), UDim2.new(0, -7, 0, -12), Color3.new(1, 1, 1))
	return frame, marker
end

-- Shows the slider until the player presses (or time runs out). Yields.
local function runSlider()
	local frame, marker = buildSlider()
	local t0 = os.clock()
	local pressed = false
	local connections = {
		RunService.RenderStepped:Connect(function()
			marker.Position = UDim2.new(Formulas.sliderPosition(os.clock() - t0), -7, 0, -12)
		end),
		UserInputService.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
				pressed = true
			end
		end),
	}
	while not pressed and not aborted and os.clock() - t0 < ThrowConfig.MaxWindowSeconds - 1 do
		task.wait()
	end
	for _, c in connections do
		c:Disconnect()
	end
	frame:Destroy()
end

local function throw()
	local ok, info = Remotes.ThrowStart:InvokeServer()
	if not ok then
		UIController.toast(tostring(info))
		return
	end
	runSlider()
	if aborted then
		return -- the unreleased session simply expires on the server
	end
	local released, result = Remotes.ThrowRelease:InvokeServer(info.ThrowId)
	if not released then
		UIController.toast(tostring(result))
		return
	end
	local r = result :: Types.ThrowResult

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root then root.Position + Vector3.new(0, 4, 0) else Vector3.new(0, 6, WorldConfig.ThrowZone.ZMax)
	-- Lands on the valley floor below the plateau cliff.
	local spread = WorldConfig.ThrowZone.LandingSpreadX
	local ground = Vector3.new((math.random() * 2 - 1) * spread, WorldConfig.Corridor.FloorY, WorldConfig.ThrowOriginZ + r.Distance)
	local state = UIController.State
	local capsuleDef = CapsuleConfig.ById[if state then state.EquippedCapsule else CapsuleConfig.Default]

	local capsule = EffectsController.flyCapsule(from, ground, Color3.fromHex(capsuleDef.Color), function(model)
		CameraController.follow(model:FindFirstChildWhichIsA("BasePart") :: BasePart)
	end)
	RevealController.play(r, capsule, ground)
end

-- Freezes the character facing +Z. Returns an idempotent restore function.
local function lockCharacter(humanoid: Humanoid, root: BasePart): () -> ()
	local saved = {
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		AutoRotate = humanoid.AutoRotate,
	}
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.AutoRotate = false
	humanoid:Move(Vector3.zero)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
	local p = root.Position
	root.CFrame = CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
	local done = false
	return function()
		if done then
			return
		end
		done = true
		if humanoid.Parent then
			humanoid.WalkSpeed = saved.WalkSpeed
			humanoid.JumpPower = saved.JumpPower
			humanoid.JumpHeight = saved.JumpHeight
			humanoid.AutoRotate = saved.AutoRotate
		end
	end
end

local function throwMode(humanoid: Humanoid, root: BasePart)
	aborted = false
	local restoreCharacter = lockCharacter(humanoid, root)
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		restoreCharacter()
		CameraController.reset()
	end
	local died = humanoid.Died:Connect(function()
		aborted = true
		finish()
	end)
	task.delay(ThrowConfig.MaxLockSeconds, finish) -- never lock forever

	CameraController.aim(root, WorldConfig.Corridor.FloorY)
	local results = { pcall(throw) }
	if not results[1] then
		warn("[ThrowController] " .. tostring(results[2]))
	end
	died:Disconnect()
	finish()
	-- The flight/reveal may have taken the camera again after an early finish (death, watchdog).
	CameraController.reset()
end

function ThrowController.Start()
	local pad = WorldConfig.ThrowZone.ServerPadding
	while true do
		task.wait(0.1)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local p = root.Position
			if not Formulas.inThrowZone(p.X, p.Z, pad) then
				armed = true
			elseif armed and Formulas.inThrowZone(p.X, p.Z) then
				armed = false -- one throw per entry, even if the server refuses
				throwMode(humanoid, root)
			end
		end
	end
end

return ThrowController
