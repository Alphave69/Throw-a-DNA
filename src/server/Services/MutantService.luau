--!strict
-- Server-side mutant rolls (the only place results are decided).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Roll = require(ReplicatedStorage.Shared.Roll)

local MutantService = {}

local random = Random.new()
local function rng(): number
	return random:NextNumber()
end

function MutantService.roll(zoneIndex: number, luck: number): Types.RollResult
	return Roll.mutant(zoneIndex, luck, rng)
end

function MutantService.random(): number
	return rng()
end

return MutantService
