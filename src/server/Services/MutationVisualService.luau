--!strict
-- Shows what each equipment slot looks like on the character: the Appearance instance (or the
-- equipped one) -> its species' mutation asset (Blender import), sized by the instance's size and
-- tinted by its variant. Rebuilt on every data change and respawn. Looks only: stats never read this.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Loadout = require(Shared.Loadout)
local Mounts = require(Shared.Mounts)
local AssetLibrary = require(Shared.AssetLibrary)
local AssetConfig = require(Shared.Config.AssetConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local SizeConfig = require(Shared.Config.SizeConfig)
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local Network = require(script.Parent.Parent.Util.Network)
local PlayerDataService = require(script.Parent.PlayerDataService)

local FOLDER = "Mutations"

local MutationVisualService = {}

local warned: { [Player]: { [string]: boolean } } = {}

local function notifyOnce(player: Player, msg: string)
	local seen = warned[player] or {}
	warned[player] = seen
	if not seen[msg] then
		seen[msg] = true
		warn("[Mutations] " .. msg)
		Network.fire("Notify", player, msg)
	end
end

local function wear(player: Player, character: Model, slotId: string, inst: Types.MutantInstance, into: Folder)
	local def = MutantConfig.ById[inst.Species]
	if not def then
		return
	end
	local template, err = AssetLibrary.find("Mutations", def.Mutation)
	if not template then
		notifyOnce(player, err :: string)
		return
	end
	local cfg = (AssetConfig.Mutations :: any)[def.Mutation]
	local bodyPart = character:FindFirstChild(cfg.BodyPart)
	if not (bodyPart and bodyPart:IsA("BasePart")) then
		notifyOnce(player, string.format("%s: у персонажа нет части %s", def.Mutation, cfg.BodyPart))
		return
	end
	local equipScale = (SizeConfig.ById[inst.Size] or SizeConfig.List[1]).EquipScale
	local s = bodyPart.Size
	local model = Instance.new("Model")
	model.Name = slotId
	for _, part in template:GetDescendants() do
		if part:IsA("BasePart") then
			local place = Mounts.place(cfg, part.Name, { s.X, s.Y, s.Z }, equipScale)
			if not place then
				notifyOnce(player, string.format("%s: импортированная деталь %q не описана в AssetConfig — проверь имена деталей после импорта", def.Mutation, part.Name))
				continue
			end
			local p = part:Clone()
			p:ClearAllChildren() -- keeps the mesh; drops importer leftovers (welds, attachments)
			for _, c in part:GetChildren() do
				if c:IsA("SurfaceAppearance") then
					c:Clone().Parent = p
				end
			end
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.Size = Vector3.new(place.Size[1], place.Size[2], place.Size[3])
			p.CFrame = bodyPart.CFrame * CFrame.new(place.Center[1], place.Center[2], place.Center[3])
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = bodyPart
			weld.Part1 = p
			weld.Parent = p
			p.Parent = model
		end
	end
	AssetLibrary.applyVariant(model, inst.Variant)
	model.Parent = into
end

local function refresh(player: Player)
	local character = player.Character
	local data = PlayerDataService.get(player)
	if not (character and data) then
		return
	end
	local old = character:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for _, slot in EquipmentConfig.Slots do
		local inst = Loadout.shown(data, slot.Id)
		if inst and data.Equipped[slot.Id] then
			wear(player, character, slot.Id, inst, folder)
		end
	end
	folder.Parent = character
end

function MutationVisualService.Init()
	PlayerDataService.onChanged(refresh)
	Players.PlayerRemoving:Connect(function(player)
		warned[player] = nil
	end)
end

function MutationVisualService.Start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			refresh(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
end

return MutationVisualService
