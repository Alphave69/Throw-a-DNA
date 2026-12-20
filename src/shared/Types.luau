--!strict
-- Shared data types. Pure: no Roblox APIs, so Lune tests can load it.
-- Definition = static content from Config (one per species / item).
-- Instance  = something a player owns, stored in their save (ids only, never stats).

export type Rarity = {
	Id: string,
	Index: number, -- 1 = Common .. 16 = Omega
	Color: string, -- hex, Color3.fromHex on the Roblox side
	Weight: number, -- PRELIMINARY roll weight, not approved
}

export type SizeTier = {
	Id: string,
	Index: number,
	Weight: number, -- PRELIMINARY roll weight
	Scale: number, -- mutant model scale
	EquipScale: number, -- PRELIMINARY scale of the mutation part on the player
}

export type Variant = {
	Id: string,
	Weight: number, -- PRELIMINARY roll weight
	Color: string?, -- nil = keep the species colours
	Material: string, -- Enum.Material name
	Effect: string?, -- client-only cosmetic effect key (e.g. "Rainbow")
}

export type StatId = string -- one of StatConfig.Order

export type StatModifier = {
	Stat: StatId,
	Kind: "Add" | "Mul", -- Add: +Value; Mul: +Value as a fraction (0.1 = +10%)
	Value: number,
	Source: string?, -- for debugging and UI ("Equip:Head")
}

export type BodyPart = "Head" | "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"

export type EquipSlot = {
	Id: string,
	BodyPart: BodyPart?, -- nil = any body part (extra slots)
	Feature: string?, -- the slot is locked until PlayerData.Features[Feature] is true
}

export type Ability = {
	Id: string,
	Name: string,
	Kind: "Active" | "Helper",
	Effects: { string }, -- "Damage", "Root", "Slow", ... numbers are not approved yet
}

export type MutantDefinition = {
	Id: string, -- save data: never rename
	Name: string,
	Description: string,
	Origin: string, -- ZoneConfig id
	Rarity: string, -- RarityConfig id
	BaseStats: { StatModifier }, -- PRELIMINARY passive bonuses while equipped
	Model: string, -- CreatureConfig model key (interim) / asset folder name
	Animations: { string }, -- animation names from the Blender pipeline
	Mutation: string, -- visual mutation type shown on the player ("OrangeHorns")
	BodyParts: { BodyPart }, -- where the mutation can be worn
	ActiveAbility: string, -- AbilityConfig id (player combat ability)
	HelperAbility: string, -- AbilityConfig id (what the mutant itself does)
	Sizes: { string }?, -- nil = every size
	Variants: { string }?, -- nil = every variant
	Coins: number, -- PRELIMINARY base coin value
}

-- One owned mutant. Only ids are stored; everything else comes from config.
export type MutantInstance = {
	Species: string,
	Size: string,
	Variant: string,
	Obtained: number, -- os.time()
}

export type Zone = {
	Id: string, -- save data: never rename
	Index: number,
	Name: string,
	Neighbours: { string }, -- open borders
	Default: boolean, -- unlocked for every new player
}

-- Schemas for future content (no entries until values are approved).
export type CompassDefinition = { Id: string, Name: string, Radius: number, Accuracy: number, UpdateRate: number, Perks: { string } }
export type ToolDefinition = { Id: string, Name: string, Category: "Hammer" | "Sword" | "Staff", Damage: number, Cooldown: number }
export type CapsuleDefinition = { Id: string, Look: string, Health: number, TimeLimit: number, Hints: { string } }

export type PlayerData = {
	Version: number,
	Coins: number,
	NextUid: number,
	Mutants: { [string]: MutantInstance }, -- uid -> instance
	Equipped: { [string]: string }, -- slot id -> uid (stats, abilities)
	Appearance: { [string]: string }, -- slot id -> uid (looks only; missing = the equipped one)
	Progress: {
		Zones: { [string]: boolean },
		Bosses: { [string]: boolean },
		Tutorial: { Step: number, Done: boolean },
	},
	Gear: {
		Tools: { [string]: boolean },
		Compasses: { [string]: boolean },
		Vehicles: { [string]: boolean },
		Tool: string?,
		Compass: string?,
	},
	Features: { [string]: boolean },
}

return {}
