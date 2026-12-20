--!strict
-- Locations. Forest is the first (approved). Up to 50 locations with open borders and
-- a boss about every 5 (both PRELIMINARY); append only, ids are save data.
local Types = require(script.Parent.Parent.Types)

local list: { Types.Zone } = {
	{ Id = "Forest", Index = 1, Name = "Forest", Neighbours = {}, Default = true },
}

local byId: { [string]: Types.Zone } = {}
for _, z in list do
	byId[z.Id] = z
end

return { List = list, ById = byId, MaxZones = 50, BossEvery = 5 }
