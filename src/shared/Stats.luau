--!strict
-- The one place player stats are computed. Systems never change a stat directly: they add
-- modifiers, and this folds them. PRELIMINARY formula (not approved):
--   value = clamp((Base + sum of Add) * (1 + sum of Mul), Min, Max)
-- Pure: no Roblox APIs.
local Types = require(script.Parent.Types)
local StatConfig = require(script.Parent.Config.StatConfig)

local Stats = {}

function Stats.compute(modifiers: { Types.StatModifier }): { [Types.StatId]: number }
	local add: { [string]: number } = {}
	local mul: { [string]: number } = {}
	for _, m in modifiers do
		if StatConfig.ById[m.Stat] then -- unknown stats are ignored, never invented
			local bucket = if m.Kind == "Mul" then mul else add
			bucket[m.Stat] = (bucket[m.Stat] or 0) + m.Value
		end
	end
	local out: { [string]: number } = {}
	for _, id in StatConfig.Order do
		local def = StatConfig.ById[id]
		out[id] = math.clamp((def.Base + (add[id] or 0)) * (1 + (mul[id] or 0)), def.Min, def.Max)
	end
	return out
end

return Stats
