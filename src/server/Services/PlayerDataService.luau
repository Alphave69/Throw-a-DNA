--!strict
-- Loads/saves player data. Server is the only source of truth.
-- DataStore record: { Data = PlayerData, LockedBy = JobId?, LockTime = os.time() }.
-- Session lock: a server refuses to load data locked by another live server
-- (lock refreshed on every autosave; stale after LOCK_TIMEOUT).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Format = require(Shared.Format)
local CapsuleConfig = require(Shared.Config.CapsuleConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local TrainingConfig = require(Shared.Config.TrainingConfig)

local Remotes = ReplicatedStorage.Remotes

local STORE_NAME = "PlayerData_v1"
local SCHEMA_VERSION = 1
local AUTOSAVE_SECONDS = 120
local LOCK_TIMEOUT = 600
local MAX_ATTEMPTS = 5

type Profile = { Data: Types.PlayerData, CanSave: boolean }

local PlayerDataService = {}

local profiles: { [Player]: Profile } = {}
local store: DataStore? = nil

local function defaultData(): Types.PlayerData
	local ownedEquipment = {}
	for _, e in TrainingConfig.List do
		if e.Price == 0 then
			ownedEquipment[e.Id] = true
		end
	end
	return {
		Version = SCHEMA_VERSION,
		Strength = 0,
		Level = 1,
		Money = EconomyConfig.StartingMoney,
		EquippedCapsule = CapsuleConfig.Default,
		OwnedCapsules = { [CapsuleConfig.Default] = true },
		OwnedEquipment = ownedEquipment,
		Inventory = {},
		NextMutantUid = 1,
		TotalThrows = 0,
	}
end

-- Fills keys missing from older saves. Future schema migrations go here (by Version).
local function reconcile(data: any): Types.PlayerData
	local defaults = defaultData()
	if type(data) ~= "table" then
		return defaults
	end
	for k, v in defaults :: any do
		if data[k] == nil then
			data[k] = v
		end
	end
	data.Version = SCHEMA_VERSION
	return data
end

local function key(player: Player): string
	return "Player_" .. player.UserId
end

local function loadAsync(player: Player): Types.PlayerData?
	local ds = store :: DataStore
	for attempt = 1, MAX_ATTEMPTS do
		local locked = false
		local loaded: Types.PlayerData? = nil
		local ok, err = pcall(function()
			ds:UpdateAsync(key(player), function(old: any)
				if type(old) == "table" and old.LockedBy and old.LockedBy ~= game.JobId and os.time() - (old.LockTime or 0) < LOCK_TIMEOUT then
					locked = true
					return nil -- cancel: another server still owns this data
				end
				local record = if type(old) == "table" then old else {}
				record.Data = reconcile(record.Data)
				record.LockedBy = game.JobId
				record.LockTime = os.time()
				loaded = record.Data
				return record
			end)
		end)
		if ok and not locked and loaded then
			return loaded
		end
		warn(string.format("[PlayerData] load attempt %d for %s failed: %s", attempt, player.Name, if locked then "session locked" else tostring(err)))
		if not player.Parent then
			return nil
		end
		task.wait(attempt * 2)
	end
	return nil
end

local function saveAsync(player: Player, profile: Profile, release: boolean)
	if not profile.CanSave then
		return
	end
	local ds = store :: DataStore
	for attempt = 1, MAX_ATTEMPTS do
		local ok, err = pcall(function()
			ds:UpdateAsync(key(player), function(old: any)
				if type(old) == "table" and old.LockedBy and old.LockedBy ~= game.JobId then
					return nil -- lock was taken over: never overwrite another server's data
				end
				return {
					Data = profile.Data,
					LockedBy = if release then nil else game.JobId,
					LockTime = os.time(),
				}
			end)
		end)
		if ok then
			return
		end
		warn(string.format("[PlayerData] save attempt %d for %s failed: %s", attempt, player.Name, tostring(err)))
		task.wait(attempt)
	end
end

-- Pushes cheap stats as attributes + leaderstats (every change).
function PlayerDataService.replicateStats(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local d = profile.Data
	player:SetAttribute("Strength", d.Strength)
	player:SetAttribute("Level", d.Level)
	player:SetAttribute("Money", d.Money)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Money") :: StringValue).Value = Format.abbreviate(d.Money);
		(ls:FindFirstChild("Level") :: IntValue).Value = d.Level
	end
end

-- Pushes the full snapshot (inventory, owned items). Call when collections change.
function PlayerDataService.pushState(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	PlayerDataService.replicateStats(player)
	local d = profile.Data
	Remotes.StateChanged:FireClient(player, {
		EquippedCapsule = d.EquippedCapsule,
		OwnedCapsules = d.OwnedCapsules,
		OwnedEquipment = d.OwnedEquipment,
		Inventory = d.Inventory,
		TotalThrows = d.TotalThrows,
	})
end

function PlayerDataService.get(player: Player): Types.PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function PlayerDataService.all(): { [Player]: Types.PlayerData }
	local out = {}
	for player, profile in profiles do
		out[player] = profile.Data
	end
	return out
end

local function createLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local money = Instance.new("StringValue")
	money.Name = "Money"
	money.Parent = ls
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Parent = ls
	ls.Parent = player
end

local function onPlayerAdded(player: Player)
	local data: Types.PlayerData? = nil
	local canSave = store ~= nil
	if store then
		data = loadAsync(player)
		if not data then
			if player.Parent then
				player:Kick("Could not load your data. Please rejoin in a minute.")
			end
			return
		end
	else
		data = defaultData() -- Studio without API access: in-memory only
	end
	local profile: Profile = { Data = data :: Types.PlayerData, CanSave = canSave }
	if not player.Parent then
		saveAsync(player, profile, true) -- left while loading: release the lock
		return
	end
	profiles[player] = profile
	createLeaderstats(player)
	player:SetAttribute("DataLoaded", true)
	PlayerDataService.pushState(player)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		saveAsync(player, profile, true)
	end
end

function PlayerDataService.Init()
	local ok, result = pcall(function()
		local ds = DataStoreService:GetDataStore(STORE_NAME)
		if RunService:IsStudio() then
			ds:GetAsync("__probe") -- errors if Studio API access is off
		end
		return ds
	end)
	if ok then
		store = result
	elseif RunService:IsStudio() then
		warn("[PlayerData] DataStores unavailable in Studio, using in-memory data (nothing is saved): " .. tostring(result))
	else
		error("[PlayerData] DataStores unavailable: " .. tostring(result))
	end
end

function PlayerDataService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		local pending = 0
		for player, profile in profiles do
			pending += 1
			task.spawn(function()
				saveAsync(player, profile, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	while true do
		task.wait(AUTOSAVE_SECONDS)
		for player, profile in profiles do
			task.spawn(saveAsync, player, profile, false)
		end
	end
end

return PlayerDataService
