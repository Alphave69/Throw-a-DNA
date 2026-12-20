--!strict
-- Studio-only preview stand of the technical test scene for hand-made creatures (Baby Slime, Sproutling).
-- Runs only in Roblox Studio play tests and only on this client: nothing is replicated,
-- nothing runs in live servers. Disable with CreatureConfig.Preview.Enabled = false.
-- Panel: model switch, side-by-side comparison, emotions, actions (jump / walk / happy /
-- sleep / hatch), turntable, light on/off, size tier, teleport next to it, height ratio.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local SizeConfig = require(Shared.Config.SizeConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local MutantVisuals = require(Shared.Creatures.MutantVisuals)
local SlimeRig = require(script.Parent.Parent.Creatures.SlimeRig)
local SproutRig = require(script.Parent.Parent.Creatures.SproutRig)

local CreaturePreviewController = {}

local FONT = Enum.Font.FredokaOne

-- One shape for both rigs so the panel does not care which creature it drives.
type Stand = {
	model: Model,
	setEmotion: (string) -> (),
	setPivot: (CFrame) -> (),
	action: (string) -> (),
	busy: () -> boolean,
	destroy: () -> (),
}

local SPROUT_ACTIONS = {
	{ "Покой", "Idle" },
	{ "Ходьба", "Walk" },
	{ "Радость", "Happy" },
	{ "Сон", "Sleep" },
	{ "Вылупление", "Hatch" },
}

local function mutantIdFor(modelKey: string): string?
	for _, def in MutantConfig.List do
		if def.Model == modelKey then
			return def.Id
		end
	end
	return nil
end

local function spawnStand(modelKey: string, sizeId: string, light: boolean, at: CFrame): Stand?
	local mutantId = mutantIdFor(modelKey)
	if not mutantId then
		return nil
	end
	local m = MutantVisuals.build(mutantId, sizeId, "Normal", false, not light)
	m.Name = "CreaturePreview_" .. modelKey
	m:PivotTo(at)
	m.Parent = workspace
	if CreatureConfig.Models[modelKey].Rig == "Sprout" then
		local r = SproutRig.new(m)
		r:setPivot(at)
		return {
			model = m,
			setEmotion = function(e) r:setEmotion(e) end,
			setPivot = function(cf) r:setPivot(cf) end,
			action = function(a) r:play(a) end,
			busy = function() return r:currentAction() ~= "Idle" end,
			destroy = function()
				r:destroy()
				m:Destroy()
			end,
		}
	end
	local r = SlimeRig.new(m)
	return {
		model = m,
		setEmotion = function(e) r:setEmotion(e) end,
		setPivot = function(cf) r:setPivot(cf) end,
		action = function(_) r:jump() end,
		busy = function() return r:isJumping() end,
		destroy = function()
			r:destroy()
			m:Destroy()
		end,
	}
end

local function button(parent: Instance, text: string, order: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 30)
	b.LayoutOrder = order
	b.BackgroundColor3 = Color3.fromRGB(45, 52, 80)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = FONT
	b.TextScaled = true
	b.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = b
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

function CreaturePreviewController.Start()
	local P = CreatureConfig.Preview
	if not (P.Enabled and RunService:IsStudio()) then
		return
	end
	local player = Players.LocalPlayer
	local spot = CFrame.new(P.Position[1], P.Position[2], P.Position[3]) * CFrame.Angles(0, math.pi, 0) -- face the spawn (-Z)

	local modelIndex = math.max(table.find(P.Models, P.Model) or 1, 1)
	local sizeIndex, spinning, autoJump, light, compare = 1, false, false, true, false
	local stand: Stand? = nil
	local other: Stand? = nil
	local emotion = "Neutral"
	local angle = 0
	local lastAction = "Idle"

	local function modelKey(): string
		return P.Models[modelIndex]
	end

	local function rebuild()
		if stand then
			stand.destroy()
		end
		if other then
			other.destroy()
		end
		stand, other = nil, nil
		local s = spawnStand(modelKey(), SizeConfig.List[sizeIndex].Id, light, spot * CFrame.Angles(0, angle, 0))
		if not s then
			return
		end
		s.setEmotion(emotion)
		stand = s
		if compare then
			-- the other creature at Normal size on the LEFT (Sproutling walks in a circle to its right)
			local otherKey = P.Models[modelIndex % #P.Models + 1]
			local gap = (s.model:GetAttribute("Height") :: number) * 0.55 + 2.5
			other = spawnStand(otherKey, SizeConfig.List[1].Id, light, spot * CFrame.new(-gap, 0, 0))
		end
	end
	rebuild()

	local gui = Instance.new("ScreenGui")
	gui.Name = "CreaturePreview"
	gui.ResetOnSpawn = false
	local panel = Instance.new("ScrollingFrame")
	panel.Size = UDim2.new(0, 210, 1, -90)
	panel.Position = UDim2.new(1, -222, 0, 70)
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.ScrollBarThickness = 6
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[side] = UDim.new(0, 8)
	end
	pad.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 26)
	title.BackgroundTransparency = 1
	title.Font = FONT
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(182, 255, 59)
	title.LayoutOrder = 0
	title.Parent = panel
	local info = title:Clone()
	info.Size = UDim2.new(1, 0, 0, 40)
	info.TextColor3 = Color3.new(1, 1, 1)
	info.LayoutOrder = 1
	info.Parent = panel

	-- Emotion and action buttons depend on the creature, so they live in their own frame.
	local section = Instance.new("Frame")
	section.Size = UDim2.new(1, 0, 0, 0)
	section.AutomaticSize = Enum.AutomaticSize.Y
	section.BackgroundTransparency = 1
	section.LayoutOrder = 20
	section.Parent = panel
	local sectionList = list:Clone()
	sectionList.Parent = section

	local autoBtn: TextButton? = nil
	local function fillSection()
		for _, child in section:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		local key = modelKey()
		local cfg = CreatureConfig.Models[key]
		title.Text = "Предпросмотр: " .. cfg.Name
		local sprout = cfg.Rig == "Sprout"
		local emotions: { string } = if sprout then CreatureConfig.SproutEmotionOrder else CreatureConfig.EmotionOrder
		if not table.find(emotions, emotion) then
			emotion = "Neutral"
		end
		for i, name in emotions do
			button(section, name, i, function()
				emotion = name
				if stand then
					stand.setEmotion(name)
				end
			end)
		end
		autoBtn = nil
		if sprout then
			for i, pair in SPROUT_ACTIONS do
				button(section, pair[1], 20 + i, function()
					lastAction = pair[2]
					if stand then
						stand.action(pair[2])
					end
				end)
			end
		else
			button(section, "Прыжок", 21, function()
				if stand then
					stand.action("Jump")
				end
			end)
			local b: TextButton
			b = button(section, "Авто-прыжки: " .. (if autoJump then "вкл" else "выкл"), 22, function()
				autoJump = not autoJump
				b.Text = "Авто-прыжки: " .. (if autoJump then "вкл" else "выкл")
			end)
			autoBtn = b
		end
	end
	fillSection()

	local modelBtn: TextButton
	modelBtn = button(panel, "Модель: " .. CreatureConfig.Models[modelKey()].Name, 10, function()
		modelIndex = modelIndex % #P.Models + 1
		modelBtn.Text = "Модель: " .. CreatureConfig.Models[modelKey()].Name
		autoJump, lastAction = false, "Idle"
		fillSection()
		rebuild()
	end)
	local compareBtn: TextButton
	compareBtn = button(panel, "Сравнение: выкл", 11, function()
		compare = not compare
		compareBtn.Text = "Сравнение: " .. (if compare then "вкл" else "выкл")
		rebuild()
	end)
	local spinBtn: TextButton
	spinBtn = button(panel, "Вращение: выкл", 40, function()
		spinning = not spinning
		spinBtn.Text = "Вращение: " .. (if spinning then "вкл" else "выкл")
	end)
	local lightBtn: TextButton
	lightBtn = button(panel, "Свет: вкл", 41, function()
		light = not light
		lightBtn.Text = "Свет: " .. (if light then "вкл" else "выкл")
		rebuild()
	end)
	local sizeBtn: TextButton
	sizeBtn = button(panel, "Размер: Normal", 42, function()
		sizeIndex = sizeIndex % #SizeConfig.List + 1
		sizeBtn.Text = "Размер: " .. SizeConfig.List[sizeIndex].Id
		lastAction = "Idle"
		rebuild()
	end)
	button(panel, "Встать рядом", 43, function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local s = stand
		if root and s then
			-- beside the creature at any size (it is about as wide as it is tall)
			local at = spot * CFrame.new((s.model:GetAttribute("Height") :: number) * 0.55 + 3, 3, -1)
			root.CFrame = CFrame.lookAt(at.Position, Vector3.new(spot.X, at.Y, spot.Z))
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	print("[Client] Creature preview stand ready: " .. table.concat(P.Models, ", "))

	local nextJump = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local s = stand
		if not s then
			return
		end
		-- the walk circle is anchored on the pivot, so no turntable while walking
		local walking = CreatureConfig.Models[modelKey()].Rig == "Sprout" and lastAction == "Walk"
		if spinning and not walking then
			angle += dt * 0.8
			s.setPivot(spot * CFrame.Angles(0, angle, 0))
		end
		if autoBtn and autoJump and os.clock() > nextJump and not s.busy() then
			s.action("Jump")
			nextJump = os.clock() + 2.2
		end
		local h = (s.model:GetAttribute("Height") :: number?) or 0
		local character = player.Character
		local ch = if character then character:GetExtentsSize().Y else 0
		local name = CreatureConfig.Models[modelKey()].Name
		info.Text = if ch > 0
			then string.format("%s %.2f / персонаж %.2f studs = %d%%", name, h, ch, math.floor(h / ch * 100 + 0.5))
			else string.format("%s %.2f studs", name, h)
	end)
end

return CreaturePreviewController
