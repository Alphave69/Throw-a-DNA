--!strict
-- Owned mutants. The only way a mutant enters a save is InventoryService.grant, called by
-- server systems that have already decided the reward (capsules, tutorial, bosses).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Loadout)
local DevConfig = require(Shared.Config.DevConfig)
local PlayerDataService = require(script.Parent.PlayerDataService)

local InventoryService = {}

function InventoryService.grant(player: Player, species: string, size: string, variant: string): string?
	local data = PlayerDataService.get(player)
	if not data then
		return nil
	end
	local uid = Loadout.grant(data, species, size, variant, os.time())
	PlayerDataService.changed(player)
	return uid
end

function InventoryService.Init()
	if not RunService:IsStudio() then
		return
	end
	-- Studio test scene: an empty save gets a few mutants to try equipment with.
	PlayerDataService.onChanged(function(_player, data)
		if data.NextUid == 1 then
			for _, m in DevConfig.StudioMutants do
				Loadout.grant(data, m[1], m[2], m[3], os.time())
			end
		end
	end)
end

return InventoryService
