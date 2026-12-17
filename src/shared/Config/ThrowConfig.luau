--!strict
-- Timing mini-game and throw rules.
return {
	SliderPeriod = 1.2, -- seconds for the marker to go 0 -> 1 -> 0
	TimingLuckMin = 1.0, -- worst timing
	TimingLuckMax = 2.0, -- perfect timing (marker at centre)
	DistanceLuckPerZone = 0.01, -- Luck *= 1 + this * (ZoneIndex - 1)
	MaxWindowSeconds = 10, -- a started throw expires after this
	CooldownSeconds = 2, -- between two throws
	PadRadius = 24, -- player must stand this close to the throw pad
}
