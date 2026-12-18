--!strict
-- Mutation reveal at the landing spot: capsule grows + glows, black silhouette, then the mutant.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local MutantVisuals = require(Shared.MutantVisuals)
local MutantConfig = require(Shared.Config.MutantConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local CameraController = require(script.Parent.CameraController)
local EffectsController = require(script.Parent.EffectsController)
local UIController = require(script.Parent.UIController)
local SlimeRig = require(script.Parent.Parent.Creatures.SlimeRig)
local SproutRig = require(script.Parent.Parent.Creatures.SproutRig)

local RevealController = {}

local function tweenScale(model: Model, from: number, to: number, duration: number)
	local value = Instance.new("NumberValue")
	value.Value = from
	value.Changed:Connect(function(v)
		model:ScaleTo(v)
	end)
	local tween = TweenService:Create(value, TweenInfo.new(duration, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = to })
	tween:Play()
	tween.Completed:Wait()
	value:Destroy()
end

-- Yields for the whole sequence, then cleans up.
function RevealController.play(result: Types.ThrowResult, capsule: Model, ground: Vector3)
	local def = MutantConfig.ById[result.Mutant.MutantId]
	local rarityColor = Color3.fromHex(RarityConfig.List[def.RarityIndex].Color)
	local height = MutantVisuals.height(def.Id, result.Mutant.Size)
	CameraController.focus(ground, math.max(height, 12))

	-- 1. Capsule grows, glows and shakes.
	for _, p in capsule:GetDescendants() do
		if p:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(1.2), { Color = rarityColor }):Play()
		elseif p:IsA("PointLight") then
			TweenService:Create(p, TweenInfo.new(1.2), { Brightness = 8, Range = 40, Color = rarityColor }):Play()
		end
	end
	local base = capsule:GetPivot()
	local shaking = RunService.RenderStepped:Connect(function()
		capsule:PivotTo(base * CFrame.new(math.random() - 0.5, 0, math.random() - 0.5) * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.2))
	end)
	tweenScale(capsule, capsule:GetScale(), 4, 1.2)
	shaking:Disconnect()
	EffectsController.burst(capsule:GetPivot().Position, rarityColor, 80)
	capsule:Destroy()

	-- 2. Black silhouette.
	local silhouette = MutantVisuals.build(def.Id, result.Mutant.Size, result.Mutant.Mutation, true)
	silhouette:PivotTo(CFrame.new(ground)) -- front (-Z) faces the camera
	silhouette.Parent = workspace
	task.wait(1)

	-- 3. Reveal.
	silhouette:Destroy()
	local mutant = MutantVisuals.build(def.Id, result.Mutant.Size, result.Mutant.Mutation, false)
	mutant:PivotTo(CFrame.new(ground)) -- front (-Z) faces the camera
	mutant.Parent = workspace
	EffectsController.burst(ground + Vector3.new(0, height / 2, 0), rarityColor, 120)
	UIController.showMutantCard(result)
	-- Hand-made creatures come alive (Hatch Celebration): the slime beams and hops, Sproutling
	-- is surprised first, then joyful and hops.
	local rigKind = mutant:GetAttribute("Rig")
	local stopRig: (() -> ())? = nil
	if rigKind == "Slime" then
		local r = SlimeRig.new(mutant)
		r:setEmotion("Happy")
		r:jump(2)
		stopRig = function()
			r:destroy()
		end
	elseif rigKind == "Sprout" then
		local r = SproutRig.new(mutant)
		r:play("Hatch")
		stopRig = function()
			r:destroy()
		end
	end

	local rainbow: RBXScriptConnection? = nil
	if mutant:GetAttribute("Rainbow") then
		rainbow = RunService.RenderStepped:Connect(function()
			local c = Color3.fromHSV(os.clock() * 0.5 % 1, 0.8, 1)
			for _, p in mutant:GetChildren() do
				if p:IsA("BasePart") and p:GetAttribute("Tint") then
					p.Color = c
				end
			end
		end)
	end
	task.wait(3.5)
	if rainbow then
		rainbow:Disconnect()
	end
	if stopRig then
		stopRig()
	end
	mutant:Destroy()
end

return RevealController
