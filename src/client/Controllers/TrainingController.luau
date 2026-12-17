--!strict
-- Training feedback (+strength popups, level-up) and per-player prompt text
-- (prompts are shared instances, so "Train"/"Buy $X" is set locally).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local TrainingConfig = require(ReplicatedStorage.Shared.Config.TrainingConfig)
local EffectsController = require(script.Parent.EffectsController)
local UIController = require(script.Parent.UIController)

local Remotes = ReplicatedStorage.Remotes
local player = Players.LocalPlayer

local TrainingController = {}

local function updatePrompts(state: any)
	local training = workspace:WaitForChild("World"):WaitForChild("Training")
	for _, d in training:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "TrainPrompt" then
			local equip = TrainingConfig.ById[d:GetAttribute("EquipmentId") :: string]
			if equip then
				d.ActionText = if state.OwnedEquipment[equip.Id] then "Train" else "Buy $" .. Format.abbreviate(equip.Price)
			end
		end
	end
end

function TrainingController.Start()
	UIController.StateUpdated.Event:Connect(updatePrompts)
	if UIController.State then
		updatePrompts(UIController.State)
	end
	Remotes.TrainFeedback.OnClientEvent:Connect(function(gained: number, levels: number)
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		if not head then
			return
		end
		EffectsController.floatingText(head.Position + Vector3.new(0, 3, 0), "+" .. Format.abbreviate(gained) .. " STR", Color3.fromHex("#FF4F6D"))
		if levels > 0 then
			EffectsController.floatingText(head.Position + Vector3.new(0, 7, 0), "LEVEL UP!", Color3.fromHex("#FFE135"))
			EffectsController.burst(head.Position, Color3.fromHex("#FFE135"), 40)
		end
	end)
end

return TrainingController
