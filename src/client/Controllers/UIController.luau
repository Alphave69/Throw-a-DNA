--!strict
-- HUD (money, income, strength, level), toasts, capsule shop and the mutant card.
-- Designed at 1280x720 and scaled with UIScale so it stays big on phones.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local Roll = require(Shared.Roll)
local CapsuleConfig = require(Shared.Config.CapsuleConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)

local Remotes = ReplicatedStorage.Remotes
local player = Players.LocalPlayer

local UIController = {}

UIController.Gui = (nil :: any) :: ScreenGui
UIController.State = nil :: any -- last StateChanged snapshot
-- Other controllers listen here, not on the remote: queued remote events only reach the first listener.
UIController.StateUpdated = Instance.new("BindableEvent")

local FONT = Enum.Font.FredokaOne
local refs: { [string]: any } = {}

function UIController.text(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = size
	t.Position = pos
	t.Font = FONT
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color or Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = t
	t.Parent = parent
	return t
end

function UIController.panel(parent: Instance, size: UDim2, pos: UDim2, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = f
	f.Parent = parent
	return f
end

function UIController.button(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextScaled = true
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = b
	local border = Instance.new("UIStroke")
	border.Thickness = 4
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = b
	b.TextStrokeTransparency = 0 -- one UIStroke per object (the border); text outline via built-in stroke
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

local function updateStats()
	local level = (player:GetAttribute("Level") :: number?) or 1
	local strength = (player:GetAttribute("Strength") :: number?) or 0
	local money = (player:GetAttribute("Money") :: number?) or 0
	local need = Formulas.strengthRequired(level)
	local income = if UIController.State then Roll.incomePerSecond(UIController.State.Inventory) else 0
	refs.Money.Text = string.format("$%s  (+%s/s)", Format.abbreviate(money), Format.abbreviate(income))
	refs.Level.Text = string.format("LEVEL %d  ·  Zone %d", level, Formulas.maxZoneForLevel(level))
	refs.Strength.Text = string.format("Strength %s / %s", Format.abbreviate(strength), Format.abbreviate(need))
	refs.Bar.Size = UDim2.fromScale(math.clamp(strength / need, 0, 1), 1)
end

function UIController.toast(message: string)
	local t = UIController.text(UIController.Gui, message, UDim2.fromOffset(700, 56), UDim2.new(0.5, -350, 0, 110), Color3.fromHex("#FFE135"))
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.6)
	TweenService:Create(t, info, { TextTransparency = 1 }):Play()
	TweenService:Create(t:FindFirstChildWhichIsA("UIStroke") :: UIStroke, info, { Transparency = 1 }):Play()
	task.delay(2.4, function()
		t:Destroy()
	end)
end

function UIController.showMutantCard(result: Types.ThrowResult)
	local def = MutantConfig.ById[result.Mutant.MutantId]
	local rarity = RarityConfig.List[def.RarityIndex]
	local card = UIController.panel(UIController.Gui, UDim2.fromOffset(520, 230), UDim2.new(0.5, -260, 1, -260), Color3.fromHex("#1F2233"))
	UIController.text(card, def.Name, UDim2.new(1, -20, 0, 60), UDim2.fromOffset(10, 8))
	UIController.text(card, string.upper(rarity.Id), UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 66), Color3.fromHex(rarity.Color))
	UIController.text(card, string.format("Size: %s   ·   DNA: %s", result.Mutant.Size, result.Mutant.Mutation), UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 114))
	UIController.text(card, string.format("+$%s/s   ·   Luck x%.2f", Format.abbreviate(result.Income), result.Luck), UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 154), Color3.fromHex("#5BD95B"))
	UIController.text(card, BiomeConfig.List[def.BiomeIndex].Name .. " · Zone " .. result.ZoneIndex, UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 196), Color3.fromHex("#B8C2CC"))
	task.delay(4.5, function()
		card:Destroy()
	end)
end

