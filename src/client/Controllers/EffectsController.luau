--!strict
-- Reusable juicy effects: floating text, particle bursts, capsule flight.
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local EffectsController = {}

local function anchor(position: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = position
	p.Parent = workspace
	return p
end

function EffectsController.floatingText(position: Vector3, text: string, color: Color3)
	local holder = anchor(position)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 80)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = t
	t.Parent = bb
	bb.Parent = holder
	local info = TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, info, { Position = position + Vector3.new(0, 6, 0) }):Play()
	TweenService:Create(t, info, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	Debris:AddItem(holder, 1.1)
end

function EffectsController.burst(position: Vector3, color: Color3, amount: number?)
	local holder = anchor(position)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0.6
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) })
	pe.Speed = NumberRange.new(25, 50)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Lifetime = NumberRange.new(0.6, 1.1)
	pe.Enabled = false
	pe.Parent = holder
	pe:Emit(amount or 60)
	Debris:AddItem(holder, 1.5)
end

-- Big DNA capsule model (cylinder + two caps), pivot at its centre.
function EffectsController.makeCapsule(color: Color3): Model
	local model = Instance.new("Model")
	model.Name = "DNACapsule"
	local function piece(shape: Enum.PartType, size: Vector3, offset: Vector3, c: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(90))
		p.Color = c
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.Parent = model
	end
	piece(Enum.PartType.Cylinder, Vector3.new(4, 3, 3), Vector3.zero, Color3.new(1, 1, 1), Enum.Material.Glass)
	piece(Enum.PartType.Ball, Vector3.one * 3, Vector3.new(0, 2, 0), color, Enum.Material.Neon)
	piece(Enum.PartType.Ball, Vector3.one * 3, Vector3.new(0, -2, 0), color, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 16
	light.Brightness = 2
	light.Parent = model:FindFirstChildWhichIsA("Part")
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.new(0, 0, 0)
	outline.Parent = model
	model.WorldPivot = CFrame.identity
	model:ScaleTo(1.5)
	return model
end

-- Flies a capsule on an arc; yields until it lands. Calls onStart(model) so the camera can follow.
function EffectsController.flyCapsule(from: Vector3, to: Vector3, color: Color3, onStart: (Model) -> ()): Model
	local capsule = EffectsController.makeCapsule(color)
	capsule:PivotTo(CFrame.new(from))
	capsule.Parent = workspace
	onStart(capsule)

	local distance = (to - from).Magnitude
	local duration = math.clamp(1.2 + distance / 2500, 1.2, 5)
	local arc = math.clamp(distance * 0.25, 40, 800)
	local t0 = os.clock()
	while true do
		local t = math.min((os.clock() - t0) / duration, 1)
		local pos = from:Lerp(to, t) + Vector3.new(0, arc * 4 * t * (1 - t), 0)
		capsule:PivotTo(CFrame.new(pos) * CFrame.Angles(t * 20, 0, t * 12))
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	capsule:PivotTo(CFrame.new(to + Vector3.new(0, 3.5, 0)))
	return capsule
end

return EffectsController
