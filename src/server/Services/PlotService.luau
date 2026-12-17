--!strict
-- Assigns one of the 6 labs to each player, spawns them there and keeps the
-- gate sign (avatar, name, income per second) up to date.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)

local PlotService = {}

local owners: { [number]: Player } = {}
local shownIncome: { [Player]: number } = {}

local function signGui(plot: Model): SurfaceGui
	return (plot:FindFirstChild("OwnerSign") :: BasePart):FindFirstChildWhichIsA("SurfaceGui") :: SurfaceGui
end

local function setSign(plot: Model, owner: Player?)
	local gui = signGui(plot)
	local avatar = gui:FindFirstChild("Avatar") :: ImageLabel
	local name = gui:FindFirstChild("OwnerName") :: TextLabel
	local income = gui:FindFirstChild("Income") :: TextLabel
	if owner then
		avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", owner.UserId)
		name.Text = owner.DisplayName .. "'s Lab"
		income.Text = "$0/s"
	else
		avatar.Image = ""
		name.Text = "Empty Lab"
		income.Text = ""
	end
end

function PlotService.getPlot(player: Player): Model?
	for id, owner in owners do
		if owner == player then
			return WorldBuilder.Plots[id]
		end
	end
	return nil
end

-- Called by EconomyService every income tick; touches the sign only on change.
function PlotService.setIncome(player: Player, perSecond: number)
	if shownIncome[player] == perSecond then
		return
	end
	local plot = PlotService.getPlot(player)
	if not plot then
		return
	end
	shownIncome[player] = perSecond
	local label = signGui(plot):FindFirstChild("Income") :: TextLabel
	label.Text = "$" .. Format.abbreviate(perSecond) .. "/s"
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
			setSign(plot, player)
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
		shownIncome[player] = nil
		for id, owner in owners do
			if owner == player then
				owners[id] = nil
				setSign(WorldBuilder.Plots[id], nil)
			end
		end
	end)
end

return PlotService
