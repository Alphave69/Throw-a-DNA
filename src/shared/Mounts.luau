--!strict
-- Where a mutation part sits on a body part. Pure maths (plain number tables) so Lune tests cover it.
-- Mount space: origin at the body part's centre, +Y up, -Z forward (Roblox character space).
-- The base of each part stays on its mount point; a bigger size grows the part from its base.
local Mounts = {}

export type Placement = { Center: { number }, Size: { number } }

-- headSize: real head size {x, y, z}; equipScale: SizeConfig EquipScale of the worn instance.
function Mounts.place(cfg: any, partName: string, headSize: { number }, equipScale: number): Placement?
	local p = cfg.Parts[partName]
	if not p then
		return nil
	end
	local k = headSize[1] / cfg.HeadWidth -- head scale
	local s = k * equipScale -- part scale
	local base = { p.MountX * headSize[1], headSize[2] / 2 - cfg.Sink * k, 0 }
	local size = { p.Size[1] * s, p.Size[2] * s, p.Size[3] * s }
	-- bottom centre = base - BaseOffset; centre = bottom centre + half height
	return {
		Center = { base[1] - p.BaseOffset[1] * s, base[2] - p.BaseOffset[2] * s + size[2] / 2, base[3] - p.BaseOffset[3] * s },
		Size = size,
	}
end

return Mounts
