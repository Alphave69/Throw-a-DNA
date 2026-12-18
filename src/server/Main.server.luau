--!strict
-- Server entry point: build the world, then Init all services, then Start them.
local WorldBuilder = require(script.Parent.World.WorldBuilder)

local Services = script.Parent.Services
local ORDER = {
	"PlayerDataService",
	"PlotService",
	"ProgressionService",
	"TrainingService",
	"LuckService",
	"MutantService",
	"InventoryService",
	"EconomyService",
	"ShopService",
	"ThrowService",
}

WorldBuilder.build()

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
print(string.format("[Server] Throw DNA for Mutants started, build Phase %s #%d", BuildInfo.Phase, BuildInfo.Revision))
