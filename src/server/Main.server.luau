--!strict
-- Server entry point: Init all services in ORDER, then Start them.
-- A service may require only services listed before it (no cycles).
local Services = script.Parent.Services
local ORDER = {
	"TestSceneService",
	"PlayerDataService",
	"InventoryService",
	"StatsService",
	"StateService",
	"EquipmentService",
	"MutationVisualService",
}

local loaded = {}
for _, name in ORDER do
	local service = require(Services:FindFirstChild(name) :: ModuleScript) :: any
	if service.Init then
		service.Init()
	end
	table.insert(loaded, service)
end
for _, service in loaded do
	if service.Start then
		task.spawn(service.Start)
	end
end
local BuildInfo = require(game:GetService("ReplicatedStorage").Shared.Config.BuildInfo)
print(string.format("[Server] %s started, build Phase %s #%d", BuildInfo.Game, BuildInfo.Phase, BuildInfo.Revision))
