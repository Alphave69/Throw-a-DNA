--!strict
-- Size tiers. Chance in percent, must sum to 100. Order = common -> rare.
local Types = require(script.Parent.Parent.Types)

local list: { Types.SizeTier } = {
	{ Id = "Normal", Chance = 85, IncomeMultiplier = 1, Scale = 1 },
	{ Id = "Big", Chance = 10, IncomeMultiplier = 1.5, Scale = 1.3 },
	{ Id = "Huge", Chance = 3.5, IncomeMultiplier = 2.5, Scale = 1.7 },
	{ Id = "Giant", Chance = 1, IncomeMultiplier = 4, Scale = 2.2 },
	{ Id = "Massive", Chance = 0.4, IncomeMultiplier = 7, Scale = 2.8 },
	{ Id = "Gigantic", Chance = 0.09, IncomeMultiplier = 12, Scale = 3.5 },
	{ Id = "Titanic", Chance = 0.01, IncomeMultiplier = 25, Scale = 4.5 },
}

local byId: { [string]: Types.SizeTier } = {}
for _, s in list do
	byId[s.Id] = s
end

return { List = list, ById = byId }
