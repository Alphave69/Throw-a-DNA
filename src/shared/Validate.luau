--!strict
-- Checks for values that arrive from clients (remote arguments are always `unknown`). Pure.
local Validate = {}

-- A short id-like string (slot ids, uids, item ids): 1..maxLen chars of letters/digits/_.
function Validate.id(v: unknown, maxLen: number?): string?
	if type(v) ~= "string" or #v == 0 or #v > (maxLen or 32) or string.find(v, "[^%w_]") then
		return nil
	end
	return v
end

return Validate
