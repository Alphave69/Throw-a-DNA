--!strict
-- Cosmetic only, client side: cycles the colour of Rainbow variant highlights (mutants and mutations).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AssetLibrary = require(ReplicatedStorage.Shared.AssetLibrary)

local RainbowController = {}

function RainbowController.Start()
	RunService.Heartbeat:Connect(function()
		local tagged = CollectionService:GetTagged(AssetLibrary.RainbowTag)
		if #tagged == 0 then
			return
		end
		local c = Color3.fromHSV((os.clock() * 0.25) % 1, 0.75, 1)
		for _, h in tagged do
			(h :: Highlight).FillColor = c
		end
	end)
end

return RainbowController
