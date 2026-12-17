--!strict
-- Training reps via ProximityPrompts on the machines (server-side Triggered:
-- Roblox already checks the player is in range). Locked machines get bought instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrainingConfig = require(ReplicatedStorage.Shared.Config.TrainingConfig)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local ShopService = require(script.Parent.ShopService)

local Remotes = ReplicatedStorage.Remotes

local TrainingService = {}

local lastRep: { [Player]: number } = {}

local function onTrigger(player: Player, equipmentId: string)
	local data = PlayerDataService.get(player)
	local equip = TrainingConfig.ById[equipmentId]
	if not data or not equip then
		return
	end
	if not data.OwnedEquipment[equip.Id] then
		ShopService.buy(player, "Equipment", equip.Id)
		return
	end
	local now = os.clock()
	if lastRep[player] and now - lastRep[player] < equip.Cooldown then
		return
	end
	lastRep[player] = now

	data.Strength += equip.StrengthPerRep
	local levels = ProgressionService.applyLevelUps(data)
	PlayerDataService.replicateStats(player)
	Remotes.TrainFeedback:FireClient(player, equip.StrengthPerRep, levels)
end

function TrainingService.Start()
	local training = workspace:WaitForChild("World"):WaitForChild("Training")
	for _, d in training:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "TrainPrompt" then
			local id = d:GetAttribute("EquipmentId") :: string
			d.Triggered:Connect(function(player)
				onTrigger(player, id)
			end)
		end
	end
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastRep[player] = nil
	end)
end

return TrainingService
