--!strict
-- Rarity tiers, strictly in this order. IncomeMultiplier = Growth^(Index-1).
local Types = require(script.Parent.Parent.Types)

local GROWTH = 1.6

local defs: { { string } } = {
	{ "Common", "#B8C2CC" },
	{ "Uncommon", "#5BD95B" },
	{ "Rare", "#3FA9FF" },
	{ "Epic", "#B05CFF" },
	{ "Legendary", "#FFB627" },
	{ "Mythic", "#FF4F6D" },
	{ "Secret", "#2B2B2B" },
	{ "Divine", "#FFF27A" },
	{ "Celestial", "#7AF5FF" },
	{ "Eternal", "#FF8AE2" },
	{ "Cosmic", "#6A5BFF" },
	{ "Supreme", "#FF6A00" },
	{ "Sovereign", "#00D9A3" },
	{ "Astral", "#C2B8FF" },
	{ "Godly", "#FFFFFF" },
	{ "Omega", "#FF0055" },
}

local list: { Types.Rarity } = {}
local byId: { [string]: Types.Rarity } = {}
for i, d in defs do
	local r: Types.Rarity = { Id = d[1], Index = i, Color = d[2], IncomeMultiplier = GROWTH ^ (i - 1) }
	list[i] = r
	byId[r.Id] = r
end

return {
	Growth = GROWTH,
	List = list,
	ById = byId,
}
