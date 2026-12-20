--!strict
-- Sends each player a snapshot of their own data plus computed stats: on request (GetState)
-- and after every change. Read-only for the client.
local Network = require(script.Parent.Parent.Util.Network)
local PlayerDataService = require(script.Parent.PlayerDataService)
local StatsService = require(script.Parent.StatsService)

local StateService = {}

local function snapshot(player: Player): any
	return { Data = PlayerDataService.get(player), Stats = StatsService.get(player), Saving = PlayerDataService.canSave(player) }
end

function StateService.Init()
	PlayerDataService.onChanged(function(player)
		Network.fire("StateChanged", player, snapshot(player))
	end)
	Network.onInvoke("GetState", PlayerDataService.isLoaded, function(player)
		return true, snapshot(player)
	end)
end

return StateService
