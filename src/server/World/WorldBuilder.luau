--!strict
-- Builds the world from config: hub (walls, throw zone, leaderboards, buyer),
-- 6 fenced labs in one row and the 22-biome corridor. Pieces live in sibling modules.
-- Scale reference: a default R15 character is ~5.5 studs tall.
local HubBuilder = require(script.Parent.HubBuilder)
local PlotBuilder = require(script.Parent.PlotBuilder)
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local WorldBuilder = {}

-- Filled by build(); read by PlotService. Index = PlotId.
WorldBuilder.Plots = {} :: { Model }

function WorldBuilder.build()
	local old = workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "World"
	HubBuilder.build(world)
	WorldBuilder.Plots = PlotBuilder.build(world)
	BiomeBuilder.build(world)
	world.Parent = workspace
end

return WorldBuilder
