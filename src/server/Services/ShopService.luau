--!strict
-- Purchases: capsules (permanent, auto-equipped) and training machines.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CapsuleConfig = require(ReplicatedStorage.Shared.Config.CapsuleConfig)
local TrainingConfig = require(ReplicatedStorage.Shared.Config.TrainingConfig)
local Format = require(ReplicatedStorage.Shared.Format)
local PlayerDataService = require(script.Parent.PlayerDataService)
local EconomyService = require(script.Parent.EconomyService)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local Remotes = ReplicatedStorage.Remotes

local ShopService = {}

local limiter = RateLimiter.new(0.25)

-- Returns ok, message. Safe to call with untrusted arguments.
function ShopService.buy(player: Player, kind: unknown, id: unknown): (boolean, string)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return false, "Bad request"
	end
	if not limiter.check(player) then
		return false, "Too fast"
	end
	local data = PlayerDataService.get(player)
	if not data then
		return false, "Data not loaded"
	end

	local owned: { [string]: boolean }
	local item: { Price: number, DisplayName: string }?
	if kind == "Capsule" then
		owned, item = data.OwnedCapsules, CapsuleConfig.ById[id]
	elseif kind == "Equipment" then
		owned, item = data.OwnedEquipment, TrainingConfig.ById[id]
	else
		return false, "Bad request"
	end
	if not item then
		return false, "Unknown item"
	end

	local message
	if owned[id] then
		message = item.DisplayName .. " already owned"
	elseif EconomyService.trySpend(data, item.Price) then
		owned[id] = true
		message = "Bought " .. item.DisplayName .. "!"
	else
		local text = string.format("Need $%s for %s", Format.abbreviate(item.Price), item.DisplayName)
		Remotes.Notify:FireClient(player, text)
		return false, text
	end
	if kind == "Capsule" then
		data.EquippedCapsule = id
		message = if message:find("already") then "Equipped " .. item.DisplayName else message
	end
	PlayerDataService.pushState(player)
	Remotes.Notify:FireClient(player, message)
	return true, message
end

function ShopService.Init()
	Remotes.BuyItem.OnServerInvoke = function(player: Player, kind: unknown, id: unknown)
		return ShopService.buy(player, kind, id)
	end
end

return ShopService
