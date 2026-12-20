--!strict
-- Training: one personal pull-up bar per lab, fixed strength per rep.
-- StrengthRequired(Level) = ceil(LevelCostBase * Level^LevelCostExponent), spent on level-up.
return {
	LevelCostBase = 10,
	LevelCostExponent = 1.25,
	MaxLevel = 2000,
	StrengthPerRep = 5, -- same as the Phase 1 free dumbbell; future upgrades multiply this
	RepCooldown = 0.35, -- seconds between reps
}
