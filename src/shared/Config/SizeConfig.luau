--!strict
-- 7 sizes in this order (approved). Scale is the mutant model scale (kept from the
-- approved Baby Slime/Sproutling tiers). Weight and EquipScale are PRELIMINARY.
local Types = require(script.Parent.Parent.Types)

local list: { Types.SizeTier } = {
	{ Id = "Normal", Index = 1, Weight = 85, Scale = 1, EquipScale = 1 },
	{ Id = "Big", Index = 2, Weight = 10, Scale = 1.5, EquipScale = 1.15 },
	{ Id = "Huge", Index = 3, Weight = 3.5, Scale = 2.2, EquipScale = 1.3 },
	{ Id = "Giant", Index = 4, Weight = 1, Scale = 3.3, EquipScale = 1.45 },
	{ Id = "Massive", Index = 5, Weight = 0.4, Scale = 5, EquipScale = 1.6 },
	{ Id = "Gigantic", Index = 6, Weight = 0.09, Scale = 7.5, EquipScale = 1.8 },
	{ Id = "Titanic", Index = 7, Weight = 0.01, Scale = 12, EquipScale = 2 },
}

local byId: { [string]: Types.SizeTier } = {}
for _, s in list do
	byId[s.Id] = s
end

return { Status = "Preliminary", List = list, ById = byId }
