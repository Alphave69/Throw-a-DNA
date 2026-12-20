--!strict
-- Loads/saves player data. Server is the only source of truth. Schema and migrations: PlayerSchema.
-- A save that cannot be read (newer version, corrupt) is never overwritten: the player is kicked.
-- DataStore record: { Data = PlayerData, LockedBy = JobId?, LockTime = os.time() }.
-- Session lock: a server refuses to load data locked by another live server
-- (lock refreshed on every autosave; stale after LOCK_TIMEOUT).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local PlayerSchema = require(Shared.PlayerSchema)

-- Studio play tests use their own store, so they never touch live saves.
local STORE_NAME = if RunService:IsStudio() then "FindAMutant_PlayerData_Studio" else "FindAMutant_PlayerData"
local AUTOSAVE_SECONDS = 120
local LOCK_TIMEOUT = 600
local MAX_ATTEMPTS = 5

type Profile = { Data: Types.PlayerData, CanSave: boolean }

local PlayerDataService = {}

local profiles: { [Player]: Profile } = {}
local store: DataStore? = nil
local listeners: { (Player, Types.PlayerData) -> () } = {}

local function key(player: Player): string
	return "Player_" .. player.UserId
end

local function loadAsync(player: Player): Types.PlayerData?
	local ds = store :: DataStore
	for attempt = 1, MAX_ATTEMPTS do
		local locked = false
		local refused: string? = nil
		local loaded: Types.PlayerData? = nil
		local ok, err = pcall(function()
			ds:UpdateAsync(key(player), function(old: any)
				if type(old) == "table" and old.LockedBy and old.LockedBy ~= game.JobId and os.time() - (old.LockTime or 0) < LOCK_TIMEOUT then
					locked = true
					return nil -- cancel: another server still owns this data
				end
				local record = if type(old) == "table" then old else {}
				local data, why = PlayerSchema.migrate(record.Data)
				if not data then
					refused = why
					return nil -- cancel: never overwrite a save we cannot read
				end
				record.Data = data
				record.LockedBy = game.JobId
				record.LockTime = os.time()
				loaded = record.Data
				return record
			end)
		end)
		if ok and not locked and loaded then
			return loaded
		end
		if refused then
			warn(string.format("[PlayerData] refusing to load %s: %s", player.Name, refused))
			return nil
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

-- Services call this after they change a player's data; listeners (stats, state push) run in order.
function PlayerDataService.changed(player: Player)
	local profile = profiles[player]
	if profile then
		for _, fn in listeners do
			fn(player, profile.Data)
		end
	end
end

function PlayerDataService.onChanged(fn: (Player, Types.PlayerData) -> ())
	table.insert(listeners, fn)
end

-- false = Studio without API access: data lives in memory only and is lost on leave.
function PlayerDataService.canSave(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.CanSave
end

function PlayerDataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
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
		data = PlayerSchema.default() -- Studio without API access: in-memory only
	end
	local profile: Profile = { Data = data :: Types.PlayerData, CanSave = canSave }
	if not player.Parent then
		saveAsync(player, profile, true) -- left while loading: release the lock
		return
	end
	profiles[player] = profile
	player:SetAttribute("DataLoaded", true)
	PlayerDataService.changed(player)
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
		warn("[PlayerData] Studio test mode: DataStores unavailable, data lives in memory only and is NOT saved: " .. tostring(result))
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
