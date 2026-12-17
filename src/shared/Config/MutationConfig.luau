--!strict
-- Genetic variants. Chance in percent, must sum to 100. Order = common -> rare.
-- Visuals are recolours/materials of the base model, never separate models.
local Types = require(script.Parent.Parent.Types)

local list: { Types.MutationTier } = {
	{ Id = "Normal", Chance = 85, IncomeMultiplier = 1, Color = nil, Material = "SmoothPlastic" },
	{ Id = "Golden", Chance = 10, IncomeMultiplier = 2, Color = "#FFD43B", Material = "Foil" },
	{ Id = "Ruby", Chance = 3, IncomeMultiplier = 4, Color = "#E0115F", Material = "Glass" },
	{ Id = "Solar", Chance = 1.5, IncomeMultiplier = 7, Color = "#FF8C1A", Material = "Neon" },
	{ Id = "Rainbow", Chance = 0.45, IncomeMultiplier = 12, Color = "#FF4FD8", Material = "Neon" },
	{ Id = "Quantum", Chance = 0.05, IncomeMultiplier = 30, Color = "#33F5FF", Material = "ForceField" },
}

local byId: { [string]: Types.MutationTier } = {}
for _, m in list do
	byId[m.Id] = m
end

return { List = list, ById = byId }
