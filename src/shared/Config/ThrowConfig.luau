--!strict
-- Timing mini-game and throw rules.
return {
	SliderPeriod = 1.2, -- seconds for the marker to go 0 -> 1 -> 0
	TimingLuckMin = 1.0, -- worst timing
	TimingLuckMax = 2.0, -- perfect timing (marker at centre)
	DistanceLuckPerZone = 0.01, -- Luck *= 1 + this * (ZoneIndex - 1)
	MaxWindowSeconds = 10, -- a started throw expires after this
	CooldownSeconds = 2, -- between two throws
	-- Throw mode (client): character locked facing +Z, camera eased behind it looking down the valley.
	AimCamera = { Back = 14, Up = 8, LookAhead = 70, TweenSeconds = 0.5 },
	MaxLockSeconds = 30, -- safety: controls and camera always come back after this
}
