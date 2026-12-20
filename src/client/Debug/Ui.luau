--!strict
-- Small helpers for the Studio debug panels: readable fixed-size text that wraps (never TextScaled,
-- which shrinks long lines), auto-height rows and a scrolling list that grows with its content.
local Ui = {}

Ui.Font = Enum.Font.FredokaOne
Ui.TextSize = 18
Ui.Colors = {
	Panel = Color3.fromRGB(20, 24, 40),
	Button = Color3.fromRGB(52, 60, 96),
	Disabled = Color3.fromRGB(48, 48, 54),
	Text = Color3.new(1, 1, 1),
	Muted = Color3.fromRGB(150, 150, 160),
	Accent = Color3.fromRGB(182, 255, 59),
	Error = Color3.fromRGB(255, 110, 110),
	Ok = Color3.fromRGB(120, 230, 140),
	Gold = Color3.fromRGB(255, 214, 64),
}

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop, p.PaddingBottom = UDim.new(0, px), UDim.new(0, px)
	p.PaddingLeft, p.PaddingRight = UDim.new(0, px), UDim.new(0, px)
	p.Parent = parent
end

function Ui.label(parent: Instance, text: string, color: Color3?, size: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.BackgroundTransparency = 1
	l.Font = Ui.Font
	l.TextSize = size or Ui.TextSize
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color or Ui.Colors.Text
	l.Text = text
	l.LayoutOrder = #parent:GetChildren()
	l.Parent = parent
	return l
end

-- enabled = false: greyed out and not clickable.
function Ui.button(parent: Instance, text: string, onClick: (() -> ())?, enabled: boolean?): TextButton
	local on = enabled ~= false and onClick ~= nil
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 0)
	b.AutomaticSize = Enum.AutomaticSize.Y
	b.BackgroundColor3 = if on then Ui.Colors.Button else Ui.Colors.Disabled
	b.AutoButtonColor = on
	b.Active = on
	b.TextColor3 = if on then Ui.Colors.Text else Ui.Colors.Muted
	b.Font = Ui.Font
	b.TextSize = Ui.TextSize
	b.TextWrapped = true
	b.Text = text
	b.LayoutOrder = #parent:GetChildren()
	corner(b, 8)
	padding(b, 6)
	if on and onClick then
		b.Activated:Connect(onClick)
	end
	b.Parent = parent
	return b
end

-- Row of buttons sharing one line.
function Ui.row(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 0, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundTransparency = 1
	f.LayoutOrder = #parent:GetChildren()
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -3, 0, 34)
	grid.CellPadding = UDim2.new(0, 6, 0, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = f
	f.Parent = parent
	return f
end

-- Panel with a fixed header line (messages) and a scrolling body. Returns (frame, header, body).
function Ui.panel(gui: ScreenGui, position: UDim2, width: number): (Frame, TextLabel, ScrollingFrame)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, width, 1, -position.Y.Offset - 16)
	frame.Position = position
	frame.BackgroundColor3 = Ui.Colors.Panel
	frame.BackgroundTransparency = 0.1
	corner(frame, 12)
	padding(frame, 10)
	frame.Parent = gui
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame
	local header = Ui.label(frame, "")
	header.LayoutOrder = 0
	local body = Instance.new("ScrollingFrame")
	body.LayoutOrder = 1
	body.Size = UDim2.new(1, 0, 1, -40)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 8
	body.Parent = frame
	local bl = Instance.new("UIListLayout")
	bl.Padding = UDim.new(0, 5)
	bl.SortOrder = Enum.SortOrder.LayoutOrder
	bl.Parent = body
	local bp = Instance.new("UIPadding")
	bp.PaddingRight = UDim.new(0, 12) -- room for the scroll bar
	bp.Parent = body
	-- the body takes what the header leaves
	local function fit()
		body.Size = UDim2.new(1, 0, 1, -(header.AbsoluteSize.Y + 6))
	end
	header:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return frame, header, body
end

function Ui.clear(container: Instance)
	for _, c in container:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- Readable Russian text for server refusal reasons (Shared/Loadout, Network).
local REASONS: { [string]: string } = {
	["no such slot"] = "Такого слота нет.",
	["slot locked"] = "Слот закрыт: дополнительные слоты откроет Game Pass (ещё не создан).",
	["not owned"] = "Этого мутанта у тебя нет.",
	["does not fit this slot"] = "Этот мутант не подходит для этого слота.",
	["already equipped"] = "Этот мутант уже надет в другом слоте.",
	["nothing equipped"] = "Сначала надень мутанта в этот слот.",
	["does not fit this body part"] = "Этот вид не подходит для этой части тела.",
	["too fast"] = "Слишком часто — подожди секунду.",
	["not ready"] = "Данные ещё загружаются.",
	["bad arguments"] = "Неверный запрос.",
}

function Ui.reason(r: string?): string
	return REASONS[r or ""] or ("Отказ сервера: " .. tostring(r))
end

return Ui
