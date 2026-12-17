--!strict
-- Training equipment and the level curve.
-- StrengthRequired(Level) = ceil(LevelCostBase * Level^LevelCostExponent), spent on level-up.
local Types = require(script.Parent.Parent.Types)

local list: { Types.Equipment } = {
	{ Id = "Dumbbell", DisplayName = "Giant Dumbbell", StrengthPerRep = 5, Cooldown = 0.35, Price = 0, Color = "#FF4F6D" },
	{ Id = "Bench", DisplayName = "Mega Bench", StrengthPerRep = 20, Cooldown = 0.35, Price = 500, Color = "#3FA9FF" },
	{ Id = "PunchBag", DisplayName = "Punch Bag", StrengthPerRep = 80, Cooldown = 0.35, Price = 7500, Color = "#FFB627" },
	{ Id = "Treadmill", DisplayName = "Turbo Treadmill", StrengthPerRep = 300, Cooldown = 0.35, Price = 100000, Color = "#5BD95B" },
	{ Id = "GeneSquat", DisplayName = "Gene Squat Rack", StrengthPerRep = 1200, Cooldown = 0.35, Price = 2000000, Color = "#B05CFF" },
}

local byId: { [string]: Types.Equipment } = {}
for _, e in list do
	byId[e.Id] = e
end

return {
	LevelCostBase = 10,
	LevelCostExponent = 1.25,
	MaxLevel = 2000,
	List = list,
	ById = byId,
}
