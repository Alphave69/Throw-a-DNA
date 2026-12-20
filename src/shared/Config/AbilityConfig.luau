--!strict
-- Abilities referenced by mutants. Only ids and effect tags for now: damage, cooldown,
-- range, area and timings are not approved, so combat is not implemented yet.
local Types = require(script.Parent.Parent.Types)

local list: { Types.Ability } = {
	{ Id = "VineLash", Name = "Vine Lash", Kind = "Active", Effects = { "Damage" } },
	{ Id = "VineRoot", Name = "Rooting Vines", Kind = "Helper", Effects = { "Root" } },
	{ Id = "SlimeShot", Name = "Slime Shot", Kind = "Active", Effects = { "Damage", "Slow" } },
	{ Id = "SlimeShield", Name = "Jelly Shield", Kind = "Helper", Effects = { "Shield" } },
}

local byId: { [string]: Types.Ability } = {}
for _, a in list do
	byId[a.Id] = a
end

return { List = list, ById = byId }
