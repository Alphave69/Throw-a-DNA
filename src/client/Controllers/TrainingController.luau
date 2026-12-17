--!strict
-- Training feedback (+strength popups, level-up). Lab prompts (pull-up bar, DNA shop)
-- are shared instances, so other players' ones are disabled locally; the server
-- also ignores pull-ups on a bar that is not the player's own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local EffectsController = require(script.Parent.EffectsController)

local Remotes = ReplicatedStorage.Remotes
local player = Players.LocalPlayer

local TrainingController = {}

local LAB_PROMPTS = { PullUpPrompt = true, ShopPrompt = true }

local function updatePrompts()
	local plots = workspace:WaitForChild("World"):WaitForChild("Plots")
	local mine = player:GetAttribute("PlotId")
	for _, d in plots:GetDescendants() do
		if d:IsA("ProximityPrompt") and LAB_PROMPTS[d.Name] then
			d.Enabled = mine ~= nil and d:GetAttribute("PlotId") == mine
		end
	end
end

function TrainingController.Start()
	player:GetAttributeChangedSignal("PlotId"):Connect(updatePrompts)
	updatePrompts()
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
