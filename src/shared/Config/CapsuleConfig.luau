--!strict
-- DNA capsules: permanent upgrades, one equipped at a time.
local Types = require(script.Parent.Parent.Types)

local list: { Types.Capsule } = {
	{ Id = "Basic", DisplayName = "Basic Capsule", Price = 0, LuckMultiplier = 1, Color = "#9BE15D" },
	{ Id = "Bronze", DisplayName = "Bronze Capsule", Price = 250, LuckMultiplier = 1.25, Color = "#D9893B" },
	{ Id = "Silver", DisplayName = "Silver Capsule", Price = 2500, LuckMultiplier = 1.6, Color = "#D9E4F0" },
	{ Id = "Gold", DisplayName = "Gold Capsule", Price = 25000, LuckMultiplier = 2.2, Color = "#FFD43B" },
	{ Id = "Diamond", DisplayName = "Diamond Capsule", Price = 250000, LuckMultiplier = 3, Color = "#7AF5FF" },
	{ Id = "Cosmic", DisplayName = "Cosmic Capsule", Price = 5000000, LuckMultiplier = 4.5, Color = "#B05CFF" },
}

local byId: { [string]: Types.Capsule } = {}
for _, c in list do
	byId[c.Id] = c
end

return { List = list, ById = byId, Default = "Basic" }
