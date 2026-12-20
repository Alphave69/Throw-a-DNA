--!strict
-- Player stats (approved list). Base, Min and Max are PRELIMINARY; the formula lives in Stats.luau.
local Types = require(script.Parent.Parent.Types)

local ORDER: { Types.StatId } = {
	"MovementSpeed",
	"SearchRadius",
	"SearchAccuracy",
	"Luck",
	"CoinMultiplier",
	"CapsuleDamage",
	"AttackSpeed",
	"AbilityDamage",
	"CooldownReduction",
	"MaxHealth",
	"Defense",
}

local DEFS: { [string]: { Base: number, Min: number, Max: number } } = {
	MovementSpeed = { Base = 16, Min = 8, Max = 40 }, -- studs/s, Humanoid.WalkSpeed
	SearchRadius = { Base = 1, Min = 0.5, Max = 5 }, -- multiplier on the compass radius
	SearchAccuracy = { Base = 1, Min = 0.5, Max = 5 },
	Luck = { Base = 1, Min = 1, Max = 100 },
	CoinMultiplier = { Base = 1, Min = 1, Max = 1000 },
	CapsuleDamage = { Base = 1, Min = 0, Max = 1000 },
	AttackSpeed = { Base = 1, Min = 0.25, Max = 5 },
	AbilityDamage = { Base = 1, Min = 0, Max = 1000 },
	CooldownReduction = { Base = 0, Min = 0, Max = 0.6 }, -- fraction
	MaxHealth = { Base = 100, Min = 1, Max = 100000 },
	Defense = { Base = 0, Min = 0, Max = 0.8 }, -- fraction of damage blocked
}

return { Status = "Preliminary", Order = ORDER, ById = DEFS }
