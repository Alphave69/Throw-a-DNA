--!strict
-- Player save schema: defaults, migrations by Version, and clean-up of broken references.
-- Pure (no Roblox APIs) so every migration is tested in Lune.
-- Adding a field: add it to default() (reconcile fills it for old saves). Changing the meaning
-- of a field: bump CURRENT and add MIGRATIONS[old] = function(data) ... end.
local Types = require(script.Parent.Types)
local ZoneConfig = require(script.Parent.Config.ZoneConfig)
local EquipmentConfig = require(script.Parent.Config.EquipmentConfig)

local CURRENT = 1

local PlayerSchema = {}
PlayerSchema.Current = CURRENT

function PlayerSchema.default(): Types.PlayerData
	local zones: { [string]: boolean } = {}
	for _, z in ZoneConfig.List do
		if z.Default then
			zones[z.Id] = true
		end
	end
	return {
		Version = CURRENT,
		Coins = 0,
		NextUid = 1,
		Mutants = {},
		Equipped = {},
		Appearance = {},
		Progress = { Zones = zones, Bosses = {}, Tutorial = { Step = 0, Done = false } },
		Gear = { Tools = {}, Compasses = {}, Vehicles = {} },
		Features = {},
	}
end

-- MIGRATIONS[v] turns a version-v save into version v+1. Version 0 = a record with no Version.
local MIGRATIONS: { [number]: (any) -> () } = {
	[0] = function(_data) end, -- nothing to convert: reconcile fills every field
}
PlayerSchema.Migrations = MIGRATIONS

-- Copies missing keys from defaults, recursively for tables (keeps every existing value).
local function reconcile(data: any, defaults: any)
	for k, v in defaults do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
end

-- Returns the save at the current version, or nil + reason when it must NOT be used or
-- overwritten (saved by a newer game version, or not a table). Never drops owned mutants.
function PlayerSchema.migrate(raw: any): (Types.PlayerData?, string?)
	if raw == nil then
		return PlayerSchema.default(), nil
	end
	if type(raw) ~= "table" then
		return nil, "corrupt record"
	end
	local version = if type(raw.Version) == "number" then raw.Version else 0
	if version > CURRENT then
		return nil, "saved by a newer version (" .. version .. ")"
	end
	for v = version, CURRENT - 1 do
		MIGRATIONS[v](raw)
	end
	reconcile(raw, PlayerSchema.default())
	raw.Version = CURRENT

	-- Clean up references to mutants that do not exist and slots that no longer exist.
	local data = raw :: Types.PlayerData
	local maxUid = 0
	for uid in data.Mutants do
		maxUid = math.max(maxUid, tonumber(uid) or 0)
	end
	data.NextUid = math.max(data.NextUid, maxUid + 1)
	for _, layer in { data.Equipped, data.Appearance } do
		for slot, uid in layer do
			if not EquipmentConfig.ById[slot] or not data.Mutants[uid] then
				layer[slot] = nil
			end
		end
	end
	for slot in data.Appearance do
		if not data.Equipped[slot] then
			data.Appearance[slot] = nil
		end
	end
	return data, nil
end

return PlayerSchema
