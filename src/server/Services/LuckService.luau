--!strict
-- Luck = capsule multiplier x timing luck (1.0-2.0) x distance bonus.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local CapsuleConfig = require(ReplicatedStorage.Shared.Config.CapsuleConfig)

local LuckService = {}

function LuckService.compute(data: Types.PlayerData, timingLuck: number, zoneIndex: number): number
	local capsule = CapsuleConfig.ById[data.EquippedCapsule] or CapsuleConfig.ById[CapsuleConfig.Default]
	return Formulas.luck(capsule.LuckMultiplier, timingLuck, zoneIndex)
end

return LuckService
