--!strict
-- Assigns one of the 6 labs to each player and spawns them there.
local Players = game:GetService("Players")

local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)

local PlotService = {}

local owners: { [number]: Player } = {}

local function setSignText(plot: Model, text: string)
	local label = (plot:FindFirstChild("OwnerSign") :: BasePart):FindFirstChildWhichIsA("SurfaceGui") :: SurfaceGui
	(label:FindFirstChild("Text") :: TextLabel).Text = text
end

function PlotService.getPlot(player: Player): Model?
	for id, owner in owners do
		if owner == player then
			return WorldBuilder.Plots[id]
		end
	end
	return nil
end

local function spawnAtPlot(player: Player, character: Model)
	local plot = PlotService.getPlot(player)
	if not plot then
		return
	end
	local spawnPoint = plot:FindFirstChild("SpawnPoint") :: BasePart
	task.defer(function()
		if character.Parent then
			character:PivotTo(spawnPoint.CFrame + Vector3.new(0, 5, 0))
		end
	end)
end

local function onPlayerAdded(player: Player)
	for id, plot in WorldBuilder.Plots do
		if not owners[id] then
			owners[id] = player
			player:SetAttribute("PlotId", id)
			setSignText(plot, player.DisplayName .. "'s Lab")
			break
		end
	end
	player.CharacterAdded:Connect(function(character)
		spawnAtPlot(player, character)
	end)
	if player.Character then
		spawnAtPlot(player, player.Character)
	end
end

function PlotService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		for id, owner in owners do
			if owner == player then
				owners[id] = nil
				setSignText(WorldBuilder.Plots[id], "Empty Lab")
			end
		end
	end)
end

return PlotService
