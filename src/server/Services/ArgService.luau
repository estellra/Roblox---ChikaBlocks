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
	invite: Arg.Invite?, -- ■■■'s invitation still open (The Missing Player)
	memory: Arg.Memory?, -- the match against ■■■ being played
	cleared: number, -- lines cleared in the solo run being played (Pacifist)
}
local visits: { [Player]: Visit } = {}
local nextInviteId = 1
local memoryStarter: ((player: Player) -> boolean)? = nil -- PvpService's, set with onMemoryAccepted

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
			invite = nil,
			memory = nil,
			cleared = 0,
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
	if opened == Arg.EGGS.missing_player.chapter then
		ArgService.offerMemory(player)
	end
	if id == "ending" then
		ArgService.grantEnding(player, data)
	end
end

-- The ending (ARG_LORE 7.2 to 7.4): the cosmetics it gives (once: owning is a set), then its words and the picture.
function ArgService.grantEnding(player: Player, data: PlayerData.PlayerData)
	if #Arg.endingRewards(data.cosmetics) > 0 then
		player:SetAttribute("BlockSkin", data.cosmetics.equipped.BlockSkin) -- as CosmeticService does
	end
	-- Required here, not at the top: GameService requires this module.
	local GameService = (require :: any)("./GameService")
	GameService.sendProfile(player)
	ArgService.endingEvent(player)
end

-- The ending's words and the picture, for Block Rain's last moments.
function ArgService.endingEvent(player: Player)
	local ending = ArgContent.ENDING
	ArgService.event(player, "ending", {
		first = ending.first,
		lines = ending.lines,
		picture = ArgPatterns.PICTURE,
		music = ArgConfig.ENDING_MUSIC,
	})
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
	visit.cleared = 0
	Arg.resetTurns(visit.turns)
end

-- A move of the solo run was accepted; it cleared `lines` lines.
function ArgService.moved(player: Player, lines: number?)
	local visit = visitOf(player)
	visit.idleSince = if visit.mode == "normal" then os.time() else nil
	visit.cleared += lines or 0
	Arg.resetTurns(visit.turns)
end

-- The solo run is over: game over (`counts`: the first of the run, toward "runs" conditions unless it was the
-- tutorial), or left for Co-op or PVP (mode nil). After a game over ■■■ may invite the player again.
function ArgService.runEnded(player: Player, counts: boolean, mode: string?)
	local visit = visitOf(player)
	local data = DataService.get(player)
	if data and counts and visit.mode == "normal" then
		Arg.countRun(data.arg)
	end
	visit.idleSince = nil
	if mode == "memory" and data then
		local rain, found = Arg.pacifist(data.arg, visit.cleared, os.time())
		if found then
			ArgService.found(player, data, "pacifist", nil)
		end
		if rain then
			ArgService.event(player, "pacifist", ArgService.rainPayload())
		end
	end
	if mode == nil then
		visit.mode = nil
	else
		ArgService.offerMemory(player)
	end
end

-- What Block Rain needs, sent with Pacifist (PHASE10 "Chapter 05"): the words, the house to build, the hints.
function ArgService.rainPayload(): any
	local lines, rain = ArgContent.LINES, ArgConfig.EGGS.block_rain
	return {
		text = lines.pacifist,
		invite = lines.invite,
		wrong = lines.rainWrong,
		pause = lines.rainPause,
		house = ArgPatterns.PROMISE,
		hints = ArgContent.RAIN_HINTS,
		noiseShare = rain.noiseShare,
		hintSeconds = rain.hintSeconds,
	}
end

-- A set was dealt in the normal solo run: now and then one of its pieces looks wrong (The Wrong Piece). Only the
-- client draws it; the egg counts because the server sent it.
function ArgService.dealt(player: Player)
	local visit = visitOf(player)
	local data = DataService.get(player)
	if not data or visit.mode ~= "normal" then
		return
	end
	if Arg.check(data.arg, "wrong_piece", ArgService.context(player, data, visit.mode)) then
		ArgService.event(player, "wrong_piece", { slot = math.random(1, 3), text = ArgContent.LINES.wrongPiece })
		ArgService.discover(player, "wrong_piece")
	end
end

