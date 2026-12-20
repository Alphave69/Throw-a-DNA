--!strict
-- Variants: Normal plus Rainbow, Ruby, Solar (approved names); more come later, append only.
-- Weights are PRELIMINARY. Colour/material/effect drive the look of the mutant AND of
-- its mutation part on the player (e.g. Rainbow Sproutling -> rainbow horns).
local Types = require(script.Parent.Parent.Types)

local list: { Types.Variant } = {
	{ Id = "Normal", Weight = 95, Material = "SmoothPlastic" },
	{ Id = "Ruby", Weight = 3, Color = "#E0115F", Material = "Glass" },
	{ Id = "Solar", Weight = 1.5, Color = "#FF8C1A", Material = "Neon", Effect = "Solar" },
	{ Id = "Rainbow", Weight = 0.5, Color = "#FF4FD8", Material = "Neon", Effect = "Rainbow" },
}

local byId: { [string]: Types.Variant } = {}
for _, v in list do
	byId[v.Id] = v
end

return { Status = "Preliminary", List = list, ById = byId }
