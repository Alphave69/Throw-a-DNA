--!strict
-- Every remote in one place. The server creates them in ReplicatedStorage.Remotes at start;
-- clients only wait for them. MinInterval = server rate limit per player (seconds) for
-- client -> server remotes; nil for server -> client ones.
export type RemoteDef = { Name: string, Kind: "Event" | "Function", MinInterval: number? }

local list: { RemoteDef } = {
	{ Name = "GetState", Kind = "Function", MinInterval = 1 }, -- C->S: full snapshot of own data
	{ Name = "Equip", Kind = "Function", MinInterval = 0.25 }, -- C->S: (slotId, uid?) -> ok, reason
	{ Name = "SetAppearance", Kind = "Function", MinInterval = 0.25 }, -- C->S: (slotId, uid?) -> ok, reason
	{ Name = "StateChanged", Kind = "Event" }, -- S->C: snapshot after any change
	{ Name = "Notify", Kind = "Event" }, -- S->C: short message for the player
}

local byName: { [string]: RemoteDef } = {}
for _, r in list do
	byName[r.Name] = r
end

return { List = list, ByName = byName }
