--!strict
-- Studio-only mutant preview: the imported Blender model on a neutral stage far from the play area,
-- soft light, a camera that frames the model (it fills most of the screen), drag to orbit, wheel to
-- zoom. Switch mutant, size, variant, animation (Sproutling) or emotion (Baby Slime).
-- Missing imports are reported in the panel; nothing is replaced by primitives.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local AssetLibrary = require(Shared.AssetLibrary)
local AssetConfig = require(Shared.Config.AssetConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local SizeConfig = require(Shared.Config.SizeConfig)
local VariantConfig = require(Shared.Config.VariantConfig)
local Ui = require(script.Parent.Parent.Debug.Ui)

local PreviewController = {}

local P = AssetConfig.Preview
local ORIGIN = Vector3.new(P.Position[1], P.Position[2], P.Position[3])
local LOOPED = { Idle = true, Walk = true, Sleep = true }

local active = false
local frame: Frame? = nil
local header: TextLabel? = nil
local body: ScrollingFrame? = nil
local stage: Folder? = nil
local model: Model? = nil
local tracks: { [string]: AnimationTrack } = {}
local animProblems: { string } = {}
local focus, radius = ORIGIN, 2
local yaw, pitch, zoom = math.rad(200), math.rad(12), 1
local dragging = false
local savedLight: { [string]: any } = {}
local connections: { RBXScriptConnection } = {}

local mutantIndex, sizeIndex, variantIndex = 1, 1, 1
local current = "Idle" -- animation or emotion

local function say(text: string, color: Color3)
	if header then
		header.Text = text
		header.TextColor3 = color
	end
end

local function mutantKey(): string
	return MutantConfig.List[mutantIndex].Model
end

local function buildStage()
	local folder = Instance.new("Folder")
	folder.Name = "MutantPreviewStage"
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Shape = Enum.PartType.Cylinder
	floor.Anchored = true
	floor.Size = Vector3.new(P.Floor[2], P.Floor[1], P.Floor[3])
	floor.CFrame = CFrame.new(ORIGIN - Vector3.new(0, P.Floor[2] / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	floor.Color = Color3.fromHex(P.FloorColor)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = folder
	folder.Parent = workspace
	stage = folder
end

local function playClip(name: string)
	for n, t in tracks do
		if n ~= name and t.IsPlaying then
			t:Stop(0.2)
		end
	end
	local t = tracks[name]
	if t then
		t.Looped = LOOPED[name] == true
		t:Play(0.2)
	end
	current = name
end

local function setEmotion(name: string)
	local m = model
	local e = (AssetConfig.Mutants :: any)[mutantKey()].Emotions
	if not (m and e and e[name]) then
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local base = d:GetAttribute("BaseTransparency")
			if type(base) == "number" then
				d.Transparency = base
			end
		end
	end
	for _, n in e[name].Show do
		local p = m:FindFirstChild(n, true)
		if p and p:IsA("BasePart") then
			p.Transparency = 0
		end
	end
	for _, n in e[name].Hide do
		local p = m:FindFirstChild(n, true)
		if p and p:IsA("BasePart") then
			p.Transparency = 1
		end
	end
	current = name
end

local function spawn()
	if model then
		model:Destroy()
		model = nil
	end
	tracks, animProblems = {}, {}
	local key = mutantKey()
	local m, err = AssetLibrary.mutant(key)
	if not m then
		say("Модель не импортирована.\n" .. tostring(err), Ui.Colors.Error)
		return
	end
	m:ScaleTo(SizeConfig.List[sizeIndex].Scale)
	local cf, size = m:GetBoundingBox()
	-- stand on the floor, face the default camera
	m:PivotTo(m:GetPivot() + (ORIGIN + Vector3.new(0, size.Y / 2, 0) - cf.Position))
	AssetLibrary.applyVariant(m, VariantConfig.List[variantIndex].Id)
	m.Parent = stage
	model = m
	cf, size = m:GetBoundingBox()
	focus, radius = cf.Position, math.max(size.X, size.Y, size.Z) / 2

	local anims, problems = AssetLibrary.animations(m)
	animProblems = problems
	if next(anims) then
		local animator = AssetLibrary.animator(m)
		for name, a in anims do
			local ok, track = pcall(animator.LoadAnimation, animator, a)
			if ok then
				tracks[name] = track
			else
				table.insert(animProblems, name .. ": " .. tostring(track))
			end
		end
	end
	if tracks[current] then
		playClip(current)
	elseif tracks.Idle then
		playClip("Idle")
	else
		current = "Neutral"
		setEmotion("Neutral")
	end
	say(string.format("%s · %s · %s — высота %.1f studs", MutantConfig.List[mutantIndex].Name, SizeConfig.List[sizeIndex].Id, VariantConfig.List[variantIndex].Id, size.Y), Ui.Colors.Ok)
end

local render: () -> ()

local function choice(parent: Instance, items: { string }, selected: number, onPick: (number) -> ())
	local row = Ui.row(parent)
	for i, text in items do
		local b = Ui.button(row, text, function()
			onPick(i)
		end)
		if i == selected then
			b.BackgroundColor3 = Color3.fromRGB(90, 140, 40)
		end
	end
end

render = function()
	local b = body
	if not b then
		return
	end
	Ui.clear(b)
	Ui.label(b, "Камера: зажми ЛКМ или ПКМ и тяни — вращение, колесо — приближение.", Ui.Colors.Muted)
	Ui.button(b, "Сбросить камеру", function()
		yaw, pitch, zoom = math.rad(200), math.rad(12), 1
	end)

	Ui.label(b, "Мутант", Ui.Colors.Accent, 20)
	local names = {}
	for i, def in MutantConfig.List do
		names[i] = def.Name
	end
	choice(b, names, mutantIndex, function(i)
		mutantIndex, current = i, "Idle"
		spawn()
		render()
	end)

	Ui.label(b, "Размер", Ui.Colors.Accent, 20)
	local sizes = {}
	for i, s in SizeConfig.List do
		sizes[i] = s.Id
	end
	choice(b, sizes, sizeIndex, function(i)
		sizeIndex = i
		spawn()
		render()
	end)

	Ui.label(b, "Разновидность", Ui.Colors.Accent, 20)
	local variants = {}
	for i, v in VariantConfig.List do
		variants[i] = v.Id
	end
	choice(b, variants, variantIndex, function(i)
		variantIndex = i
		if model then
			AssetLibrary.applyVariant(model, VariantConfig.List[i].Id)
		end
		render()
	end)

	local cfg = (AssetConfig.Mutants :: any)[mutantKey()]
	if #cfg.Animations > 0 then
		Ui.label(b, "Анимации (из Blender)", Ui.Colors.Accent, 20)
		for _, name in cfg.Animations do
			local found = (tracks :: any)[name] ~= nil
			Ui.button(b, name .. (if name == current then "  ◀" elseif found then "" else " — не импортирована"), if found
				then function()
					playClip(name)
					render()
				end
				else nil, found)
		end
		if model and next(tracks :: any) == nil then
			Ui.label(b, "Анимации не найдены в модели: импортируй их через Animation Editor (docs/IMPORT_ASSETS.md, шаг 3).", Ui.Colors.Gold)
		end
		for _, p in animProblems do
			Ui.label(b, "Ошибка анимации: " .. p, Ui.Colors.Error)
		end
	end
	if cfg.Emotions then
		Ui.label(b, "Эмоции", Ui.Colors.Accent, 20)
		for _, name in { "Neutral", "Happy" } do
			Ui.button(b, name .. (if name == current then "  ◀" else ""), function()
				setEmotion(name)
				render()
			end)
		end
		Ui.label(b, "У Blender-модели Baby Slime нет костей: только эмоции частями и покачивание. Анимации — отдельной задачей.", Ui.Colors.Muted)
	end
end

local function updateCamera()
	local cam = workspace.CurrentCamera
	local m = model
	if m and next(tracks) == nil then
		-- gentle idle bob for models without clips (Baby Slime)
		local _, size = m:GetBoundingBox()
		local pivot = m:GetPivot()
		local base = m:GetAttribute("BaseY")
		if type(base) ~= "number" then
			base = pivot.Position.Y
			m:SetAttribute("BaseY", base)
		end
		local y = (base :: number) + math.sin(os.clock() * 2.2) * size.Y * 0.025
		m:PivotTo(pivot + Vector3.new(0, y - pivot.Position.Y, 0))
	end
	local fov = math.rad(cam.FieldOfView)
	local dist = radius / math.tan(fov / 2) / P.FillScreen * zoom + radius * 0.5
	local dir = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
	cam.CFrame = CFrame.lookAt(focus + dir * dist, focus)
end

function PreviewController.setActive(on: boolean)
	if on == active then
		return
	end
	active = on
	if frame then
		frame.Visible = on
	end
	local cam = workspace.CurrentCamera
	if on then
		savedLight = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation }
		Lighting.Ambient = Color3.fromRGB(150, 150, 158) -- soft fill so the shaded side keeps detail
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 158)
		Lighting.ExposureCompensation = 0.1
		buildStage()
		spawn()
		render()
		cam.CameraType = Enum.CameraType.Scriptable
		table.insert(connections, RunService.RenderStepped:Connect(updateCamera))
		table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
				dragging = true
			end
		end))
		table.insert(connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
				dragging = false
			end
		end))
		table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
			if input.UserInputType == Enum.UserInputType.MouseMovement and dragging then
				yaw -= input.Delta.X * 0.008
				pitch = math.clamp(pitch + input.Delta.Y * 0.006, math.rad(-20), math.rad(70))
			elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
				zoom = math.clamp(zoom * (if input.Position.Z > 0 then 0.88 else 1.14), 0.35, 4)
			end
		end))
	else
		for _, c in connections do
			c:Disconnect()
		end
		connections = {}
		dragging = false
		if stage then
			stage:Destroy()
			stage, model = nil, nil
		end
		for k, v in savedLight do
			(Lighting :: any)[k] = v
		end
		cam.CameraType = Enum.CameraType.Custom
	end
end

function PreviewController.mount(gui: ScreenGui)
	local f, h, b = Ui.panel(gui, UDim2.new(1, -372, 0, 64), 360)
	frame, header, body = f, h, b
	f.Visible = false
end

return PreviewController
