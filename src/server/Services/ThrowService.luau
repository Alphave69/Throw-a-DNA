--!strict
-- Throw flow, fully server-authoritative:
--   ThrowStart   -> server opens a session (id + its own start time) for the timing mini-game.
--   ThrowRelease -> server computes the marker position from ITS clock (minus ping),
--                   so the client never reports accuracy. The session is consumed before
--                   anything else, so one throw can only ever be resolved once.
-- The player must stand in the orange throw zone, and after a throw must leave it
-- and step back in before the next one (the client auto-starts on entry).
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Formulas = require(Shared.Formulas)
local Roll = require(Shared.Roll)
local ThrowConfig = require(Shared.Config.ThrowConfig)
local ZoneConfig = require(Shared.Config.ZoneConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local LuckService = require(script.Parent.LuckService)
local MutantService = require(script.Parent.MutantService)
local InventoryService = require(script.Parent.InventoryService)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local Remotes = ReplicatedStorage.Remotes

type Session = { Id: string, StartedAt: number }

local ThrowService = {}

local sessions: { [Player]: Session } = {}
local lastThrow: { [Player]: number } = {}
local startLimiter = RateLimiter.new(0.5)
local needsExit: { [Player]: boolean } = {}

local function inZone(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local p = root.Position
	return Formulas.inThrowZone(p.X, p.Z, WorldConfig.ThrowZone.ServerPadding)
end

local function start(player: Player): (boolean, any)
	if not startLimiter.check(player) then
		return false, "Too fast"
	end
	local data = PlayerDataService.get(player)
	if not data then
		return false, "Data not loaded"
	end
	local existing = sessions[player]
	if existing and os.clock() - existing.StartedAt <= ThrowConfig.MaxWindowSeconds then
		return false, "Already throwing"
	end
	if lastThrow[player] and os.clock() - lastThrow[player] < ThrowConfig.CooldownSeconds then
		return false, "Wait a moment"
	end
	if not inZone(player) then
		return false, "Stand in the THROW DNA zone"
	end
	if needsExit[player] then
		return false, "Leave the zone and step back in"
	end
	if InventoryService.isFull(data) then
		return false, "Inventory is full"
	end
	local session = { Id = HttpService:GenerateGUID(false), StartedAt = os.clock() }
	sessions[player] = session
	return true, { ThrowId = session.Id, Period = ThrowConfig.SliderPeriod }
end

local function release(player: Player, throwId: unknown): (boolean, any)
	local session = sessions[player]
	if type(throwId) ~= "string" or not session or session.Id ~= throwId then
		return false, "No active throw"
	end
	sessions[player] = nil -- consume first: no double resolution
	lastThrow[player] = os.clock()
	needsExit[player] = true

	local data = PlayerDataService.get(player)
	if not data then
		return false, "Data not loaded"
	end
	-- Client saw the slider start ~ping/2 late and its click arrives ~ping/2 late.
	local elapsed = math.max(0, os.clock() - session.StartedAt - player:GetNetworkPing())
	if elapsed > ThrowConfig.MaxWindowSeconds then
		return false, "Throw expired"
	end

	local accuracy = Formulas.accuracy(Formulas.sliderPosition(elapsed))
	local timingLuck = Formulas.timingLuck(accuracy)
	local zoneIndex = ProgressionService.maxZone(data)
	local zone = ZoneConfig.List[zoneIndex]
	local luck = LuckService.compute(data, timingLuck, zoneIndex)

	local roll = MutantService.roll(zoneIndex, luck)
	local mutant = InventoryService.add(data, roll)
	data.TotalThrows += 1
	PlayerDataService.pushState(player)

	local result: Types.ThrowResult = {
		Accuracy = accuracy,
		TimingLuck = timingLuck,
		Luck = luck,
		ZoneIndex = zoneIndex,
		-- Land inside the zone, never past it (keeps a margin from the next zone line).
		Distance = zone.StartDistance + (zone.EndDistance - zone.StartDistance) * (0.2 + 0.6 * MutantService.random()),
		Mutant = mutant,
		Income = Roll.income(mutant.MutantId, mutant.Size, mutant.Mutation),
	}
	return true, result
end

function ThrowService.Init()
	Remotes.ThrowStart.OnServerInvoke = start
	Remotes.ThrowRelease.OnServerInvoke = release
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
		lastThrow[player] = nil
		needsExit[player] = nil
	end)
end

function ThrowService.Start()
	-- Re-arm players who walked out of the zone since their last throw.
	task.spawn(function()
		while true do
			task.wait(0.2)
			for player in needsExit do
				if not inZone(player) then
					needsExit[player] = nil
				end
			end
		end
	end)
end

return ThrowService
