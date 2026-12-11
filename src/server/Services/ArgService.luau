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
local ArgContent = require("../ArgContent")
local ArgPatterns = require("../ArgPatterns")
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
	mode: string?, -- the solo run being played ("normal" or "tutorial"), nil when there is none (GameService hooks)
	idleSince: number?, -- os.time() of the run's start or last move while a normal solo run is being played
	turns: Arg.Turns, -- Rotate Secret's count for the piece being turned
	session: { [string]: { count: number, lastAt: number } }, -- Arg.Context.session
}
local visits: { [Player]: Visit } = {}

local function visitOf(player: Player): Visit
	local visit = visits[player]
	if not visit then
		visit = {
			offsetMinutes = 0,
			visitedLobby = false,
			mode = nil,
			idleSince = nil,
			turns = { slot = nil, count = 0 },
			session = {},
		}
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

-- GameService hooks: what the solo run is doing. Only the solo game calls these, so Co-op and PVP never count.

-- A solo run started (or restarted) in `mode`.
function ArgService.runStarted(player: Player, mode: string)
	local visit = visitOf(player)
	visit.mode = mode
	visit.idleSince = if mode == "normal" then os.time() else nil
	Arg.resetTurns(visit.turns)
end

-- A move of the solo run was accepted.
function ArgService.moved(player: Player)
	local visit = visitOf(player)
	visit.idleSince = if visit.mode == "normal" then os.time() else nil
	Arg.resetTurns(visit.turns)
end

-- The solo run is over: game over (`counts`: the first of the run, toward "runs" conditions unless it was the
-- tutorial), or left for Co-op or PVP (mode nil).
function ArgService.runEnded(player: Player, counts: boolean, mode: string?)
	local visit = visitOf(player)
	local data = DataService.get(player)
	if data and counts and visit.mode == "normal" then
		Arg.countRun(data.arg)
	end
	visit.idleSince = nil
	if mode == nil then
		visit.mode = nil
	end
end

-- A piece of a normal solo run was turned (Rotate Secret): at the threshold the music cuts and the Echo speaks, in
-- every chapter until the ending; the first time it is Chapter 01's key.
function ArgService.turned(player: Player, slot: number)
	local visit = visitOf(player)
	local data = DataService.get(player)
	if not data or visit.mode ~= "normal" or not Arg.turned(visit.turns, slot, ArgConfig.EGGS.rotate.turns) then
		return
	end
	if Arg.check(data.arg, "rotate", ArgService.context(player, data, visit.mode)) then
		ArgService.event(player, "rotate", { text = Arg.rotateLine(data.arg) }) -- the line of the stage it happened in
		ArgService.discover(player, "rotate")
	end
end

-- The saved Music level changed (SettingsService). At 0 the silence answers (Silence Secret), and once the Lobby is
-- open the Settings panel says where the quiet leads.
function ArgService.musicChanged(player: Player, level: number)
	local data = DataService.get(player)
	if not data or level ~= 0 then
		return
	end
	if data.arg.chapter >= 2 then
		ArgService.event(player, "quiet", { text = ArgContent.LINES.silenceHint })
	end
	if Arg.check(data.arg, "silence", ArgService.context(player, data, visitOf(player).mode)) then
		ArgService.event(player, "silence")
		ArgService.discover(player, "silence")
	end
end

-- Sends the moment of a client egg the server believed (The Forgotten Move: the faded pieces and the line).
local function play(player: Player, id: string)
	if id == "forgotten_move" then
		ArgService.event(player, id, {
			text = ArgContent.LINES.forgottenMove,
			pieces = ArgPatterns.PROMISE,
			shows = ArgConfig.EGGS.forgotten_move.shows,
		})
	end
end

-- Studio debug: plays an egg's moment without finding it.
function ArgService.debugShow(player: Player, id: string): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	if id == "rotate" then
		ArgService.event(player, "rotate", { text = Arg.rotateLine(data.arg) })
	elseif id == "silence" then
		ArgService.event(player, "silence")
	elseif id == "forgotten_move" then
		play(player, id)
	else
		return false
	end
	return true
end

-- Studio debug: as if the solo run's last move was long ago.
function ArgService.debugIdle(player: Player)
	visitOf(player).idleSince = 0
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
	)} offset={visit.offsetMinutes} lobby={visit.visitedLobby} mode={visit.mode or "none"} idle={if visit.idleSince
		then os.time() - visit.idleSince
		else "none"} turns={visit.turns.slot or "-"}:{visit.turns.count}`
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
	local id, found, opened = Arg.report(data.arg, raw, facts, os.time(), ArgService.context(player, data, visit.mode))
	if id == "lobby" then
		visit.visitedLobby = true
	end
	if id then
		play(player, id)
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
