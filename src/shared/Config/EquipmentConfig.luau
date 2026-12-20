--!strict
-- Equipment slots. 5 free base slots (approved). 3 extra slots behind a permanent
-- Game Pass (PRELIMINARY: ~800 Robux, no pass id yet -> the feature stays locked).
-- Extra slots take a mutation for any body part, so a head can wear two (horns + crystal horn).
local Types = require(script.Parent.Parent.Types)

local EXTRA = "ExtraEquipSlots" -- PlayerData.Features key

local slots: { Types.EquipSlot } = {
	{ Id = "Head", BodyPart = "Head" },
	{ Id = "LeftArm", BodyPart = "LeftArm" },
	{ Id = "RightArm", BodyPart = "RightArm" },
	{ Id = "LeftLeg", BodyPart = "LeftLeg" },
	{ Id = "RightLeg", BodyPart = "RightLeg" },
	{ Id = "Extra1", Feature = EXTRA },
	{ Id = "Extra2", Feature = EXTRA },
	{ Id = "Extra3", Feature = EXTRA },
}

local byId: { [string]: Types.EquipSlot } = {}
for _, s in slots do
	byId[s.Id] = s
end

return {
	Slots = slots,
	ById = byId,
	ExtraSlotsFeature = EXTRA,
	ExtraSlotsPass = { GamePassId = nil :: number?, PriceRobux = 800, Status = "Preliminary" },
}
