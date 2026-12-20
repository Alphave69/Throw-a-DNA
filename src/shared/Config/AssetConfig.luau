--!strict
-- Imported Blender assets. The owner imports each FBX in Roblox Studio (3D Importer, uploads under
-- their account) and saves the result with "Save to File" as the .rbxm named here. Rojo puts
-- assets/roblox into ReplicatedStorage.Assets, so a new import needs a rebuild, never a code change.
-- No asset ids live in code: they are inside the .rbxm files the importer produced.
-- Guide: docs/IMPORT_ASSETS.md.

export type PartLook = { Color: string, Transparency: number?, Material: string? }
export type MountPart = {
	MountX: number, -- base position across the head, fraction of the head width (- = character's left)
	BaseOffset: { number }, -- base centre relative to the bottom centre of the part's box (design studs)
	Size: { number }, -- part size in design studs (Normal size, design head)
}

return {
	Folder = "Assets", -- ReplicatedStorage.Assets = assets/roblox

	-- ReplicatedStorage.Assets.Mutants.<key>: a Model from the 3D Importer.
	Mutants = {
		Sproutling = {
			File = "assets/roblox/Mutants/Sproutling.rbxm",
			Source = "assets/mutants/Sproutling/Sproutling.fbx",
			-- Skinned mesh + 14 bones; clips come from assets/mutants/Sproutling/animations/*.fbx through the
			-- Animation Editor (KeyframeSequence or published Animation inside the model, named after the clip).
			Animations = { "Idle", "Walk", "Happy", "Curious", "Surprised", "Angry", "Sad", "Sleep", "Hatch" },
		},
		BabySlime = {
			File = "assets/roblox/Mutants/BabySlime.rbxm",
			Source = "assets/mutants/BabySlime/BabySlime.fbx",
			Animations = {},
			-- The FBX has geometry only; the game gives each part its approved in-game look (by part name).
			Looks = {
				Body = { Color = "#7FD82A", Transparency = 0.12 },
				Brow_L = { Color = "#2A6A0C" },
				Brow_R = { Color = "#2A6A0C" },
				Bubbles = { Color = "#EFFFC8" },
				CoreGlow = { Color = "#C4FF5A", Transparency = 0.82, Material = "Neon" },
				Dna = { Color = "#F2FF8A", Material = "Neon" },
				DnaRungs = { Color = "#F2FF8A", Material = "Neon" },
				Eye_L = { Color = "#FFFFFF" },
				Eye_R = { Color = "#FFFFFF" },
				HappyArc_L = { Color = "#151528", Transparency = 1 },
				HappyArc_R = { Color = "#151528", Transparency = 1 },
				Iris_L = { Color = "#151528" },
				Iris_R = { Color = "#151528" },
				Shine_L = { Color = "#FFFFFF", Material = "Neon" },
				Shine_R = { Color = "#FFFFFF", Material = "Neon" },
			} :: { [string]: PartLook },
			-- Simple emotions by part visibility (no bones in this model): parts shown / hidden.
			Emotions = {
				Neutral = { Show = {}, Hide = {} },
				Happy = { Show = { "HappyArc_L", "HappyArc_R" }, Hide = { "Iris_L", "Iris_R", "Shine_L", "Shine_R" } },
			} :: { [string]: { Show: { string }, Hide: { string } } },
		},
	},

	-- ReplicatedStorage.Assets.Mutations.<key>: worn on the character. Numbers from
	-- assets/equipment/<key>/mounts.json (written by the Blender build; a test keeps them in sync).
	Mutations = {
		OrangeHorns = {
			File = "assets/roblox/Mutations/OrangeHorns.rbxm",
			Source = "assets/equipment/OrangeHorns/OrangeHorns.fbx",
			BodyPart = "Head",
			HeadWidth = 1.2, -- design head width; the real head width rescales everything
			Sink = 0.12, -- bases sit this far below the top of the head (design studs)
			Parts = {
				Horn_L = { MountX = -0.25, BaseOffset = { 0.1701, 0.036, -0.0516 }, Size = { 0.6009, 1.0083, 0.3697 } },
				Horn_R = { MountX = 0.25, BaseOffset = { -0.1701, 0.036, -0.0516 }, Size = { 0.6009, 1.0083, 0.3697 } },
			} :: { [string]: MountPart },
		},
	},

	-- Preview stage (Studio only): far from the play area, neutral floor.
	Preview = { Position = { 0, 0, 4000 }, Floor = { 60, 1, 60 }, FloorColor = "#9A9DA6", FillScreen = 0.7 },
}
