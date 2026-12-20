--!strict
-- Server side of the network layer. Creates every remote from NetworkConfig in
-- ReplicatedStorage.Remotes and wraps client -> server handlers with the per-player rate
-- limit and a data-loaded check. Handlers get raw `unknown` arguments and must validate them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local RateLimiter = require(script.Parent.RateLimiter)

local Network = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"
for _, def in NetworkConfig.List do
	local r = Instance.new(if def.Kind == "Event" then "RemoteEvent" else "RemoteFunction")
	r.Name = def.Name
	r.Parent = folder
end
folder.Parent = ReplicatedStorage

local function limiterFor(name: string): RateLimiter.RateLimiter
	local def = assert(NetworkConfig.ByName[name], "unknown remote " .. name)
	return RateLimiter.new((assert(def.MinInterval, "server->client remote " .. name)))
end

-- Client -> server function. Returns (false, reason) when limited or not ready.
function Network.onInvoke(name: string, isReady: (Player) -> boolean, handler: (Player, ...unknown) -> ...any)
	local limiter = limiterFor(name)
	local remote = folder:FindFirstChild(name) :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: unknown)
		if not limiter.check(player) then
			return false, "too fast"
		end
		if not isReady(player) then
			return false, "not ready"
		end
		return handler(player, ...)
	end
end

function Network.fire(name: string, player: Player, ...: any)
	(folder:FindFirstChild(name) :: RemoteEvent):FireClient(player, ...)
end

return Network
