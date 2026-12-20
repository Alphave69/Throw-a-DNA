--!strict
-- Studio-only technical panel: owned mutants, equipment slots, appearance and computed stats.
-- Every button goes through the real remotes, so it tests the network layer and server rules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local StatConfig = require(Shared.Config.StatConfig)
local StateController = require(script.Parent.StateController)

local TestPanelController = {}

local FONT = Enum.Font.FredokaOne

local function label(parent: Instance, text: string, order: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 22)
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = text
	l.LayoutOrder = order
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, order: number, onClick: () -> ())
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 26)
	b.BackgroundColor3 = Color3.fromRGB(45, 52, 80)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = FONT
	b.TextScaled = true
	b.Text = text
	b.LayoutOrder = order
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	b.Activated:Connect(onClick)
	b.Parent = parent
end

local function name(inst: any): string
	local def = MutantConfig.ById[inst.Species]
	return string.format("%s %s %s", inst.Variant, inst.Size, if def then def.Name else inst.Species)
end

local function act(remote: string, slot: string, uid: string?)
	local ok, reason = StateController.request(remote, slot, uid)
	if not ok then
		warn(string.format("[TestPanel] %s %s refused: %s", remote, slot, tostring(reason)))
	end
end

function TestPanelController.Start()
	if not RunService:IsStudio() then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TestPanel"
	gui.ResetOnSpawn = false
	local panel = Instance.new("ScrollingFrame")
	panel.Size = UDim2.new(0, 300, 1, -90)
	panel.Position = UDim2.new(0, 12, 0, 70)
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	panel.BackgroundTransparency = 0.15
	panel.Parent = gui
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 3)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local function render(state: any)
		for _, c in panel:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local data, stats = state.Data, state.Stats
		local n = 0
		local function o(): number
			n += 1
			return n
		end
		label(panel, "Coins: " .. data.Coins, o(), Color3.fromRGB(255, 214, 64))
		label(panel, "Slots", o(), Color3.fromRGB(182, 255, 59))
		for _, slot in EquipmentConfig.Slots do
			local uid = data.Equipped[slot.Id]
			local locked = slot.Feature ~= nil and not data.Features[slot.Feature]
			local text = if locked then "locked" elseif uid then name(data.Mutants[uid]) else "-"
			local look = data.Appearance[slot.Id]
			label(panel, string.format("%s: %s%s", slot.Id, text, if look then "  (look: " .. name(data.Mutants[look]) .. ")" else ""), o())
			if uid then
				button(panel, "Unequip " .. slot.Id, o(), function() act("Equip", slot.Id, nil) end)
				-- cycle the look through every owned mutant (the server refuses those that do not fit)
				for otherUid, inst in data.Mutants do
					if otherUid ~= uid then
						button(panel, "Look: " .. name(inst), o(), function() act("SetAppearance", slot.Id, otherUid) end)
					end
				end
			end
		end
		label(panel, "Mutants", o(), Color3.fromRGB(182, 255, 59))
		for uid, inst in data.Mutants do
			for _, slot in EquipmentConfig.Slots do
				if data.Equipped[slot.Id] == nil then
					button(panel, string.format("#%s %s -> %s", uid, name(inst), slot.Id), o(), function() act("Equip", slot.Id, uid) end)
				end
			end
		end
		label(panel, "Stats (preliminary)", o(), Color3.fromRGB(182, 255, 59))
		for _, id in StatConfig.Order do
			label(panel, string.format("%s: %.2f", id, stats[id]), o())
		end
	end
	StateController.Changed:Connect(render)
	local s = StateController.get()
	if s then
		render(s)
	end
end

return TestPanelController
