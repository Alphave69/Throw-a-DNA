--!strict
-- World layout in studs. +Z is the throw direction. A default R15 character is ~5.5 studs tall.
return {
	PlotSize = 80,
	PlotCount = 6,
	PlotCenterX = 75, -- plots at x = +-75 (left/right of the road)
	PlotRowsZ = { 40, 140, 240 },
	RoadWidth = 40,
	RoadStartZ = -30,
	HubLength = 500, -- ground from RoadStartZ to ThrowOriginZ
	HubWidth = 280,
	TrainingCenterZ = 340,
	ThrowPadZ = 420,
	ThrowOriginZ = 470, -- distance 0 starts here
	BiomeWidth = 360,
}
