--!strict
-- Mutant species. Only Baby Slime and Sproutling exist (approved); add no others without approval.
-- BaseStats and Coins are PRELIMINARY. Ids are save data: never rename them.
local Types = require(script.Parent.Parent.Types)

local list: { Types.MutantDefinition } = {
	{
		Id = "BabySlime",
		Name = "Baby Slime",
		Description = "A wobbly jelly drop with a glowing DNA core.",
		Origin = "Forest",
		Rarity = "Common",
		BaseStats = { { Stat = "MaxHealth", Kind = "Add", Value = 10 }, { Stat = "Defense", Kind = "Add", Value = 0.02 } },
		Model = "BabySlime",
		Animations = { "Idle", "Jump" },
		Mutation = "SlimeArm",
		BodyParts = { "LeftArm", "RightArm" },
		ActiveAbility = "SlimeShot",
		HelperAbility = "SlimeShield",
		Coins = 5,
	},
	{
		Id = "Sproutling",
		Name = "Sproutling",
		Description = "A curious little sprout with orange leaf horns.",
		Origin = "Forest",
		Rarity = "Uncommon",
		BaseStats = { { Stat = "SearchRadius", Kind = "Mul", Value = 0.1 }, { Stat = "MovementSpeed", Kind = "Add", Value = 1 } },
		Model = "Sproutling",
		Animations = { "Idle", "Walk", "Happy", "Curious", "Surprised", "Angry", "Sad", "Sleep", "Hatch" },
		Mutation = "OrangeHorns",
		BodyParts = { "Head" },
		ActiveAbility = "VineLash",
		HelperAbility = "VineRoot",
		Coins = 12,
	},
}

local byId: { [string]: Types.MutantDefinition } = {}
for _, m in list do
	byId[m.Id] = m
end

return { List = list, ById = byId }