local function buildShop(gui: ScreenGui)
	local shop = UIController.panel(gui, UDim2.fromOffset(560, 520), UDim2.new(0.5, -280, 0.5, -260), Color3.fromHex("#2A2E45"))
	shop.Visible = false
	UIController.text(shop, "DNA CAPSULES", UDim2.new(1, -120, 0, 56), UDim2.fromOffset(20, 10))
	UIController.button(shop, "X", UDim2.fromOffset(60, 60), UDim2.new(1, -74, 0, 10), Color3.fromHex("#FF4F6D"), function()
		shop.Visible = false
	end)
	local rows = {}
	for i, capsule in CapsuleConfig.List do
		local y = 80 + (i - 1) * 72
		local row = UIController.panel(shop, UDim2.new(1, -40, 0, 64), UDim2.fromOffset(20, y), Color3.fromHex(capsule.Color))
		UIController.text(row, string.format("%s  (Luck x%.2f)", capsule.DisplayName, capsule.LuckMultiplier), UDim2.new(0.62, 0, 0.8, 0), UDim2.fromScale(0.03, 0.1))
		rows[capsule.Id] = UIController.button(row, "", UDim2.new(0.32, 0, 0.8, 0), UDim2.fromScale(0.66, 0.1), Color3.fromHex("#3FA9FF"), function()
			Remotes.BuyItem:InvokeServer("Capsule", capsule.Id)
		end)
	end
	refs.ShopRows = rows
	refs.Shop = shop
	UIController.button(gui, "SHOP", UDim2.fromOffset(150, 70), UDim2.new(0, 20, 0.5, -35), Color3.fromHex("#FF6A00"), function()
		shop.Visible = not shop.Visible
	end)
end

local function updateShop()
	local state = UIController.State
	if not state then
		return
	end
	for id, button in refs.ShopRows do
		local capsule = CapsuleConfig.ById[id]
		button.Text = if state.EquippedCapsule == id then "EQUIPPED" elseif state.OwnedCapsules[id] then "EQUIP" else "$" .. Format.abbreviate(capsule.Price)
	end
end

function UIController.Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	UIController.Gui = gui

	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local v = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.6, 1.6)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	local stats = UIController.panel(gui, UDim2.fromOffset(440, 190), UDim2.fromOffset(20, 60), Color3.fromHex("#1F2233"))
	refs.Money = UIController.text(stats, "", UDim2.new(1, -30, 0, 50), UDim2.fromOffset(15, 10), Color3.fromHex("#5BD95B"))
	refs.Level = UIController.text(stats, "", UDim2.new(1, -30, 0, 44), UDim2.fromOffset(15, 64), Color3.fromHex("#FFE135"))
	refs.Strength = UIController.text(stats, "", UDim2.new(1, -30, 0, 34), UDim2.fromOffset(15, 112))
	local barBack = UIController.panel(stats, UDim2.new(1, -30, 0, 22), UDim2.fromOffset(15, 154), Color3.fromHex("#3A3F5C"))
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromHex("#FF4F6D")
	bar.Size = UDim2.fromScale(0, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bar
	bar.Parent = barBack
	refs.Bar = bar

	buildShop(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	updateStats()
end

function UIController.Start()
	for _, attr in { "Level", "Strength", "Money" } do
		player:GetAttributeChangedSignal(attr):Connect(updateStats)
	end
	Remotes.StateChanged.OnClientEvent:Connect(function(state)
		UIController.State = state
		updateStats()
		updateShop()
		UIController.StateUpdated:Fire(state)
	end)
	Remotes.Notify.OnClientEvent:Connect(function(message: string)
		UIController.toast(message)
	end)
	-- World kiosks: the lab DNA shop opens the same capsule shop as the HUD button.
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "ShopPrompt" then
			refs.Shop.Visible = true
		elseif prompt.Name == "SellPrompt" then
			UIController.toast("Selling mutants is coming in the next update!")
		end
	end)
end

return UIController
