--!strict
-- Imported Blender assets (ReplicatedStorage.Assets, see Config/AssetConfig). Roblox-only, used by
-- the server (mutations on characters) and the client (preview). A missing asset is reported by
-- name and file: it is never replaced by primitive geometry.
local CollectionService = game:GetService("CollectionService")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetConfig = require(script.Parent.Config.AssetConfig)
local VariantConfig = require(script.Parent.Config.VariantConfig)

local AssetLibrary = {}

AssetLibrary.RainbowTag = "RainbowFx" -- Highlights whose colour the client cycles

local function source(kind: string, key: string): Instance?
	local root = ReplicatedStorage:FindFirstChild(AssetConfig.Folder)
	local folder = root and root:FindFirstChild(kind)
	return folder and folder:FindFirstChild(key)
end

-- Template or nil + a message that says which file to import.
function AssetLibrary.find(kind: "Mutants" | "Mutations", key: string): (Instance?, string?)
	local cfg = (AssetConfig :: any)[kind][key]
	if not cfg then
		return nil, string.format("%s: Blender-модель ещё не сделана (будет отдельной задачей)", key)
	end
	local inst = source(kind, key)
	if not inst then
		return nil, string.format("%s не импортирован: нужен файл %s (из %s), инструкция — docs/IMPORT_ASSETS.md", key, cfg.File, cfg.Source)
	end
	return inst, nil
end

local function asModel(inst: Instance): Model
	if inst:IsA("Model") then
		return inst
	end
	local m = Instance.new("Model")
	m.Name = inst.Name
	inst.Parent = m
	return m
end

-- A display copy of an imported mutant: anchored, no collisions, in-game looks applied.
function AssetLibrary.mutant(key: string): (Model?, string?)
	local template, err = AssetLibrary.find("Mutants", key)
	if not template then
		return nil, err
	end
	local model = asModel(template:Clone())
	local looks = (AssetConfig.Mutants :: any)[key].Looks
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			local look = looks and looks[d.Name]
			if look then
				d.Color = Color3.fromHex(look.Color)
				d.Transparency = look.Transparency or 0
				d.Material = (Enum.Material :: any)[look.Material or "SmoothPlastic"]
				d:SetAttribute("BaseTransparency", d.Transparency)
			end
		end
	end
	return model, nil
end

-- Variant look on any model: a tinted fill (keeps the texture and its details visible) and a
-- thick dark cartoon outline. Rainbow cycles on the client (RainbowController).
-- shortcut: Highlight tint, max 31 on screen; upgrade to per-variant textures from Blender when variants are final.
function AssetLibrary.applyVariant(model: Model, variantId: string)
	local old = model:FindFirstChild("VariantLook")
	if old then
		old:Destroy()
	end
	local v = VariantConfig.ById[variantId] or VariantConfig.List[1]
	local h = Instance.new("Highlight")
	h.Name = "VariantLook"
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.OutlineColor = Color3.fromRGB(25, 18, 12)
	h.OutlineTransparency = 0.2
	h.FillColor = if v.Color then Color3.fromHex(v.Color) else Color3.new(1, 1, 1)
	h.FillTransparency = if v.Color then 0.55 else 1
	h.Adornee = model
	h.Parent = model
	if v.Effect == "Rainbow" then
		CollectionService:AddTag(h, AssetLibrary.RainbowTag)
	end
end

-- Animations inside an imported model, by clip name. Published Animation objects work everywhere;
-- KeyframeSequences (Animation Editor saves) are registered locally, which works in Studio only.
-- Names may carry the file prefix ("Sproutling_Idle"): only the part after the last "_" counts.
function AssetLibrary.animations(model: Instance): ({ [string]: Animation }, { string })
	local out: { [string]: Animation } = {}
	local problems: { string } = {}
	for _, d in model:GetDescendants() do
		local name = string.match(d.Name, "([^_]+)$") or d.Name
		if d:IsA("Animation") and d.AnimationId ~= "" then
			out[name] = d
		elseif d:IsA("KeyframeSequence") and not out[name] then
			local ok, id = pcall(KeyframeSequenceProvider.RegisterKeyframeSequence, KeyframeSequenceProvider, d)
			if ok then
				local a = Instance.new("Animation")
				a.Name = name
				a.AnimationId = id
				out[name] = a
			else
				table.insert(problems, string.format("%s: %s", d.Name, tostring(id)))
			end
		end
	end
	return out, problems
end

-- The Animator of an imported rig (adds AnimationController + Animator when the import has none).
function AssetLibrary.animator(model: Model): Animator
	local ctrl: Instance? = model:FindFirstChildWhichIsA("AnimationController", true) or model:FindFirstChildWhichIsA("Humanoid", true)
	if not ctrl then
		local c = Instance.new("AnimationController")
		c.Parent = model
		ctrl = c
	end
	local parent = ctrl :: Instance
	local animator = parent:FindFirstChildOfClass("Animator")
	if not animator then
		local a = Instance.new("Animator")
		a.Parent = parent
		return a
	end
	return animator
end

return AssetLibrary
