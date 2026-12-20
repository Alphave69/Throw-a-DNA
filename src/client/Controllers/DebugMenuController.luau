--!strict
-- Studio-only debug menu: two separate tools in tabs — equipment test (normal camera, your character)
-- and mutant preview (own stage and camera). Not the game UI.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Parent.Debug.Ui)
local EquipmentPanelController = require(script.Parent.EquipmentPanelController)
local PreviewController = require(script.Parent.PreviewController)

local DebugMenuController = {}

function DebugMenuController.Start()
	if not RunService:IsStudio() then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "DebugMenu"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 560, 0, 44)
	bar.Position = UDim2.new(0.5, -280, 0, 8)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / 3, -6, 1, 0)
	grid.CellPadding = UDim2.new(0, 6, 0, 0)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = bar

	EquipmentPanelController.mount(gui)
	PreviewController.mount(gui)

	local buttons: { TextButton } = {}
	local function show(tab: number)
		EquipmentPanelController.setVisible(tab == 1)
		PreviewController.setActive(tab == 2)
		for i, b in buttons do
			b.BackgroundColor3 = if i == tab then Color3.fromRGB(90, 140, 40) else Ui.Colors.Button
		end
	end
	for i, text in { "Экипировка", "Предпросмотр мутантов", "Скрыть" } do
		buttons[i] = Ui.button(bar, text, function()
			show(i)
		end)
	end
	show(1)
end

return DebugMenuController
