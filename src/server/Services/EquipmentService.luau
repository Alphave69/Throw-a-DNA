--!strict
-- Equip / unequip mutants into slots and pick their appearance. All rules are in
-- Shared/Loadout (tested); this only validates remote input and saves the result.
-- Appearance lives here too: it is one small remote over the same slot data (no separate service yet).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Loadout)
local Validate = require(Shared.Validate)
local Network = require(script.Parent.Parent.Util.Network)
local PlayerDataService = require(script.Parent.PlayerDataService)

local EquipmentService = {}

-- (slotId: string, uid: string | nil) from the client.
local function handler(apply: typeof(Loadout.equip))
	return function(player: Player, slotArg: unknown, uidArg: unknown): (boolean, string?)
		local slotId = Validate.id(slotArg)
		local uid = Validate.id(uidArg, 12)
		if not slotId or (uidArg ~= nil and not uid) then
			return false, "bad arguments"
		end
		local data = PlayerDataService.get(player)
		if not data then
			return false, "not ready"
		end
		local ok, reason = apply(data, slotId, uid)
		if ok then
			PlayerDataService.changed(player)
		end
		return ok, reason
	end
end

function EquipmentService.Init()
	Network.onInvoke("Equip", PlayerDataService.isLoaded, handler(Loadout.equip))
	Network.onInvoke("SetAppearance", PlayerDataService.isLoaded, handler(Loadout.setAppearance))
end

return EquipmentService
