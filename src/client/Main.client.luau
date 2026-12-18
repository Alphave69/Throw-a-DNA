--!strict
-- Client entry point: Init all controllers, then Start them.
local Controllers = script.Parent.Controllers
local ORDER = {
	"UIController",
	"EffectsController",
	"CameraController",
	"RevealController",
	"TrainingController",
	"ThrowController",
	"CreaturePreviewController", -- Studio-only, temporary
}

local loaded = {}
for _, name in ORDER do
	local controller = require(Controllers:FindFirstChild(name) :: ModuleScript) :: any
	if controller.Init then
		controller.Init()
	end
	table.insert(loaded, controller)
end
for _, controller in loaded do
	if controller.Start then
		task.spawn(controller.Start)
	end
end
