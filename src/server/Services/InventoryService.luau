--!strict
-- Owned mutants. Ids only; stats always come from config.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)

local InventoryService = {}

function InventoryService.isFull(data: Types.PlayerData): boolean
	return #data.Inventory >= EconomyConfig.InventoryLimit
end

function InventoryService.add(data: Types.PlayerData, roll: Types.RollResult): Types.MutantInstance
	local instance: Types.MutantInstance = {
		Uid = data.NextMutantUid,
		MutantId = roll.MutantId,
		Size = roll.Size,
		Mutation = roll.Mutation,
	}
	data.NextMutantUid += 1
	table.insert(data.Inventory, instance)
	return instance
end

return InventoryService
