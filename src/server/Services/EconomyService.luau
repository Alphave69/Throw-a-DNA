--!strict
-- Passive income tick and money spending.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Roll = require(ReplicatedStorage.Shared.Roll)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)

local EconomyService = {}

function EconomyService.trySpend(data: Types.PlayerData, amount: number): boolean
	if amount < 0 or data.Money < amount then
		return false
	end
	data.Money -= amount
	return true
end

function EconomyService.Start()
	local tick = EconomyConfig.IncomeTickSeconds
	while true do
		task.wait(tick)
		for player, data in PlayerDataService.all() do
			local perSecond = Roll.incomePerSecond(data.Inventory)
			PlotService.setIncome(player, perSecond)
			local income = perSecond * tick
			if income > 0 then
				data.Money += income
				PlayerDataService.replicateStats(player)
			end
		end
	end
end

return EconomyService
