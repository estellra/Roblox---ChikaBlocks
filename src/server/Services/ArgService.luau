--!strict
-- The ARG (PHASE10): every egg found, wherever it was noticed, goes through ArgService.discover, which applies the rule
-- in Arg, awards the egg's badge, logs analytics and sends the client its new ArgState. Clients report what only they
-- can see with ArgReport (checked by Arg.report) and their time zone with ArgClock. Everything sent about the ARG goes
-- to one player with FireClient, never FireAllClients.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Arg = require("../Arg")
local ArgConfig = require("../ArgConfig")
local DataService = require("./DataService")
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require("../PlayerData")
local RateLimiter = require("../Util/RateLimiter")
local RewardService = require("./RewardService")

local IS_STUDIO = RunService:IsStudio()
local DATA_WAIT_SECONDS = 30

local ArgService = {}

local reports = RateLimiter.new(ArgConfig.REPORTS.count, ArgConfig.REPORTS.seconds, os.clock)
local clocks = RateLimiter.new(ArgConfig.CLOCKS.count, ArgConfig.CLOCKS.seconds, os.clock)

-- Per player, for this server visit only.
type Visit = {
	offsetMinutes: number,
	visitedLobby: boolean,
	idleSince: number?, -- os.time() of the last move of the solo run on screen (set by GameService, M42)
	session: { [string]: { count: number, lastAt: number } }, -- Arg.Context.session
}
local visits: { [Player]: Visit } = {}

local function visitOf(player: Player): Visit
	local visit = visits[player]
	if not visit then
		visit = { offsetMinutes = 0, visitedLobby = false, idleSince = nil, session = {} }
		visits[player] = visit
	end
	return visit
end

local function logSafely(what: string, call: () -> ())
	local ok, err = pcall(call)
	if not ok and IS_STUDIO then
		warn(`[ChikaBlock] analytics {what} failed: {err}`)
	end
end

-- Sends the player what the client needs of the ARG now.
function ArgService.sendState(player: Player)
	local data = DataService.get(player)
	if data then
		Net.ArgState:FireClient(player, Arg.stateFor(data.arg))
	end
end

-- One moment of the ARG for this player only (see Net: ArgEvent).
function ArgService.event(player: Player, name: string, payload: any?)
	Net.ArgEvent:FireClient(player, name, payload)
end

-- Records egg `id` for the player if Arg allows it now: saves it, awards its badge, logs it and sends the new state.
-- Returns whether it was found just now.
function ArgService.discover(player: Player, id: string): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	local found, opened = Arg.discover(data.arg, id, os.time())
	if found then
		ArgService.found(player, data, id, opened)
	end
	return found
end

-- What follows an egg found by Arg.discover or Arg.report (already saved in data.arg).
function ArgService.found(player: Player, data: PlayerData.PlayerData, id: string, opened: number?)
	local badgeId = (ArgConfig.BADGES :: any)[id] or 0
	if badgeId == 0 and IS_STUDIO then
		print(`[ChikaBlock] ARG egg {id} found by {player.Name} (no badge id yet)`)
	end
	RewardService.awardBadge(player, data, `arg_{id}`, badgeId)
	logSafely("ArgEgg", function()
		AnalyticsService:LogCustomEvent(player, "ArgEgg", 1, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = id,
		})
	end)
	if opened then
		logSafely("ArgChapter", function()
			AnalyticsService:LogProgressionCompleteEvent(player, "Arg", opened - 1, `Chapter{opened - 1}`)
		end)
	end
	ArgService.sendState(player)
end

-- What a check of egg `id` needs besides the saved state (Arg.Context).
function ArgService.context(player: Player, data: PlayerData.PlayerData, mode: string?): Arg.Context
	local visit = visitOf(player)
	return {
		now = os.time(),
		offsetMinutes = visit.offsetMinutes,
		level = data.level,
		bestScore = data.bestScore,
		mode = mode,
		random = math.random,
		session = visit.session,
	}
end

-- Studio debug: the player's ARG and this visit's facts.
function ArgService.describe(player: Player): string
	local data = DataService.get(player)
	if not data then
		return `no data loaded for {player.Name}`
	end
	local found = {}
	for id in data.arg.found do
		table.insert(found, id)
	end
	table.sort(found)
	local visit = visitOf(player)
	return `chapter={data.arg.chapter} rotateStage={data.arg.rotateStage} runs={data.arg.runsInChapter} found={table.concat(
		found,
		","
	)} offset={visit.offsetMinutes} lobby={visit.visitedLobby}`
end

-- Studio debug: moves the player to `chapter` (finding nothing), or back to the start with `reset`.
function ArgService.debugChapter(player: Player, chapter: number, reset: boolean?)
	local data = DataService.get(player)
	if not data then
		return
	end
	if reset then
		data.arg = Arg.newState(os.time())
		visits[player] = nil
	else
		Arg.enterChapter(data.arg, math.clamp(chapter, 1, Arg.ENDED), os.time())
	end
	ArgService.sendState(player)
end

local function onReport(player: Player, raw: unknown)
	if not reports:allow(player) then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	local visit = visitOf(player)
	local facts: Arg.Facts = {
		musicOff = data.volume.music == 0,
		visitedLobby = visit.visitedLobby,
		idleSince = visit.idleSince,
	}
	local id, found, opened = Arg.report(data.arg, raw, facts, os.time())
	if id == "lobby" then
		visit.visitedLobby = true
	end
	if id and found then
		ArgService.found(player, data, id, opened)
	end
end

function ArgService.start(_self: any)
	Net.ArgReport.OnServerEvent:Connect(onReport)
	Net.ArgClock.OnServerEvent:Connect(function(player: Player, raw: unknown)
		if not clocks:allow(player) then
			return
		end
		local offset = Arg.cleanOffset(raw)
		if offset then
			visitOf(player).offsetMinutes = offset
		end
		if DataService.waitForData(player, DATA_WAIT_SECONDS) then
			ArgService.sendState(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		reports:forget(player)
		clocks:forget(player)
		visits[player] = nil
	end)
end

return ArgService
