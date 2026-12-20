--!strict
-- Applies the centrally computed stats (Shared/Stats) to the game: WalkSpeed now, the rest
-- as systems arrive. Nothing else may change a stat directly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Stats = require(Shared.Stats)
local Loadout = require(Shared.Loadout)
local PlayerDataService = require(script.Parent.PlayerDataService)

local StatsService = {}

function StatsService.get(player: Player): { [Types.StatId]: number }?
	local data = PlayerDataService.get(player)
	return if data then Stats.compute(Loadout.modifiers(data)) else nil
end

local function apply(player: Player)
	local stats = StatsService.get(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if stats and humanoid then
		humanoid.WalkSpeed = stats.MovementSpeed
	end
end

function StatsService.Init()
	PlayerDataService.onChanged(apply)
end

function StatsService.Start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			apply(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return StatsService
