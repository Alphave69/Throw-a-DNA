--!strict
return {
	StartingMoney = 0,
	IncomeTickSeconds = 1,
	-- BiomeBaseIncome = BiomeIncomeBase * BiomeIncomeGrowth^(BiomeIndex - 1)
	BiomeIncomeBase = 5,
	BiomeIncomeGrowth = 2.2,
	-- Best N mutants earn income (lab slots). Phase 1: auto-placed.
	PlotCapacity = 12,
	InventoryLimit = 200,
}
