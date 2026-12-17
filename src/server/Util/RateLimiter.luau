--!strict
-- Minimum interval between calls per player. Cleans up when the player leaves.
local Players = game:GetService("Players")

export type RateLimiter = { check: (player: Player) -> boolean }

local RateLimiter = {}

function RateLimiter.new(interval: number): RateLimiter
	local last: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
	return {
		check = function(player: Player): boolean
			local now = os.clock()
			local prev = last[player]
			if prev and now - prev < interval then
				return false
			end
			last[player] = now
			return true
		end,
	}
end

return RateLimiter
