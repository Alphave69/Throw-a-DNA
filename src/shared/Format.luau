--!strict
-- Short number formatting for UI: 1234 -> "1.23K". Pure.
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local Format = {}

function Format.abbreviate(n: number): string
	if n ~= n then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end
	local tier = math.min(math.floor(math.log10(n) / 3), #SUFFIXES - 1)
	local scaled = n / 10 ^ (tier * 3)
	local text = if scaled < 10 then string.format("%.2f", scaled) elseif scaled < 100 then string.format("%.1f", scaled) else string.format("%d", math.floor(scaled))
	return sign .. text .. SUFFIXES[tier + 1]
end

return Format
