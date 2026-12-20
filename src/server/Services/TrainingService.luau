--!strict
-- Training = pull-ups on the personal bar next to the owner's lab. Server-side
-- Triggered (Roblox already checks the player is in range); only the lab owner can train.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local TrainingConfig = require(ReplicatedStorage.Shared.Config.TrainingConfig)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)

local Remotes = ReplicatedStorage.Remotes

local TrainingService = {}

local lastRep: { [Player]: number } = {}

-- Hook for future bar upgrades (multipliers read from data); fixed for now.
local function strengthPerRep(_data: Types.PlayerData): number
	return TrainingConfig.StrengthPerRep
end

local function onPullUp(player: Player, plotId: unknown)
	if plotId == nil or player:GetAttribute("PlotId") ~= plotId then
		return
	end
	local data = PlayerDataService.get(player)
	if not data then
		return
	end
	local now = os.clock()
	if lastRep[player] and now - lastRep[player] < TrainingConfig.RepCooldown then
		return
	end
	lastRep[player] = now

	local gain = strengthPerRep(data)
	data.Strength += gain
	local levels = ProgressionService.applyLevelUps(data)
	PlayerDataService.replicateStats(player)
	Remotes.TrainFeedback:FireClient(player, gain, levels)
end

function TrainingService.Start()
	local plots = workspace:WaitForChild("World"):WaitForChild("Plots")
	for _, d in plots:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "PullUpPrompt" then
			local plotId = d:GetAttribute("PlotId")
			d.Triggered:Connect(function(player)
				onPullUp(player, plotId)
			end)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRep[player] = nil
	end)
end

return TrainingService
