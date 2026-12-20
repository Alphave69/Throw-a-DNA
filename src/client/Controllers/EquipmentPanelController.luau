--!strict
-- Studio-only equipment test panel. Shows only actions the server would accept (checked with the
-- same Shared/Loadout rules on a copy of the data); the server still decides. Refusals and server
-- notices are shown in the panel header in plain Russian.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Loadout)
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local StatConfig = require(Shared.Config.StatConfig)
local StateController = require(script.Parent.StateController)
local Ui = require(script.Parent.Parent.Debug.Ui)

local EquipmentPanelController = {}

local SLOT_NAMES: { [string]: string } = {
	Head = "Голова",
	LeftArm = "Левая рука",
	RightArm = "Правая рука",
	LeftLeg = "Левая нога",
	RightLeg = "Правая нога",
	Extra1 = "Доп. слот 1",
	Extra2 = "Доп. слот 2",
	Extra3 = "Доп. слот 3",
}

local frame: Frame? = nil
local header: TextLabel? = nil
local body: ScrollingFrame? = nil

local function copy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = copy(v)
	end
	return out
end

local function describe(uid: string, inst: any): string
	local def = MutantConfig.ById[inst.Species]
	return string.format("%s · %s · %s  (#%s)", if def then def.Name else inst.Species, inst.Size, inst.Variant, uid)
end

local function sortedUids(data: any): { string }
	local uids = {}
	for uid in data.Mutants do
		table.insert(uids, uid)
	end
	table.sort(uids, function(a, b)
		return (tonumber(a) or 0) < (tonumber(b) or 0)
	end)
	return uids
end

local function say(text: string, color: Color3)
	if header then
		header.Text = text
		header.TextColor3 = color
	end
end

local function act(remote: string, slotId: string, uid: string?)
	local ok, reason = StateController.request(remote, slotId, uid)
	if ok then
		say("Готово.", Ui.Colors.Ok)
	else
		say(Ui.reason(reason), Ui.Colors.Error)
	end
end

local function render(state: any)
	local b = body
	if not b then
		return
	end
	Ui.clear(b)
	local data, stats = state.Data, state.Stats
	if state.Saving then
		Ui.label(b, "Сохранение: включено (DataStore).", Ui.Colors.Ok)
	else
		Ui.label(b, "Тестовый режим Studio: данные только в памяти и НЕ сохраняются (нет доступа к DataStore).", Ui.Colors.Gold)
	end
	Ui.label(b, "Монеты: " .. data.Coins, Ui.Colors.Gold)

	local uids = sortedUids(data)
	for _, slot in EquipmentConfig.Slots do
		local name = SLOT_NAMES[slot.Id] or slot.Id
		local locked = slot.Feature ~= nil and not data.Features[slot.Feature]
		if locked then
			Ui.button(b, name .. " — закрыт (Game Pass, ещё не создан)", nil, false)
			continue
		end
		local uid = data.Equipped[slot.Id]
		Ui.label(b, name .. ": " .. (if uid then describe(uid, data.Mutants[uid]) else "пусто"), Ui.Colors.Accent, 20)
		if uid then
			local look = data.Appearance[slot.Id]
			Ui.label(b, "Вид: " .. (if look then describe(look, data.Mutants[look]) else "как у надетого"), Ui.Colors.Muted)
			Ui.button(b, "Снять", function()
				act("Equip", slot.Id, nil)
			end)
			for _, other in uids do
				if other ~= uid and other ~= look and Loadout.setAppearance(copy(data), slot.Id, other) then
					Ui.button(b, "Вид → " .. describe(other, data.Mutants[other]), function()
						act("SetAppearance", slot.Id, other)
					end)
				end
			end
			if look then
				Ui.button(b, "Сбросить вид", function()
					act("SetAppearance", slot.Id, nil)
				end)
			end
		end
		for _, other in uids do
			if other ~= uid and Loadout.equip(copy(data), slot.Id, other) then
				Ui.button(b, "Надеть " .. describe(other, data.Mutants[other]), function()
					act("Equip", slot.Id, other)
				end)
			end
		end
	end

	Ui.label(b, "Статы (предварительные, косметика не влияет)", Ui.Colors.Accent, 20)
	for _, id in StatConfig.Order do
		Ui.label(b, string.format("%s: %.2f", id, stats[id]))
	end
end

function EquipmentPanelController.setVisible(on: boolean)
	if frame then
		frame.Visible = on
	end
end

function EquipmentPanelController.mount(gui: ScreenGui)
	local f, h, b = Ui.panel(gui, UDim2.new(0, 12, 0, 64), 400)
	frame, header, body = f, h, b
	say("Экипировка: изменения видны на персонаже.", Ui.Colors.Muted)
	StateController.Changed:Connect(render)
	local s = StateController.get()
	if s then
		render(s)
	end
	local notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent
	notify.OnClientEvent:Connect(function(msg: unknown)
		if type(msg) == "string" then
			say(msg, Ui.Colors.Gold)
		end
	end)
end

return EquipmentPanelController
