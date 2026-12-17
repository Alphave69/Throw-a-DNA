--!strict
-- Shared data types. Pure: no Roblox APIs, so Lune tests can load it.

export type Rarity = {
	Id: string,
	Index: number,
	Color: string, -- hex, converted with Color3.fromHex on Roblox side
	IncomeMultiplier: number,
}

export type SizeTier = {
	Id: string,
	Chance: number, -- percent
	IncomeMultiplier: number,
	Scale: number,
}

export type MutationTier = {
	Id: string,
	Chance: number, -- percent
	IncomeMultiplier: number,
	Color: string?, -- nil = keep the mutant's own colour
	Material: string, -- Enum.Material name
}

export type Biome = {
	Index: number,
	Id: string,
	Name: string,
	ShortName: string,
	GroundColor: string,
	AccentColor: string,
	Material: string,
}

export type Zone = {
	Index: number, -- 1..66
	BiomeIndex: number,
	ZoneInBiome: number, -- 1..3
	RequiredLevel: number,
	StartDistance: number,
	EndDistance: number,
}

export type MutantDef = {
	Id: string,
	Name: string,
	BiomeIndex: number,
	Slot: number, -- 1..8 inside the biome, 1 = most common
	Archetype: string,
	RarityIndex: number,
	BaseIncome: number,
}

export type Capsule = {
	Id: string,
	DisplayName: string,
	Price: number,
	LuckMultiplier: number,
	Color: string,
}

export type Equipment = {
	Id: string,
	DisplayName: string,
	StrengthPerRep: number,
	Cooldown: number,
	Price: number,
	Color: string,
}

-- One owned mutant. Only ids are stored; stats come from config.
export type MutantInstance = {
	Uid: number,
	MutantId: string,
	Size: string,
	Mutation: string,
}

export type PlayerData = {
	Version: number,
	Strength: number,
	Level: number,
	Money: number,
	EquippedCapsule: string,
	OwnedCapsules: { [string]: boolean },
	OwnedEquipment: { [string]: boolean },
	Inventory: { MutantInstance },
	NextMutantUid: number,
	TotalThrows: number,
}

export type RollResult = {
	MutantId: string,
	Size: string,
	Mutation: string,
}

-- Sent from server to client after ThrowRelease.
export type ThrowResult = {
	Accuracy: number,
	TimingLuck: number,
	Luck: number,
	ZoneIndex: number,
	Distance: number,
	Mutant: MutantInstance,
	Income: number,
}

return {}
