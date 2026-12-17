--!strict
-- Strength -> Level conversion and level-gated range.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Formulas = require(ReplicatedStorage.Shared.Formulas)

local ProgressionService = {}

-- Spends banked strength on level-ups. Returns levels gained.
function ProgressionService.applyLevelUps(data: Types.PlayerData): number
	local before = data.Level
	data.Level, data.Strength = Formulas.applyLevelUps(data.Level, data.Strength)
	return data.Level - before
end

-- Only Level decides range; Strength can never bypass it.
function ProgressionService.maxZone(data: Types.PlayerData): number
	return Formulas.maxZoneForLevel(data.Level)
end

return ProgressionService
