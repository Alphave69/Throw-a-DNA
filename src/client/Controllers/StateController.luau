--!strict
-- Client copy of the player's own state (data + stats) from the server. Read-only: the
-- client asks the server to change things and waits for StateChanged.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StateController = {}

local state: any = nil
local changed = Instance.new("BindableEvent")
StateController.Changed = changed.Event -- fires with the new state

function StateController.get(): any
	return state
end

-- Calls a client -> server remote function; returns ok, reason.
function StateController.request(name: string, ...: any): (boolean, string?)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteFunction
	local ok, result, reason = pcall(remote.InvokeServer, remote, ...)
	if not ok then
		return false, tostring(result)
	end
	return result == true, reason
end

function StateController.Start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function set(s: any)
		state = s
		changed:Fire(s)
	end
	(remotes:WaitForChild("StateChanged") :: RemoteEvent).OnClientEvent:Connect(set)
	-- Data may load before this client listens: ask once (retry while the server loads it).
	while state == nil do
		local fn = remotes:WaitForChild("GetState") :: RemoteFunction
		local ok, okFlag, s = pcall(fn.InvokeServer, fn)
		if ok and okFlag == true and state == nil then
			set(s)
		else
			task.wait(1.5)
		end
	end
end

return StateController
