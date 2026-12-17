--!strict
-- Builds a big cartoon placeholder model for a mutant. One builder per archetype;
-- size = Model:ScaleTo, mutation = colour/material. No per-combination models.
-- Roblox-only (uses Instances), so it is not covered by the Lune tests.
local MutantConfig = require(script.Parent.Config.MutantConfig)
local SizeConfig = require(script.Parent.Config.SizeConfig)
local MutationConfig = require(script.Parent.Config.MutationConfig)

local BASE_HEIGHT = 7 -- studs at Normal size, taller than a default character
local BLACK = Color3.new(0, 0, 0)

type PartSpec = { Shape: Enum.PartType, Size: Vector3, Pos: Vector3, Rot: Vector3?, Body: boolean? }

local function ball(d: number, pos: Vector3): PartSpec
	return { Shape = Enum.PartType.Ball, Size = Vector3.one * d, Pos = pos, Body = true }
end
local function block(size: Vector3, pos: Vector3, rot: Vector3?): PartSpec
	return { Shape = Enum.PartType.Block, Size = size, Pos = pos, Rot = rot, Body = true }
end

-- Body parts per archetype, y = 0 is the ground. Front faces -Z.
local SHAPES: { [string]: { PartSpec } } = {
	Blob = { ball(6, Vector3.new(0, 3, 0)) },
	Hopper = { ball(5, Vector3.new(0, 4, 0)), block(Vector3.new(1.5, 2, 4), Vector3.new(-1.5, 1, -0.5)), block(Vector3.new(1.5, 2, 4), Vector3.new(1.5, 1, -0.5)) },
	Crawler = { block(Vector3.new(7, 3, 5), Vector3.new(0, 2.5, 0)), block(Vector3.new(1, 1.5, 1), Vector3.new(-3, 0.75, -2)), block(Vector3.new(1, 1.5, 1), Vector3.new(3, 0.75, -2)), block(Vector3.new(1, 1.5, 1), Vector3.new(-3, 0.75, 2)), block(Vector3.new(1, 1.5, 1), Vector3.new(3, 0.75, 2)) },
	Flapper = { ball(5, Vector3.new(0, 4, 0)), block(Vector3.new(5, 0.6, 3), Vector3.new(-4.5, 5, 0), Vector3.new(0, 0, 25)), block(Vector3.new(5, 0.6, 3), Vector3.new(4.5, 5, 0), Vector3.new(0, 0, -25)) },
	Stomper = { block(Vector3.new(6, 4.5, 5), Vector3.new(0, 4.25, 0)), block(Vector3.new(2, 2, 2), Vector3.new(-1.7, 1, 0)), block(Vector3.new(2, 2, 2), Vector3.new(1.7, 1, 0)) },
	Spiker = { ball(5.5, Vector3.new(0, 2.75, 0)), block(Vector3.new(1, 3, 1), Vector3.new(0, 6, 0), Vector3.new(0, 0, 0)), block(Vector3.new(1, 3, 1), Vector3.new(-2.5, 5, 0), Vector3.new(0, 0, 40)), block(Vector3.new(1, 3, 1), Vector3.new(2.5, 5, 0), Vector3.new(0, 0, -40)) },
	Serpent = { ball(4, Vector3.new(0, 5, -1)), ball(3.5, Vector3.new(0, 2.5, 1.5)), ball(3, Vector3.new(0, 1.5, 4)), ball(2.2, Vector3.new(0, 1.1, 6)) },
	Titan = { block(Vector3.new(5, 5, 3.5), Vector3.new(0, 4.5, 0)), ball(3.5, Vector3.new(0, 8.5, 0)), block(Vector3.new(1.6, 5, 1.6), Vector3.new(-3.4, 4.5, 0)), block(Vector3.new(1.6, 5, 1.6), Vector3.new(3.4, 4.5, 0)), block(Vector3.new(1.6, 2, 1.6), Vector3.new(-1.3, 1, 0)), block(Vector3.new(1.6, 2, 1.6), Vector3.new(1.3, 1, 0)) },
}

-- Where the eyes go (centre between the eyes) per archetype.
local EYES: { [string]: Vector3 } = {
	Blob = Vector3.new(0, 4, -2.6),
	Hopper = Vector3.new(0, 5, -2.2),
	Crawler = Vector3.new(0, 3, -2.6),
	Flapper = Vector3.new(0, 5, -2.2),
	Stomper = Vector3.new(0, 5.2, -2.6),
	Spiker = Vector3.new(0, 3.5, -2.4),
	Serpent = Vector3.new(0, 5.6, -2.8),
	Titan = Vector3.new(0, 9, -1.5),
}

local MutantVisuals = {}

-- Species colour: stable per mutant id, bright and saturated.
function MutantVisuals.speciesColor(biomeIndex: number, slot: number): Color3
	return Color3.fromHSV((biomeIndex * 0.137 + slot * 0.113) % 1, 0.65, 1)
end

function MutantVisuals.build(mutantId: string, sizeId: string, mutationId: string, silhouette: boolean?): Model
	local def = assert(MutantConfig.ById[mutantId], "unknown mutant " .. mutantId)
	local size = SizeConfig.ById[sizeId] or SizeConfig.List[1]
	local mutation = MutationConfig.ById[mutationId] or MutationConfig.List[1]

	local color = if mutation.Color then Color3.fromHex(mutation.Color) else MutantVisuals.speciesColor(def.BiomeIndex, def.Slot)
	local material = (Enum.Material :: any)[mutation.Material] :: Enum.Material

	local model = Instance.new("Model")
	model.Name = def.Name

	local function add(spec: PartSpec, partColor: Color3, partMaterial: Enum.Material): Part
		local p = Instance.new("Part")
		p.Shape = spec.Shape
		p.Size = spec.Size
		local rot = spec.Rot or Vector3.zero
		p.CFrame = CFrame.new(spec.Pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		p.Color = partColor
		p.Material = partMaterial
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end

	for _, spec in SHAPES[def.Archetype] do
		add(spec, if silhouette then BLACK else color, if silhouette then Enum.Material.SmoothPlastic else material)
	end
	model.WorldPivot = CFrame.identity -- pivot on the ground, so PivotTo(groundPoint) works at any scale

	if not silhouette then
		local eye = EYES[def.Archetype]
		for _, side in { -1, 1 } do
			local white = add(ball(1.6, eye + Vector3.new(side * 0.9, 0, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			white.Name = "Eye"
			local pupil = add(ball(0.8, eye + Vector3.new(side * 0.9, 0, -0.55)), BLACK, Enum.Material.SmoothPlastic)
			pupil.Name = "Pupil"
		end
	end

	-- Thick black cartoon outline.
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = if silhouette then Color3.new(1, 1, 1) else BLACK
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model

	local height = BASE_HEIGHT * size.Scale
	model:ScaleTo(size.Scale)
	model:SetAttribute("Height", height)
	model:SetAttribute("Rainbow", mutation.Id == "Rainbow" and not silhouette)
	return model
end

return MutantVisuals
