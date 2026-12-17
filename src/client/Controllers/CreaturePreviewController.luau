--!strict
-- TEMPORARY Studio-only preview stand for hand-made creatures (Phase 1.3.1: Baby Slime).
-- Runs only in Roblox Studio play tests and only on this client: nothing is replicated,
-- nothing runs in live servers. Disable with CreatureConfig.Preview.Enabled = false.
-- Panel: emotions, jump, auto-jump, turntable, light on/off, size tier, teleport next to it,
-- and the live height ratio to your character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CreatureConfig = require(Shared.Config.CreatureConfig)
local SizeConfig = require(Shared.Config.SizeConfig)
local MutantVisuals = require(Shared.MutantVisuals)
local SlimeRig = require(script.Parent.Parent.Creatures.SlimeRig)

local CreaturePreviewController = {}

local FONT = Enum.Font.FredokaOne

local function mutantIdFor(modelKey: string): string?
	for id, key in CreatureConfig.ByMutantId do
		if key == modelKey then
			return id
		end
	end
	return nil
end

local function button(parent: Instance, text: string, order: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 34)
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
	local mutantId = mutantIdFor(P.Model)
	if not mutantId then
		return
	end
	local player = Players.LocalPlayer
	local spot = CFrame.new(P.Position[1], P.Position[2], P.Position[3]) * CFrame.Angles(0, math.pi, 0) -- face the spawn (-Z)

	local sizeIndex, spinning, autoJump, light = 1, false, false, true
	local model: Model? = nil
	local rig: SlimeRig.Rig? = nil
	local emotion = "Neutral"

	local function rebuild()
		if rig then
			rig:destroy()
		end
		if model then
			model:Destroy()
		end
		local m = MutantVisuals.build(mutantId, SizeConfig.List[sizeIndex].Id, "Normal", false, not light)
		m.Name = "CreaturePreview"
		m:PivotTo(spot)
		m.Parent = workspace
		local r = SlimeRig.new(m)
		r:setEmotion(emotion)
		model, rig = m, r
	end
	rebuild()

	local gui = Instance.new("ScreenGui")
	gui.Name = "CreaturePreview"
	gui.ResetOnSpawn = false
	local panel = Instance.new("Frame")
	panel.Size = UDim2.new(0, 200, 0, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Position = UDim2.new(1, -212, 0, 70)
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
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 26)
	title.BackgroundTransparency = 1
	title.Font = FONT
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(182, 255, 59)
	title.Text = "Предпросмотр: " .. CreatureConfig.Models[P.Model].Name
	title.LayoutOrder = 0
	title.Parent = panel
	local info = title:Clone()
	info.Size = UDim2.new(1, 0, 0, 40)
	info.TextColor3 = Color3.new(1, 1, 1)
	info.LayoutOrder = 1
	info.Parent = panel

	for i, name in CreatureConfig.EmotionOrder do
		button(panel, name, 10 + i, function()
			emotion = name
			if rig then
				rig:setEmotion(name)
			end
		end)
	end
	button(panel, "Прыжок", 30, function()
		if rig then
			rig:jump()
		end
	end)
	local autoBtn: TextButton
	autoBtn = button(panel, "Авто-прыжки: выкл", 31, function()
		autoJump = not autoJump
		autoBtn.Text = "Авто-прыжки: " .. (if autoJump then "вкл" else "выкл")
	end)
	local spinBtn: TextButton
	spinBtn = button(panel, "Вращение: выкл", 32, function()
		spinning = not spinning
		spinBtn.Text = "Вращение: " .. (if spinning then "вкл" else "выкл")
	end)
	local lightBtn: TextButton
	lightBtn = button(panel, "Свет: вкл", 33, function()
		light = not light
		lightBtn.Text = "Свет: " .. (if light then "вкл" else "выкл")
		rebuild()
	end)
	local sizeBtn: TextButton
	sizeBtn = button(panel, "Размер: Normal", 34, function()
		sizeIndex = sizeIndex % #SizeConfig.List + 1
		sizeBtn.Text = "Размер: " .. SizeConfig.List[sizeIndex].Id
		rebuild()
	end)
	button(panel, "Встать рядом", 35, function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local m = model
		if root and m then
			-- beside the slime at any size (it is about as wide as it is tall)
			local stand = spot * CFrame.new((m:GetAttribute("Height") :: number) * 0.55 + 3, 3, -1)
			root.CFrame = CFrame.lookAt(stand.Position, Vector3.new(spot.X, stand.Y, spot.Z))
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	print("[Client] Creature preview stand ready: " .. CreatureConfig.Models[P.Model].Name)

	local angle, nextJump = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		local r, m = rig, model
		if not (r and m) then
			return
		end
		if spinning then
			angle += dt * 0.8
			r:setPivot(spot * CFrame.Angles(0, angle, 0))
		end
		if autoJump and os.clock() > nextJump and not r:isJumping() then
			r:jump()
			nextJump = os.clock() + 2.2
		end
		local h = (m:GetAttribute("Height") :: number?) or 0
		local character = player.Character
		local ch = if character then character:GetExtentsSize().Y else 0
		info.Text = if ch > 0
			then string.format("Слайм %.2f / персонаж %.2f studs = %d%%", h, ch, math.floor(h / ch * 100 + 0.5))
			else string.format("Слайм %.2f studs", h)
	end)
end

return CreaturePreviewController
