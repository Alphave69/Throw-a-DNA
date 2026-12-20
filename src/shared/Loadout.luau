--!strict
-- Owned mutants, equipment (stats + abilities) and appearance (looks only). Pure rules,
-- applied by the server to PlayerData; the client never decides any of this.
local Types = require(script.Parent.Types)
local MutantConfig = require(script.Parent.Config.MutantConfig)
local SizeConfig = require(script.Parent.Config.SizeConfig)
local VariantConfig = require(script.Parent.Config.VariantConfig)
local EquipmentConfig = require(script.Parent.Config.EquipmentConfig)

local Loadout = {}

-- Adds a new owned instance and returns its uid (the caller has already decided the reward).
function Loadout.grant(data: Types.PlayerData, species: string, size: string, variant: string, now: number): string
	assert(MutantConfig.ById[species] and SizeConfig.ById[size] and VariantConfig.ById[variant], "invalid mutant")
	local uid = tostring(data.NextUid)
	data.NextUid += 1
	data.Mutants[uid] = { Species = species, Size = size, Variant = variant, Obtained = now }
	return uid
end

local function slotUnlocked(data: Types.PlayerData, slot: Types.EquipSlot): boolean
	return slot.Feature == nil or data.Features[slot.Feature] == true
end

-- Body part a slot's mutation is worn on: the slot's own, or (extra slots) the equipped species' first.
function Loadout.bodyPart(data: Types.PlayerData, slotId: string): Types.BodyPart?
	local slot = EquipmentConfig.ById[slotId]
	if not slot then
		return nil
	end
	if slot.BodyPart then
		return slot.BodyPart
	end
	local inst = data.Mutants[data.Equipped[slotId] or ""]
	local def = if inst then MutantConfig.ById[inst.Species] else nil
	return if def then def.BodyParts[1] else nil
end

local function fits(inst: Types.MutantInstance, part: Types.BodyPart?): boolean
	local def = MutantConfig.ById[inst.Species]
	return def ~= nil and (part == nil or table.find(def.BodyParts, part) ~= nil)
end

-- uid = nil unequips (and drops that slot's appearance).
function Loadout.equip(data: Types.PlayerData, slotId: string, uid: string?): (boolean, string?)
	local slot = EquipmentConfig.ById[slotId]
	if not slot then
		return false, "no such slot"
	end
	if not slotUnlocked(data, slot) then
		return false, "slot locked"
	end
	if uid == nil then
		data.Equipped[slotId] = nil
		data.Appearance[slotId] = nil
		return true, nil
	end
	local inst = data.Mutants[uid]
	if not inst then
		return false, "not owned"
	end
	if not fits(inst, slot.BodyPart) then
		return false, "does not fit this slot"
	end
	for other, u in data.Equipped do
		if u == uid and other ~= slotId then
			return false, "already equipped"
		end
	end
	data.Equipped[slotId] = uid
	data.Appearance[slotId] = nil -- default look = the equipped mutant
	return true, nil
end

-- Looks only: any OWNED instance that fits the body part; its own size and variant are shown,
-- so a look can never claim a size/variant the player does not have. uid = nil resets.
function Loadout.setAppearance(data: Types.PlayerData, slotId: string, uid: string?): (boolean, string?)
	if not data.Equipped[slotId] then
		return false, "nothing equipped"
	end
	if uid == nil then
		data.Appearance[slotId] = nil
		return true, nil
	end
	local inst = data.Mutants[uid]
	if not inst then
		return false, "not owned"
	end
	if not fits(inst, Loadout.bodyPart(data, slotId)) then
		return false, "does not fit this body part"
	end
	data.Appearance[slotId] = uid
	return true, nil
end

-- The instance shown in a slot (appearance, else the equipped one).
function Loadout.shown(data: Types.PlayerData, slotId: string): Types.MutantInstance?
	return data.Mutants[data.Appearance[slotId] or data.Equipped[slotId] or ""]
end

-- Stat modifiers from EQUIPPED mutants only; appearance never counts.
function Loadout.modifiers(data: Types.PlayerData): { Types.StatModifier }
	local out: { Types.StatModifier } = {}
	for _, slot in EquipmentConfig.Slots do
		local inst = data.Mutants[data.Equipped[slot.Id] or ""]
		local def = if inst then MutantConfig.ById[inst.Species] else nil
		if def and slotUnlocked(data, slot) then
			for _, m in def.BaseStats do
				table.insert(out, { Stat = m.Stat, Kind = m.Kind, Value = m.Value, Source = "Equip:" .. slot.Id })
			end
		end
	end
	return out
end

return Loadout