-- A solo run's empty board is on the player's screen (after its "start" state): The Forgotten may flash on it (The
-- Board Remembers), and its first set may hold The Wrong Piece.
function ArgService.runShown(player: Player)
	local visit = visitOf(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if Arg.check(data.arg, "board_remembers", ArgService.context(player, data, visit.mode)) then
		local cells, id = Arg.rememberedCells(math.random)
		ArgService.event(player, "board_remembers", { cells = cells, id = id })
		ArgService.discover(player, "board_remembers")
	end
	ArgService.dealt(player)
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

-- The Missing Player ---------------------------------------------------------------------------------------------

-- ■■■ invites the player to a match (shown like a Duel invitation), unless one is open or being played, or the key is
-- not theirs to find now.
function ArgService.offerMemory(player: Player)
	local visit = visitOf(player)
	local data = DataService.get(player)
	local now = os.time()
	if not data or visit.memory or (visit.invite and now <= visit.invite.expiresAt) then
		return
	end
	local id = "missing_player"
	if data.arg.chapter < Arg.EGGS[id].chapter or not Arg.canDiscover(data.arg, id, now) then
		return
	end
	if not Arg.check(data.arg, id, ArgService.context(player, data, visit.mode)) then
		return
	end
	local seconds = ArgConfig.EGGS.missing_player.inviteSeconds
	visit.invite = { id = nextInviteId, expiresAt = now + seconds }
	nextInviteId += 1
	ArgService.event(player, "invite", { id = visit.invite.id, name = ArgContent.MISSING_NAME, seconds = seconds })
end

-- PvpService starts the match against ■■■ when the player accepts (true when it started).
function ArgService.onMemoryAccepted(callback: (player: Player) -> boolean)
	memoryStarter = callback
end

local function onAccept(player: Player, raw: unknown)
	if not reports:allow(player) then
		return
	end
	local data = DataService.get(player)
	local visit = visitOf(player)
	if not data or not Arg.acceptInvite(data.arg, visit.invite, raw, os.time()) then
		return
	end
	visit.invite = nil
	if memoryStarter and memoryStarter(player) then
		visit.memory = { wrong = 0 }
	end
end

-- The bot's name in the match against ■■■.
function ArgService.memoryName(): string
	return ArgContent.MISSING_NAME
end

-- The piece the player must place, and where (PvpService deals it once ■■■ has built its house).
function ArgService.memoryFloor(): { id: string, x: number, y: number, cells: { ArgPatterns.Cell } }
	return ArgPatterns.FLOOR
end

-- What ■■■ builds on its board, piece by piece.
function ArgService.memoryHouse(): { ArgPatterns.PiecePlacement }
	return ArgPatterns.FORGOTTEN
end

-- The floor is in every set from now on: its place shows as a dashed outline on the player's board.
function ArgService.memoryFloorDealt(player: Player)
	ArgService.event(player, "missing_floor", { cells = ArgPatterns.FLOOR.cells })
end

-- The player placed `pieceId` at (x, y) in the match against ■■■. The floor in its place finds the key and returns
-- true (the match ends); elsewhere ■■■ says a line and the floor's outline shows where it goes.
function ArgService.memoryPlaced(player: Player, pieceId: string, x: number, y: number): boolean
	local memory = visitOf(player).memory
	if not memory then
		return false
	end
	local verdict, text = Arg.floorPlaced(memory, pieceId, x, y)
	if verdict == "remembered" then
		ArgService.event(player, "remembered", { text = text }) -- the match's quiet end, instead of its result
		ArgService.discover(player, "missing_player")
		return true
	elseif verdict == "wrong" then
		ArgService.event(player, "missing_wrong", { text = text, cells = ArgPatterns.FLOOR.cells })
	end
	return false
end

-- The match against ■■■ is over. Without the floor in place it ends quietly, and the invitation comes back later.
function ArgService.memoryEnded(player: Player, remembered: boolean)
	local visit = visits[player] -- not visitOf: the player may have left the server
	if not visit or not visit.memory then
		return
	end
	visit.memory = nil
	if not remembered then
		ArgService.event(player, "line", { text = ArgContent.LINES.missingLost })
	end
end

-- The Third Player ----------------------------------------------------------------------------------------------

local function realPlayers(members: { any }): { Player }
	local list = {}
	for _, member in members do
		if typeof(member) == "Instance" and member:IsA("Player") then
			table.insert(list, member)
		end
	end
	return list
end

-- Whether the Echo may play in this Co-op run now: one of its players is enough.
function ArgService.thirdMay(members: { any }): boolean
	for _, player in realPlayers(members) do
		local data = DataService.get(player)
		if data and Arg.thirdMay(data.arg, ArgService.context(player, data, nil)) then
			return true
		end
	end
	return false
end

-- The Echo's play, for CoopService to pace.
function ArgService.thirdSteps(): { Arg.ThirdStep }
	return Arg.thirdSteps()
end

-- Both players of the run found The Third Player, whatever their chapter. Events go to these two only.
function ArgService.thirdFound(members: { any })
	for _, player in realPlayers(members) do
		ArgService.discover(player, "third_player")
	end
end

-- Sends one step of the Echo's play (or "end") to the run's players only.
function ArgService.thirdEvent(members: { any }, payload: any)
	for _, player in realPlayers(members) do
		ArgService.event(player, "third_player", payload)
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
	elseif id == "wrong_piece" then
		ArgService.event(player, id, { slot = 1, text = ArgContent.LINES.wrongPiece })
	elseif id == "board_remembers" then
		local cells, piece = Arg.rememberedCells(math.random)
		ArgService.event(player, id, { cells = cells, id = piece })
	elseif id == "invite" then
		visitOf(player).invite = nil
		ArgService.offerMemory(player)
	elseif id == "pacifist" then
		ArgService.event(player, id, ArgService.rainPayload())
	elseif id == "ending" then
		ArgService.endingEvent(player)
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
	Net.ArgAccept.OnServerEvent:Connect(onAccept)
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
			ArgService.offerMemory(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		reports:forget(player)
		clocks:forget(player)
		visits[player] = nil
	end)
end

return ArgService
