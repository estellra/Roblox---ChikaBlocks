--!strict
-- Runs PVP matches (docs/PHASE6.md, M26). Rooms (RoomService) say who plays whom; PvpMatches holds every match and
-- decides every move; this service wires them to the remotes and to the room's life: a match starts when a "pvp" room
-- is formed (the players' solo runs end), leaving the room or the server during a match loses it, and Play again
-- starts the next one once both have pressed it. Every ordered message of a match goes through one remote
-- (Net.PvpEvent), so it arrives in the order it was sent; the opponent's board goes unreliably (Net.PvpOpponentBoard)
-- after each change and again every second. Times are kept on os.clock() and sent to clients in server time.
--
-- Three kinds of match: "friendly" (a Duel invitation), "bot" (practice against a bot that plays on the server) and
-- "ranked" (M27): the queue (Matchmaker) pairs players of this server and forms their room without an invitation. A
-- ranked match changes rank (PvpRating) unless the pair has had PAIR_RATED_LIMIT rated matches today (PairLimits, in a
-- MemoryStore shared by servers); its loss is written into the players' data when it starts, so leaving can't dodge it
-- (settled before the data is released, or the next time it loads). For the Studio debug bridge the practice bot can
-- also be put in the queue (see bot()), so one Studio window is enough to play a ranked match.
--
-- The shared queue (docs/PHASE9.md, M39): a player of a public server not matched here after QUEUE.GLOBAL_AFTER seconds
-- moves to the queue every server shares (MatchmakingService, mode PvpMatchmaking.MODE). Once a pass pairs them, they
-- are teleported to a match server of this place, where rankedMode.startMatch forms their room and the ranked match runs as
-- here; Queue again and Menu there send them back to a public server.
--
-- The PVP tutorial (M33, see PvpTutorial) runs in PvpTutorialRuns, apart from the matches and the rooms: while a
-- player has one, their PvpPlace, PvpRotate, PvpRequestState and PvpForfeit go to it, and anything else they start
-- (the queue, practice, a solo run, a room) ends it first.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MemoryStoreService = game:GetService("MemoryStoreService")

local ArgService = require("./ArgService")
local Board = require(ReplicatedStorage.Shared.Board)
local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require("./DataService")
local GameService = require("./GameService")
local HttpService = game:GetService("HttpService")
local LeaderboardService = require("./LeaderboardService")
local MatchmakingService = require("./MatchmakingService")
local RewardService = require("./RewardService")
local Matchmaker = require("../Matchmaker")
local PairLimits = require("../PairLimits")
local PvpMatchmaking = require("../PvpMatchmaking")
local PvpRating = require("../PvpRating")
local RankedRules = require("../RankedRules")
local RateLimiter = require("../Util/RateLimiter")
local Seasons = require("../Seasons")
local Net = require(ReplicatedStorage.Shared.Net)
local PvpBoardCodec = require(ReplicatedStorage.Shared.PvpBoardCodec)
local PlayerData = require("../PlayerData")
local Progression = require(ReplicatedStorage.Shared.Progression)
local PvpMatches = require("../PvpMatches")
local PvpTutorial = require(ReplicatedStorage.Shared.PvpTutorial)
local PvpTutorialRuns = require("../PvpTutorialRuns")
local Rng = require(ReplicatedStorage.Shared.Rng)
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local PvpSession = require(ReplicatedStorage.Shared.PvpSession)
local RoomService = require("./RoomService")
local Rooms = require("../Rooms")

local PVP = Config.PVP
local SIZE = Config.GRID_SIZE
local IS_STUDIO = RunService:IsStudio()
local SWEEP_SECONDS = 0.1 -- how often matches whose clock ran out are ended
local BOT_FIRST_USER_ID = -8001
local BOT_RATE = 0.6 -- moves a second of the practice bot
local PAIRS_MAP = "PvpPairs"
local DATA_WAIT_SECONDS = 15

type Bot = { rate: number, afk: boolean, rating: number }

-- A ranked match: whether it counts, the id its players' pending loss was written under, and the points each had.
type RankedMatch = { rated: boolean, pendingId: string, ratings: { number } }

local PvpService = {}

local matches: PvpMatches.PvpMatches
local rating = PvpRating.new(PVP.RATING, PVP.TIERS)
local matchmaker: Matchmaker.Matchmaker
local pairLimits: PairLimits.PairLimits
local bots: { [any]: Bot } = {}
local memoryOpponent: { [any]: any } = {} -- player -> the ■■■ bot of their ARG match (see startMemory)
local botCount = 0
local rankedOf: { [number]: RankedMatch } = {} -- by match id
local pairRated: { [any]: boolean } = {} -- set by the queue for the room it is about to form
local queueLimiter = RateLimiter.new(2, 1, os.clock)
local tickets: { [any]: { id: string, since: number } } = {} -- the queue ticket of each waiting player (analytics)
local globalSince: { [Player]: number } = {} -- os.clock() each player in the shared queue started waiting
local noGlobalUntil: { [Player]: number } = {} -- after the shared queue failed them, they wait here until then
local joinWhenLoaded: { [Player]: boolean } = {} -- asked to queue before their data loaded (e.g. back from a match)
local sentBack: { [Player]: boolean } = {} -- match server: on their way back to a public server
local seasonShift = 0 -- months added to the clock's season, for the Studio debug bridge
local RANK_WRITE_GAP_SECONDS = 20 -- the Rank board is written at most this often per player
local practiceLimiter = RateLimiter.new(1, 2, os.clock)
local tutorialRuns: PvpTutorialRuns.PvpTutorialRuns
local tutorialLimiter = RateLimiter.new(1, 2, os.clock)
local tutorialSkipLimiter = RateLimiter.new(2, 2, os.clock)
local hintsLimiter = RateLimiter.new(2, 2, os.clock)
local tutorialSessionOf: { [Player]: string } = {} -- each player's PVP tutorial, for its funnel

local function enabled(): boolean
	return PVP.ENABLED or IS_STUDIO
end

local function rankedEnabled(): boolean
	return enabled() and PVP.RANKED_ENABLED
end

-- A private server could match its owner with their own second account.
local function isPrivateServer(): boolean
	return game.PrivateServerOwnerId ~= 0
end

local function isPlayer(who: any): boolean
	return typeof(who) == "Instance"
end

-- Sends to a real player who is still in the server; the practice bot hears nothing.
local function fire(who: any, remote: RemoteEvent | UnreliableRemoteEvent, ...: any)
	if isPlayer(who) and (who :: Player).Parent == Players then
		remote:FireClient(who :: Player, ...)
	end
end

-- A time on os.clock() as server time (workspace:GetServerTimeNow), which the clients share.
local function serverTime(time: number): number
	return workspace:GetServerTimeNow() + (time - os.clock())
end

local function nameOf(who: any): string
	if isPlayer(who) then
		return (who :: Player).DisplayName
	end
	return (who :: any).DisplayName or PvpTutorial.BLOCKY_NAME
end

local function userIdOf(who: any): number
	return (who :: any).UserId
end

-- In this server's queue, in the shared one, or on the way to a match from it.
local function isQueued(who: any): boolean
	return matchmaker:isQueued(who) or (isPlayer(who) and MatchmakingService.isQueued(who :: Player))
end

-- Seconds the player has waited in either queue, nil when they aren't in one.
local function queuedWait(who: any): number?
	local since = globalSince[who]
	return matchmaker:waited(who) or (if since then os.clock() - since else nil)
end

-- A player's rank points: their saved data's, or the practice bot's own.
local function ratingOf(who: any): number
	if isPlayer(who) then
		local data = DataService.get(who :: Player)
		return if data then data.pvp.rating else PVP.RATING.START
	end
	local bot = bots[who]
	return if bot then bot.rating else PVP.RATING.START
end

local function telemetry(): any
	return GameService.getTelemetry()
end

-- The season now (shifted by the Studio debug bridge's `pvp season`).
local function seasonNow(): string
	local season = Seasons.id(os.time())
	for _ = 1, seasonShift do
		season = Seasons.following(season)
	end
	return season
end

-- Gives the player the Top 10 medal of the season that just ended, if they finished in it (once; see
-- PvpRating.awardTop). Returns whether it gave one.
local function awardFinalTop(player: Player, data: any): boolean
	local top = LeaderboardService.finalTop()
	if not top then
		return false
	end
	local place = table.find(top.userIds, player.UserId)
	return place ~= nil and rating:awardTop(data.pvp, top.season, place, PVP.TOP_REWARD)
end

-- Roblox badges for the tiers the player has reached this season (first time ever; see Config.PVP.TIER_BADGES).
local function awardTierBadges(player: Player, data: any)
	local reached = Seasons.tierIndex(PVP.TIERS, rating:peakTier(data.pvp)) or 1
	for tier, badgeId in PVP.TIER_BADGES do
		local index = Seasons.tierIndex(PVP.TIERS, tier)
		if index and reached >= index then
			RewardService.awardBadge(player, data, `rank_{tier}`, badgeId)
		end
	end
end

-- Brings the player's rank data up to date: a match left pending in saved data is a loss, a new season rolls over,
-- and a finished season's Top 10 medal is given.
local function prepareRank(data: any, player: Player?)
	rating:settleStale(data.pvp)
	if not PVP.SEASONS_ENABLED then
		return
	end
	if rating:rollSeason(data.pvp, seasonNow()) and player and data.pvp.lastSeason then
		telemetry():pvpSeasonTier(player, data.pvp.lastSeason.tier)
	end
	if player then
		awardFinalTop(player, data)
	end
end

local function wireSnapshot(snapshot: any): any
	local copy = table.clone(snapshot)
	copy.startAt = serverTime(snapshot.startAt)
	copy.endAt = serverTime(snapshot.endAt)
	-- Never locked yet is -inf on the server; any moment in the past says the same.
	copy.lockedUntil = if snapshot.lockedUntil == -math.huge then 0 else serverTime(snapshot.lockedUntil)
	return copy
end

-- How a match ended, as the clients get it (without the players' instances).
local function wireEnd(info: PvpMatches.EndInfo): any
	return {
		matchId = info.matchId,
		kind = info.kind,
		reason = info.reason,
		results = info.results,
		scores = info.scores,
		sent = info.sent,
		blocked = info.blocked,
	}
end

-- A match state as the client wants it: times in server time, and who is playing by seat.
local function wireState(state: PvpMatches.MatchState, me: any): any
	local opponent = matches:opponentOf(me)
	local seated = { me, opponent }
	if state.seat == 2 then
		seated = { opponent, me }
	end
	local ranked = rankedOf[state.matchId]
	local userIds, names = {}, {}
	for seat, member in seated do
		userIds[seat] = if member then userIdOf(member) else 0
		names[seat] = if member then nameOf(member) else "Opponent"
	end
	return {
		matchId = state.matchId,
		kind = state.kind,
		seat = state.seat,
		startAt = serverTime(state.startAt),
		endAt = serverTime(state.endAt),
		you = wireSnapshot(state.you),
		opponent = state.opponent,
		ended = if state.ended then wireEnd(state.ended) else nil,
		userIds = userIds,
		names = names,
		memory = if memoryOpponent[me] ~= nil and memoryOpponent[me] == opponent then true else nil, -- against ■■■
		ranked = if ranked
			then {
				rated = ranked.rated,
				ratings = ranked.ratings,
				tiers = { Seasons.tier(PVP.TIERS, ranked.ratings[1]), Seasons.tier(PVP.TIERS, ranked.ratings[2]) },
			}
			else nil,
	}
end

-- Sends `owner`'s board to their opponent.
local function sendBoard(owner: any)
	local opponent = matches:opponentOf(owner)
	local view = matches:board(owner)
	if opponent ~= nil and view then
		fire(opponent, Net.PvpOpponentBoard, PvpBoardCodec.encode(view))
	end
end

-- Tells both players how the match ended. A ranked match is settled first: each player's pending change is applied
-- (or voided, if the server cancelled it), and each hears what it did to their points.
local function sendEnd(info: PvpMatches.EndInfo)
	local ranked = rankedOf[info.matchId]
	rankedOf[info.matchId] = nil
	for seat, member in info.players do
		local wire = wireEnd(info)
		if isPlayer(member) then
			-- Analytics: this player's match in numbers (the session is gone for a player who left).
			local session = matches:sessionOf(member)
			local result = if info.results then info.results[seat] else "void"
			local scores = info.scores
			telemetry():pvpMatchEnded(
				member,
				{
					kind = info.kind,
					result = result,
					score = scores[seat],
					margin = scores[seat] - scores[3 - seat],
					how = if info.reason == "cancelled"
						then "void"
						elseif info.reason == "left" then "disconnect"
						else info.reason,
					sent = info.sent[seat],
					cancelled = info.blocked[seat],
					taken = if session then session.takenTotal else 0,
					stuck = if session then session.stuckCount else 0,
					pendingAtEnd = if session then #session.pending else 0,
				} :: any
			)
			local ticket = tickets[member]
			if ticket and info.kind == "ranked" then
				telemetry():pvpQueueStep(member, ticket.id, 4) -- Finished
				tickets[member] = nil
			end
		end
		if ranked then
			local before = ranked.ratings[seat]
			local after = before
			local data = if isPlayer(member) then DataService.get(member :: Player) else nil
			if data and ranked.rated then
				local result = if info.results then info.results[seat] else nil
				RankedRules.settle(rating, data.pvp, ranked.pendingId, info.reason, result :: any)
				after = data.pvp.rating
			end
			wire.rating = {
				rated = ranked.rated,
				before = before,
				after = after,
				tierBefore = Seasons.tier(PVP.TIERS, before),
				tier = Seasons.tier(PVP.TIERS, after),
			}
			if data then
				awardTierBadges(member :: Player, data)
				LeaderboardService.flush(member :: Player, data, RANK_WRITE_GAP_SECONDS)
				GameService.sendProfile(member :: Player)
			end
		end
		fire(member, Net.PvpEvent, "end", wire)
	end
end

-- A ranked match starts: when it counts, each player's loss is written into their data now (PvpRating.open) and the
-- pair's daily count goes up.
local function openRanked(matchId: number, players: { any }): RankedMatch
	local ratings = { ratingOf(players[1]), ratingOf(players[2]) }
	local rated = RankedRules.isRated("ranked", pairRated[players[1]] == true and pairRated[players[2]] == true)
	pairRated[players[1]], pairRated[players[2]] = nil, nil
	local ranked: RankedMatch = { rated = rated, pendingId = `{game.JobId}:{matchId}`, ratings = ratings }
	if rated then
		for seat, member in players do
			local data = if isPlayer(member) then DataService.get(member :: Player) else nil
			if data then
				prepareRank(data, member :: Player)
				rating:open(data.pvp, ranked.pendingId, ratings[3 - seat], os.time())
			end
		end
		task.spawn(function()
			pairLimits:record(userIdOf(players[1]), userIdOf(players[2]))
		end)
	end
	return ranked
end

local function startMatch(room: Rooms.Room, kind: string)
	local states = matches:start(room, kind)
	if not states then
		return
	end
	if kind == "ranked" then
		rankedOf[states[1].matchId] = openRanked(states[1].matchId, room.players)
	end
	for seat, member in room.players do
		if isPlayer(member) then
			GameService.abandonRun(member :: Player, "pvp") -- one thing at a time: the solo run is over
		end
		fire(member, Net.PvpEvent, "start", wireState(states[seat], member))
	end
	for _, member in room.players do
		sendBoard(member)
	end
end

-- The PVP tutorial ---------------------------------------------------------------------------------------------

local tutorialLessonLogged: { [Player]: number } = {} -- the furthest lesson logged in the funnel, by player

-- A tutorial lesson's state as the client wants it (a match of kind "tutorial" against Blocky).
local function wireTutorialState(player: Player, state: PvpTutorialRuns.State): any
	return {
		matchId = state.matchId,
		kind = "tutorial",
		seat = 1,
		startAt = serverTime(state.startAt),
		endAt = serverTime(state.endAt),
		you = wireSnapshot(state.you),
		opponent = state.opponent,
		ended = state.ended,
		userIds = { player.UserId, 0 },
		names = { player.DisplayName, PvpTutorial.BLOCKY_NAME },
		tutorial = state.tutorial,
	}
end

-- Sends Blocky's board to the player in the tutorial.
local function sendTutorialBoard(player: any)
	local view = tutorialRuns:board(player)
	if view then
		fire(player, Net.PvpOpponentBoard, PvpBoardCodec.encode(view))
	end
end

-- Logs the funnel step of a lesson that starts, once per lesson.
local function logLesson(player: Player, lesson: number)
	local session = tutorialSessionOf[player]
	if session and lesson > (tutorialLessonLogged[player] or 0) then
		tutorialLessonLogged[player] = lesson
		telemetry():pvpTutorialStep(player, session, lesson)
	end
end

-- Ends the player's tutorial, if they have one (they left it, skipped it, or started something else).
local function endTutorial(player: any)
	if tutorialRuns and tutorialRuns:has(player) then
		tutorialRuns:stop(player)
		tutorialSessionOf[player] = nil
		tutorialLessonLogged[player] = nil
	end
end

-- The match lesson is over: the tutorial counts as done, and the first time it grants its EXP (level EXP only: not
-- score, so no board counts it). Returns what it earned, as a run's rewards, or nil.
local function completeTutorial(player: Player): any?
	local session = tutorialSessionOf[player]
	if session then
		telemetry():pvpTutorialStep(player, session, PvpTutorial.MATCH_LESSON + 1) -- Completed
	end
	local data = DataService.get(player)
	if not data then
		return nil
	end
	PlayerData.markPvpTutorialDone(data)
	local rewards = nil
	if PlayerData.claimPvpTutorialReward(data) then
		local levelBefore, expBefore = data.level, data.exp
		Progression.addExp(data, PVP.TUTORIAL_REWARD_EXP)
		local titles = {}
		for _, milestone in RewardService.sync(player, data) do
			table.insert(titles, milestone.title)
		end
		rewards = {
			expGained = PVP.TUTORIAL_REWARD_EXP,
			levelBefore = levelBefore,
			expBefore = expBefore,
			level = data.level,
			exp = data.exp,
			titles = titles,
		}
	end
	GameService.sendProfile(player)
	RoomService.refresh(player) -- the level may have gone up
	return rewards
end

-- A move in the tutorial, answered as a match's move is; a lesson passed or failed is said after it.
local function tutorialPlace(
	player: Player,
	matchId: unknown,
	moveIndex: unknown,
	slot: unknown,
	x: unknown,
	y: unknown
)
	local outcome = tutorialRuns:place(player, matchId, moveIndex, slot, x, y)
	if outcome.kind == "accepted" then
		local stuck = outcome.stuck
		fire(player, Net.PvpEvent, "result", {
			matchId = outcome.matchId,
			moveIndex = outcome.moveIndex,
			score = outcome.score,
			sent = outcome.sent,
			cancelled = outcome.cancelled,
			pending = outcome.pending,
			refill = outcome.refill,
			stuck = if stuck then { set = stuck.set, lockedUntil = serverTime(stuck.lockedUntil) } else nil,
		})
		sendTutorialBoard(player)
		if outcome.step then
			fire(player, Net.PvpEvent, "tutorial", outcome.matchId, outcome.step)
		end
	elseif outcome.kind == "resync" then
		fire(player, Net.PvpEvent, "state", wireTutorialState(player, outcome.state))
	end
end

-- What PvpTutorialRuns.tick() found to do.
local function onTutorialEvent(event: PvpTutorialRuns.Event)
	local player = event.key
	if event.kind == "start" then
		logLesson(player, event.state.tutorial.lesson)
		fire(player, Net.PvpEvent, "start", wireTutorialState(player, event.state))
	elseif event.kind == "board" then
		sendTutorialBoard(player)
	elseif event.kind == "incoming" then
		fire(player, Net.PvpEvent, "incoming", event.matchId, event.pending)
	elseif event.kind == "end" then
		local wire: any = table.clone(event.info)
		wire.rewards = completeTutorial(player)
		fire(player, Net.PvpEvent, "end", wire)
	end
end

--- Starts the PVP tutorial for a player who has done the solo one and is in nothing else (no room, queue or match):
--- from lesson 1, or `lesson` for the Studio debug bridge. Returns whether it started and, if not, why.
function PvpService.startTutorial(player: Player, lesson: number?): (boolean, string?)
	if not enabled() then
		return false, "off"
	end
	local data = DataService.get(player)
	if not data then
		return false, "loading"
	elseif not data.tutorialDone then
		return false, "tutorial"
	elseif RoomService.roomOf(player) ~= nil or isQueued(player) then
		return false, "busy"
	end
	GameService.abandonRun(player, "pvp") -- one thing at a time: the solo run is over
	local state = tutorialRuns:start(player, lesson)
	tutorialSessionOf[player] = HttpService:GenerateGUID(false)
	tutorialLessonLogged[player] = nil
	logLesson(player, state.tutorial.lesson)
	fire(player, Net.PvpEvent, "start", wireTutorialState(player, state))
	sendTutorialBoard(player)
	return true, nil
end

-- Applies a move from `player` (a client, or the practice bot) and tells the clients what happened.
function PvpService.place(player: any, matchId: unknown, moveIndex: unknown, slot: unknown, x: unknown, y: unknown)
	-- Against ■■■, the piece is looked at before it leaves the tray (only the ARG reads it).
	local mine = if memoryOpponent[player] then matches:sessionOf(player) else nil
	local piece = if mine and typeof(slot) == "number" then mine.game.tray[slot] else nil
	local outcome = matches:place(player, matchId, moveIndex, slot, x, y)
	if outcome.kind == "accepted" then
		local stuck = outcome.stuck
		fire(player, Net.PvpEvent, "result", {
			matchId = outcome.matchId,
			moveIndex = outcome.moveIndex,
			score = outcome.score,
			sent = outcome.sent,
			cancelled = outcome.cancelled,
			pending = outcome.pending,
			refill = outcome.refill,
			stuck = if stuck then { set = stuck.set, lockedUntil = serverTime(stuck.lockedUntil) } else nil,
		})
		sendBoard(player)
		if outcome.incoming then
			fire(outcome.opponent, Net.PvpEvent, "incoming", outcome.matchId, outcome.incoming)
			sendBoard(outcome.opponent)
		end
		if piece and ArgService.memoryPlaced(player, piece.id, x :: number, y :: number) then
			ArgService.memoryEnded(player, true)
			local info = matches:finishNow(player)
			if info then
				sendEnd(info)
			end
		end
	elseif outcome.kind == "resync" then
		fire(player, Net.PvpEvent, "state", wireState(outcome.state, player))
	end
end

local function rematch(player: any, matchId: unknown)
	local votes = matches:rematch(player, matchId)
	if not votes then
		return
	end
	local room = RoomService.roomOf(player)
	if not room then
		return
	end
	for _, member in room.players do
		fire(member, Net.PvpEvent, "votes", matchId, votes.votes)
	end
	if votes.ready then
		startMatch(room, if bots[room.players[1]] or bots[room.players[2]] then "bot" else "friendly")
	end
end

-- The queue state as the player's queue screen shows it: `global` while they are in the shared queue, `matched` once
-- a pass paired them and they are about to be teleported.
local function sendQueueState(player: any, refusal: RankedRules.Refusal?, matched: boolean?)
	local waited = queuedWait(player)
	local others = matchmaker:count() - (if matchmaker:isQueued(player) then 1 else 0)
	fire(player, Net.PvpQueueState, {
		queued = waited ~= nil,
		since = if waited then workspace:GetServerTimeNow() - waited else nil,
		others = others,
		refusal = refusal,
		global = globalSince[player] ~= nil,
		matched = matched == true,
	})
end

-- Takes the player out of the queue; `how` is how the wait ended for the analytics ("cancelled", "bot", "left"),
-- nil when a match was made (logged when the pair is made).
local function leaveQueue(player: any, how: string?)
	joinWhenLoaded[player] = nil
	local waited = queuedWait(player)
	local wasGlobal = globalSince[player] ~= nil
	if wasGlobal then
		globalSince[player] = nil
		-- Too late when a pass took them first: then onMatched has told them, and they go to the match.
		task.spawn(MatchmakingService.cancel, player)
	end
	if (matchmaker:cancel(player) or wasGlobal) and isPlayer(player) then
		RoomService.setQueued(player :: Player, false)
		local ticket = tickets[player]
		if how and waited then
			telemetry():pvpQueueWait(player, waited, how)
		end
		if how and ticket then
			tickets[player] = nil
		end
	end
end

-- A "pvp" room was formed: by the queue (no invitation: ranked), by a Duel invitation (friendly), or with the bot.
local function onRoomFormed(room: Rooms.Room, inviteId: number?)
	for _, member in room.players do
		endTutorial(member) -- a room (Co-op or PVP) replaces the PVP tutorial
		leaveQueue(member) -- and the queue: nobody waits for a match from inside a room
	end
	if room.mode ~= "pvp" then
		return
	end
	local kind = "friendly"
	if inviteId == nil then
		kind = "ranked"
	elseif bots[room.players[1]] or bots[room.players[2]] then
		kind = "bot"
	end
	startMatch(room, kind)
	for _, member in room.players do
		sendQueueState(member)
	end
end

local function onMemberLeft(room: Rooms.Room, player: Player, _seat: number)
	if room.mode ~= "pvp" then
		return
	end
	if MatchmakingService.role() == "match" and player.Parent == Players then
		-- Menu after the match: nothing else to do here. Queue again also leaves the room, then sends PvpQueue(true),
		-- which goes back with the requeue hint: wait a moment for it.
		task.delay(1, PvpService.sendBack, player, nil)
	end
	local info = matches:leave(player)
	if info then
		sendEnd(info) -- leaving a match still going loses it
	end
	-- The practice bot has nothing to do alone: it leaves when the player does.
	for seat, member in room.players do
		if bots[member] and room.present[seat] and member ~= player then
			RoomService.leave(member)
		end
	end
end

local function onRoomClosed(room: Rooms.Room)
	if room.mode ~= "pvp" then
		return
	end
	for _, member in room.players do
		if not isPlayer(member) then
			matches:remove(member)
			bots[member] = nil
		end
	end
end

-- PairLimits' store: the MemoryStore hash map every server shares, keyed by pair.
local function pairStore(): PairLimits.Store
	local map = MemoryStoreService:GetHashMap(PAIRS_MAP)
	return {
		get = function(key: string): (boolean, PairLimits.Record?)
			local ok, value = pcall(function()
				return map:GetAsync(key)
			end)
			return ok, if ok and typeof(value) == "table" then value else nil
		end,
		update = function(key: string, transform: (PairLimits.Record?) -> PairLimits.Record, ttl: number): boolean
			local ok = pcall(function()
				map:UpdateAsync(key, function(old: any): any
					return transform(if typeof(old) == "table" then old else nil)
				end, ttl)
			end)
			return ok
		end,
	}
end

-- Whether the player may join the queue now, and why not.
local function eligibility(player: Player): (boolean, RankedRules.Refusal?)
	return RankedRules.canQueue({
		enabled = rankedEnabled(),
		privateServer = isPrivateServer(),
		data = DataService.get(player),
		minLevel = PVP.MIN_LEVEL,
		busy = RoomService.roomOf(player) ~= nil,
	})
end

local function joinQueue(player: Player)
	if isQueued(player) then
		sendQueueState(player)
		return
	end
	local ok, refusal = eligibility(player)
	if not ok then
		sendQueueState(player, refusal)
		if refusal == "loading" and not joinWhenLoaded[player] then
			joinWhenLoaded[player] = true
			task.spawn(function()
				DataService.waitForData(player, DATA_WAIT_SECONDS)
				if joinWhenLoaded[player] and player.Parent == Players then
					joinWhenLoaded[player] = nil
					joinQueue(player)
				end
			end)
		end
		return
	end
	local data = DataService.get(player)
	if data then
		prepareRank(data, player)
	end
	if matchmaker:enqueue(player, ratingOf(player)) then
		GameService.abandonRun(player, "pvp")
		RoomService.setQueued(player, true)
		local ticket = { id = HttpService:GenerateGUID(false), since = os.clock() }
		tickets[player] = ticket
		telemetry():pvpQueueStep(player, ticket.id, 1) -- Queued
	end
	sendQueueState(player)
end

-- Pairs whoever the queue can match and forms each pair's room; the match starts when it is formed (onRoomFormed).
local function matchQueue()
	for _, pair in matchmaker:tick() do
		local a, b = pair[1], pair[2]
		local function here(): boolean
			return (not isPlayer(a) or (a :: Player).Parent == Players)
				and (not isPlayer(b) or (b :: Player).Parent == Players)
		end
		local rated = here() and pairLimits:isRated(userIdOf(a), userIdOf(b))
		pairRated[a], pairRated[b] = rated, rated -- read by startMatch when the room forms
		-- isRated waits on the MemoryStore: either may have left, joined a room or queued again meanwhile (form
		-- refuses one who joined a room), so their queued flag and ticket are only touched now.
		local requeued = {}
		for _, member in pair do
			requeued[member] = matchmaker:isQueued(member)
			if isPlayer(member) and not requeued[member] then
				RoomService.setQueued(member :: Player, false)
			end
		end
		if here() and not requeued[a] and not requeued[b] and RoomService.form(a, b, "pvp") then
			for index, member in pair do
				local ticket = tickets[member]
				if isPlayer(member) and ticket then
					telemetry():pvpQueueStep(member, ticket.id, 2) -- Matched
					telemetry():pvpQueueWait(member, os.clock() - ticket.since, "matched")
					telemetry():pvpMatched(member, ratingOf(member) - ratingOf(pair[3 - index]), not rated)
					if matches:peek(member) then
						telemetry():pvpQueueStep(member, ticket.id, 3) -- Started
					end
				end
			end
		else
			pairRated[a], pairRated[b] = nil, nil
			for _, member in pair do
				if not requeued[member] then
					tickets[member] = nil
				end
				sendQueueState(member) -- out of the queue (or back in it); the screen lets them join again
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if matchmaker:isQueued(player) then
			sendQueueState(player) -- who else is waiting changes
		end
	end
	if MatchmakingService.role() == "public" then
		for _, player in Players:GetPlayers() do
			local waited = matchmaker:waited(player)
			if waited and waited >= PVP.QUEUE.GLOBAL_AFTER and os.clock() >= (noGlobalUntil[player] or 0) then
				task.spawn(PvpService.goGlobal, player, waited)
			end
		end
	end
end

--- Match server: sends the player back to a public server, once.
function PvpService.sendBack(player: Player, hint: { [string]: any }?)
	if sentBack[player] or player.Parent ~= Players then
		return
	end
	sentBack[player] = true
	MatchmakingService.returnToLobby({ player }, hint)
end

--- Moves a player who waited `waited` seconds in this server's queue to the shared one; back here if that fails.
function PvpService.goGlobal(player: Player, waited: number)
	if not matchmaker:cancel(player) then
		return
	end
	globalSince[player] = os.clock() - waited
	local ok = MatchmakingService.publish(player, PvpMatchmaking.MODE, ratingOf(player), os.time() - math.floor(waited))
	if not ok and globalSince[player] then
		globalSince[player] = nil
		noGlobalUntil[player] = os.clock() + PVP.QUEUE.GLOBAL_RETRY_SECONDS
		if player.Parent == Players then
			matchmaker:enqueue(player, ratingOf(player), os.clock() - waited)
		end
	end
	sendQueueState(player)
end

-- The shared queue's ranked PVP mode (see MatchmakingService). Lobby side: matched, dropped. Match server side:
-- startMatch, onCancelled.
local function returnHint(reason: string?): { [string]: any }
	return { requeue = true, reason = reason }
end

local rankedMode: MatchmakingService.Mode = {
	name = PvpMatchmaking.MODE,
	groupSize = 2,
	group = function(entries: { any }, now: number): { { any } }
		return PvpMatchmaking.group(entries, now, PVP.QUEUE)
	end,
	onMatched = function(player: Player): { [string]: any }?
		local waited = queuedWait(player)
		globalSince[player] = nil
		local ticket = tickets[player]
		if ticket then
			telemetry():pvpQueueStep(player, ticket.id, 2) -- Matched
			telemetry():pvpQueueWait(player, waited or 0, "matched_global")
		end
		sendQueueState(player, nil, true)
		return if ticket then { ticket = ticket.id } else nil
	end,
	onDropped = function(player: Player, why: string)
		globalSince[player] = nil
		noGlobalUntil[player] = os.clock() + PVP.QUEUE.GLOBAL_RETRY_SECONDS
		if string.sub(why, 1, 8) == "teleport" then
			telemetry():xServer(player, "teleport_fail")
		end
		-- Back to waiting here, as long as they waited.
		local ticket = tickets[player]
		if ticket and player.Parent == Players and RoomService.roomOf(player) == nil then
			matchmaker:enqueue(player, ratingOf(player), ticket.since)
		elseif player.Parent == Players then
			RoomService.setQueued(player, false)
		end
		sendQueueState(player)
	end,
	startMatch = function(players: { Player }, _record: any)
		if #players ~= 2 then
			MatchmakingService.returnToLobby(players, returnHint("opponent_missing"))
			return
		end
		local a, b = players[1], players[2]
		for _, player in players do
			-- The lobby's queue ticket, for the funnel only (clients can change TeleportData).
			local data = player:GetJoinData().TeleportData
			if typeof(data) == "table" and typeof(data.ticket) == "string" and #data.ticket <= 64 then
				tickets[player] = { id = data.ticket, since = os.clock() }
			end
		end
		local rated = pairLimits:isRated(a.UserId, b.UserId)
		pairRated[a], pairRated[b] = rated, rated -- read by startMatch when the room forms
		if not RoomService.form(a, b, "pvp") then
			pairRated[a], pairRated[b] = nil, nil
			MatchmakingService.returnToLobby(players, returnHint("opponent_missing"))
			return
		end
		for index, player in players do
			telemetry():pvpMatched(player, ratingOf(player) - ratingOf(players[3 - index]), not rated)
			local ticket = tickets[player]
			if ticket and matches:peek(player) then
				telemetry():pvpQueueStep(player, ticket.id, 3) -- Started
			end
		end
	end,
	onCancelled = function(players: { Player }, _record: any)
		for _, player in players do
			telemetry():xServer(player, "arrival_timeout")
		end
		MatchmakingService.returnToLobby(players, returnHint("opponent_missing"))
	end,
}

function PvpService.init(_self: any)
	matchmaker = Matchmaker.new({ clock = os.clock, settings = PVP.QUEUE })
	MatchmakingService.register(rankedMode)
	pairLimits = PairLimits.new({
		store = pairStore(),
		clock = os.time,
		limit = PVP.PAIR_RATED_LIMIT,
		windowSeconds = PVP.PAIR_WINDOW_SECONDS,
		onStoreError = function(what: string)
			warn(`PvpService: the pair count store failed ({what}); counting in this server`)
		end,
	})
	matches = PvpMatches.new({
		PvpSession = PvpSession,
		settings = PVP,
		clock = os.clock,
		newSeed = function(): number
			return Random.new():NextInteger(1, 2 ^ 31 - 1)
		end,
	})
	tutorialRuns = PvpTutorialRuns.new({
		PvpSession = PvpSession,
		PvpTutorial = PvpTutorial,
		Rng = Rng,
		settings = PVP,
		gridSize = SIZE,
		clock = os.clock,
		newSeed = function(): number
			return Random.new():NextInteger(1, 2 ^ 31 - 1)
		end,
	})
end

function PvpService.start(_self: any)
	-- Clients can't tell a private server apart; the Ranked button follows this.
	ReplicatedStorage:SetAttribute("RankedOpen", rankedEnabled() and not isPrivateServer())
	RoomService.onRoomFormed(onRoomFormed)
	RoomService.onMemberLeft(onMemberLeft)
	RoomService.onRoomClosed(onRoomClosed)
	ArgService.onMemoryAccepted(PvpService.startMemory)

	Net.PvpPlace.OnServerEvent:Connect(
		function(player: Player, matchId: unknown, moveIndex: unknown, slot: unknown, x: unknown, y: unknown)
			if not enabled() then
				return
			elseif tutorialRuns:has(player) then
				tutorialPlace(player, matchId, moveIndex, slot, x, y)
			else
				PvpService.place(player, matchId, moveIndex, slot, x, y)
			end
		end
	)
	Net.PvpRotate.OnServerEvent:Connect(function(player: Player, matchId: unknown, moveIndex: unknown, slot: unknown)
		if not enabled() then
			return
		elseif tutorialRuns:has(player) then
			local outcome = tutorialRuns:rotate(player, matchId, moveIndex, slot)
			if outcome.kind == "resync" then
				fire(player, Net.PvpEvent, "state", wireTutorialState(player, outcome.state))
			end
			return
		end
		local outcome = matches:rotate(player, matchId, moveIndex, slot)
		if outcome.kind == "resync" then
			fire(player, Net.PvpEvent, "state", wireState(outcome.state, player))
		end
	end)
	Net.PvpRequestState.OnServerEvent:Connect(function(player: Player)
		if enabled() and tutorialRuns:has(player) then
			local tutorialState = tutorialRuns:state(player)
			if tutorialState then
				fire(player, Net.PvpEvent, "state", wireTutorialState(player, tutorialState))
			end
			return
		end
		local state = if enabled() then matches:state(player) else nil
		if state then
			fire(player, Net.PvpEvent, "state", wireState(state, player))
		end
	end)
	Net.PvpForfeit.OnServerEvent:Connect(function(player: Player, matchId: unknown)
		if tutorialRuns:has(player) then
			endTutorial(player) -- leaving the tutorial: not done, and nothing lost
			return
		end
		local info = if enabled() then matches:forfeit(player, matchId) else nil
		if info then
			sendEnd(info)
		end
	end)
	Net.PvpRematch.OnServerEvent:Connect(function(player: Player, matchId: unknown)
		if enabled() then
			rematch(player, matchId)
		end
	end)

	Net.PvpQueue.OnServerEvent:Connect(function(player: Player, join: unknown)
		if not enabled() or not queueLimiter:allow(player) or typeof(join) ~= "boolean" then
			return
		end
		if MatchmakingService.role() == "match" then
			-- A match server has no queue: Queue again goes back to a public server and queues there; leaving the
			-- wait for the opponent goes back too. Queue again while the match is still to start does nothing.
			if not join or MatchmakingService.hostedPhase() ~= "waiting" then
				PvpService.sendBack(player, if join then returnHint() else nil)
			end
			return
		end
		if join then
			if eligibility(player) then
				endTutorial(player) -- the queue replaces the tutorial, but a refusal leaves the player in it
			end
			joinQueue(player)
		else
			leaveQueue(player, "cancelled")
			sendQueueState(player)
		end
	end)
	Net.PvpPractice.OnServerEvent:Connect(function(player: Player)
		if enabled() and practiceLimiter:allow(player) then
			endTutorial(player)
			PvpService.practice(player)
		end
	end)
	Net.PvpTutorialStart.OnServerEvent:Connect(function(player: Player)
		if not tutorialLimiter:allow(player) then
			return
		end
		leaveQueue(player, "cancelled") -- "How PVP works" and the popup on Practice come from the queue screen
		local ok, refusal = PvpService.startTutorial(player)
		if not ok then
			fire(player, Net.PvpEvent, "tutorial", 0, { event = "refused", reason = refusal })
		end
	end)
	Net.PvpTutorialNext.OnServerEvent:Connect(function(player: Player, matchId: unknown)
		if enabled() and tutorialRuns:has(player) then
			tutorialRuns:advance(player, matchId) -- validates and rate limits
		end
	end)
	-- Skip inside the tutorial, or "Don't ask again" on the popup. Leaving it is PvpForfeit.
	Net.PvpTutorialSkip.OnServerEvent:Connect(function(player: Player, playing: unknown)
		if not tutorialSkipLimiter:allow(player) then
			return
		end
		local lesson = tutorialRuns:where(player)
		if playing ~= true then
			endTutorial(player)
		end
		local data = DataService.get(player)
		if data and PlayerData.markPvpTutorialDone(data) then
			-- `playing` only says whether to count it: somebody who ticks the box and plays the tutorial skips nothing.
			if playing ~= true then
				telemetry():pvpTutorialSkipped(player, lesson)
			end
			GameService.sendProfile(player)
		end
	end)
	Net.PvpHints.OnServerEvent:Connect(function(player: Player, on: unknown)
		local data = DataService.get(player)
		if typeof(on) == "boolean" and data and hintsLimiter:allow(player) and data.pvpHintsOff == on then
			data.pvpHintsOff = not on
			GameService.sendProfile(player)
		end
	end)
	-- A player is in one thing at a time: starting a solo run leaves the queue.
	Net.StartGame.OnServerEvent:Connect(function(player: Player)
		endTutorial(player)
		leaveQueue(player, "cancelled")
	end)

	-- Rank data is brought up to date when it loads (a match left pending counts as lost, a new season rolls over).
	local function onPlayerAdded(player: Player)
		local data = DataService.waitForData(player, DATA_WAIT_SECONDS)
		if data then
			prepareRank(data, player)
			awardTierBadges(player, data)
			GameService.sendProfile(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	-- Leaving during a match loses it; settled while the player's data is still here.
	DataService.beforeRelease(function(player: Player)
		local info = matches:remove(player)
		if info then
			sendEnd(info)
		end
		leaveQueue(player, "left")
		matchmaker:remove(player)
	end)
	-- A season's final top was read: players here who finished in it get their medal now.
	LeaderboardService.onFinalTop(function()
		for _, player in Players:GetPlayers() do
			local data = DataService.get(player)
			if data and awardFinalTop(player, data) then
				GameService.sendProfile(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local info = matches:remove(player) -- the room's own events may have ended the match already
		if info then
			sendEnd(info)
		end
		leaveQueue(player, "left")
		matchmaker:remove(player)
		tickets[player] = nil
		globalSince[player] = nil
		noGlobalUntil[player] = nil
		joinWhenLoaded[player] = nil
		sentBack[player] = nil
		queueLimiter:forget(player)
		practiceLimiter:forget(player)
		tutorialRuns:remove(player)
		tutorialSessionOf[player] = nil
		tutorialLessonLogged[player] = nil
		tutorialLimiter:forget(player)
		tutorialSkipLimiter:forget(player)
		hintsLimiter:forget(player)
	end)
	task.spawn(function()
		while true do
			task.wait(PVP.QUEUE.TICK_SECONDS)
			matchQueue()
			pairLimits:sweep()
		end
	end)
	-- A planned shutdown cancels the matches still going: nobody wins or loses.
	-- A planned shutdown voids matches in progress: settled while the players' data is still here, so nobody's
	-- pending match counts as a loss when they next join.
	DataService.beforeShutdown(function()
		for _, info in matches:cancelAll() do
			sendEnd(info)
		end
	end)

	local nextResend = 0
	while true do
		task.wait(SWEEP_SECONDS)
		for _, info in matches:sweep() do
			sendEnd(info)
		end
		for _, event in tutorialRuns:tick() do
			onTutorialEvent(event)
		end
		local now = os.clock()
		if now >= nextResend then
			nextResend = now + PVP.OPPONENT_BOARD_RESEND_SECONDS
			for _, player in Players:GetPlayers() do
				if tutorialRuns:has(player) then
					sendTutorialBoard(player)
				else
					sendBoard(player)
				end
			end
			for bot in bots do
				sendBoard(bot)
			end
		end
	end
end

-- Edges of the piece that touch a wall or a filled cell; higher means a tidier fit.
local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function contact(board: Board.Board, piece: any, x: number, y: number): number
	local own = {}
	for _, cell in piece.cells do
		own[(y + cell.y) * SIZE + x + cell.x] = true
	end
	local count = 0
	for _, cell in piece.cells do
		for _, offset in NEIGHBOURS do
			local nx, ny = x + cell.x + offset[1], y + cell.y + offset[2]
			local wall = nx < 0 or ny < 0 or nx >= SIZE or ny >= SIZE
			if wall or (not own[ny * SIZE + nx] and Board.get(board, nx, ny) ~= 0) then
				count += 1
			end
		end
	end
	return count
end

-- The bot's move: the one completing the most lines, then the tidiest fit.
local function botMove(session: any): { number }?
	local best: { number }? = nil
	local bestValue = -1
	local board = session.game.board
	for slot, piece in session.game.tray do
		if piece then
			for y = 0, SIZE - piece.height do
				for x = 0, SIZE - piece.width do
					if Board.canPlace(board, piece, x, y) then
						local lines = Board.previewLines(board, piece, x, y)
						local value = (#lines.rows + #lines.cols) * 100 + contact(board, piece, x, y)
						if value > bestValue then
							best, bestValue = { slot, x, y }, value
						end
					end
				end
			end
		end
	end
	return best
end

local function playBot(bot: any, state: Bot)
	while bots[bot] == state do
		task.wait(1 / state.rate)
		if state.afk or bots[bot] ~= state then
			continue
		end
		local summary = matches:summary(bot)
		if not summary then
			continue
		end
		if summary.ended then
			if summary.kind == "ranked" then
				RoomService.leave(bot) -- no rematch in ranked: the bot's work is done
				bots[bot] = nil
				break
			end
			rematch(bot, summary.matchId) -- the bot is always up for another match
			continue
		end
		local session = matches:sessionOf(bot)
		local now = os.clock()
		if session and session:canAct(now) and not session.game.awaitingSet and not session.game.isOver then
			local move = botMove(session)
			if move then
				PvpService.place(bot, summary.matchId, session.game.moveCount, move[1], move[2], move[3])
			end
		end
	end
end

local function newBot(rate: number?, points: number?): (any, Bot)
	botCount += 1
	local bot =
		{ UserId = BOT_FIRST_USER_ID - botCount, Name = "PvpBot", DisplayName = PvpTutorial.BLOCKY_NAME, IsBot = true }
	local state: Bot = { rate = math.max(0.2, rate or BOT_RATE), afk = false, rating = points or PVP.RATING.START }
	bots[bot] = state
	return bot, state
end

-- The ARG's ■■■ (PHASE10 M45, ARG_LORE 4.2) ------------------------------------------------------------------
-- A practice match against a bot that never plays: it builds The Forgotten on its own board, one piece at a time
-- (painted, no move), then waits. Since it never places a piece, no garbage goes either way and the player's lines
-- can't break its house. Once the house stands, every set the player is dealt holds the floor; ArgService decides
-- what each floor means, and the floor in its place ends the match. Kind "bot": nothing of it is ranked.

local MEMORY_PIECE_SECONDS = 1.5

local function playMemory(bot: any, state: Bot, player: Player)
	local house = ArgService.memoryHouse()
	local built = 0
	while bots[bot] == state do
		task.wait(MEMORY_PIECE_SECONDS)
		local summary = matches:summary(bot)
		if summary and summary.ended then
			RoomService.leave(bot) -- no rematch: its work is done
			break
		end
		local session = matches:sessionOf(bot)
		if summary and built < #house and session and session:canAct(os.clock()) then
			built += 1
			local placed = house[built]
			matches:paint(bot, placed.cells, Pieces.BY_ID[placed.id].color)
			sendBoard(bot)
			local theirs = matches:sessionOf(player)
			if built == #house and theirs then
				theirs.forced = Pieces.BY_ID[ArgService.memoryFloor().id]
				ArgService.memoryFloorDealt(player)
			end
		end
	end
	bots[bot] = nil
	if memoryOpponent[player] == bot then
		memoryOpponent[player] = nil
	end
	ArgService.memoryEnded(player, false) -- nothing if the floor already ended it
end

--- Starts the player's match against ■■■ (they accepted its invitation; ArgService checked it). False when no room
--- could be made, e.g. before the tutorial is done.
function PvpService.startMemory(player: Player): boolean
	leaveQueue(player, "bot")
	RoomService.leave(player)
	local bot, state = newBot(BOT_RATE)
	bot.Name, bot.DisplayName = "MemoryBot", ArgService.memoryName()
	memoryOpponent[player] = bot -- before pairing: the match's first state already says it is ■■■
	if not RoomService.pairWithBot(player, bot, "pvp") then
		bots[bot] = nil
		memoryOpponent[player] = nil
		return false
	end
	task.spawn(playMemory, bot, state, player)
	return true
end

--- Practice against the bot (the queue screen offers it when nobody else is there): the player leaves the queue and
--- whatever room they are in, and plays an unranked match against a bot that plays on the server.
function PvpService.practice(player: Player): boolean
	leaveQueue(player, "bot")
	RoomService.leave(player)
	local bot, state = newBot(BOT_RATE)
	if not RoomService.pairWithBot(player, bot, "pvp") then
		bots[bot] = nil
		sendQueueState(player)
		return false
	end
	task.spawn(playBot, bot, state)
	return true
end

-- For the Studio debug bridge. Pairs the player with a practice bot that places the greedy move `rate` times a
-- second, or changes the one they have: "afk" stops it moving, "back" lets it move again, "leave" takes it out of the
-- room (the player wins). "queue" puts a bot with `rate` rank points (default 1000) in the ranked queue instead, so a
-- ranked match can be played alone (only in Studio does a bot's match count). Returns a line saying what happened.
function PvpService.bot(player: Player, action: string, rate: number?): string
	if not IS_STUDIO then
		return "practice bots are for Studio only"
	end
	if action == "queue" then
		for other in bots do
			if matchmaker:isQueued(other) then
				return "a bot is already waiting in the queue" -- two bots would only play each other
			end
		end
		local bot, state = newBot(BOT_RATE, rate)
		matchmaker:enqueue(bot, state.rating)
		task.spawn(playBot, bot, state)
		return `a bot with {state.rating} points is in the queue ({matchmaker:count()} queued)`
	end
	local room = RoomService.roomOf(player)
	local partner: any = nil
	if room then
		for _, member in room.players do
			if bots[member] then
				partner = member
			end
		end
	end
	if action == "afk" or action == "back" or action == "leave" then
		if not partner then
			return "no practice bot in the player's room"
		elseif action == "leave" then
			RoomService.leave(partner)
			return "the bot left"
		end
		(bots[partner] :: Bot).afk = action == "afk"
		return `the bot is {if action == "afk" then "idle" else "playing"}`
	end

	if partner then
		RoomService.leave(partner)
	end
	RoomService.leave(player)
	local bot, state = newBot(rate)
	if not RoomService.pairWithBot(player, bot, "pvp") then
		bots[bot] = nil
		return "could not make a room: the player must have finished the tutorial"
	end
	task.spawn(playBot, bot, state)
	return `playing a practice match against the bot ({state.rate} moves a second)`
end

-- For the Studio debug bridge: "garbage <n>" puts n garbage lines in the player's queue, "cornered" leaves them one
-- move from being stuck (see PvpMatches.corner), "end" ends the match as if the clock had run out; "tutorial <n>"
-- starts the PVP tutorial at lesson n (default 1), "lesson <n>" jumps to lesson n of the one going, "tutorialend" ends
-- its match lesson now; anything else describes the player's match or tutorial.
function PvpService.debug(player: Player, command: string?, value: number?): string
	if not IS_STUDIO then
		return "PVP debug commands are for Studio only"
	end
	if command == "tutorial" then
		local ok, refusal = PvpService.startTutorial(player, value)
		return if ok then `the PVP tutorial started at lesson {value or 1}` else `refused: {refusal}`
	elseif command == "lesson" then
		local state = tutorialRuns:jump(player, math.floor(value or 1))
		if not state then
			return "no PVP tutorial going, or no such lesson"
		end
		logLesson(player, state.tutorial.lesson)
		fire(player, Net.PvpEvent, "start", wireTutorialState(player, state))
		sendTutorialBoard(player)
		return `jumped to lesson {state.tutorial.lesson}`
	elseif command == "tutorialend" then
		local info = tutorialRuns:finishNow(player)
		if not info then
			return "not in the PVP tutorial's match lesson"
		end
		onTutorialEvent({ kind = "end", key = player, info = info })
		return `ended: {table.concat(info.results, "/")} {table.concat(info.scores, "-")}`
	elseif tutorialRuns:has(player) and command == nil then
		local state = tutorialRuns:peek(player) :: PvpTutorialRuns.State
		local you = tutorialRuns:sessionOf(player)
		local blocky = tutorialRuns:board(player) :: PvpTutorialRuns.BoardView
		local tray = {}
		for slot, piece in you.game.tray do
			tray[slot] = if piece then piece.id else "-"
		end
		return `tutorial lesson={state.tutorial.lesson}/{state.tutorial.total} swapping={state.tutorial.swapping} match={state.matchId} score={you.game.score} combo={you.game.combo.combo} moves={you.game.moveCount} pending={table.concat(
			you.pending,
			","
		)} tray={table.concat(tray, ",")} lockedFor={math.max(0, you.lockedUntil - os.clock())} endsIn={math.max(
			0,
			state.endAt - os.clock()
		)} blocky={blocky.score}/{blocky.pending} ended={state.ended ~= nil} runs={tutorialRuns:count()}`
	elseif command == "garbage" then
		local pending = matches:addGarbage(player, math.clamp(math.floor(value or 1), 1, PVP.GARBAGE_QUEUE_MAX))
		if not pending then
			return "no match going"
		end
		local summary = matches:summary(player) :: PvpMatches.Summary
		fire(player, Net.PvpEvent, "incoming", summary.matchId, pending)
		sendBoard(player)
		return `garbage waiting: {table.concat(pending, ",")} (1 bottom, 2 left, 3 right)`
	elseif command == "cornered" then
		local state = matches:corner(player, Pieces)
		if not state then
			return "no match going"
		end
		fire(player, Net.PvpEvent, "state", wireState(state, player))
		sendBoard(player)
		return "cornered: place the Dot (slot 1) on a corner and nothing else fits"
	elseif command == "season" then
		-- Moves the season clock on `value` months and rolls the player's data over, as a new month would.
		if not PVP.SEASONS_ENABLED then
			return "seasons are off (Config.PVP.SEASONS_ENABLED)"
		end
		seasonShift = math.max(0, seasonShift + math.floor(value or 1))
		local data = DataService.get(player)
		if data then
			prepareRank(data, player)
			GameService.sendProfile(player)
		end
		local pvp = data and data.pvp
		return `season now {seasonNow()}: rating={pvp and pvp.rating} last={pvp and pvp.lastSeason and pvp.lastSeason.id} medals={pvp and HttpService:JSONEncode(
			pvp.medals
		)}`
	elseif command == "end" then
		local info = matches:finishNow(player)
		if not info then
			return "no match going"
		end
		sendEnd(info)
		return `ended: {table.concat(info.results or {}, "/")} {table.concat(info.scores, "-")}`
	end
	local summary = matches:summary(player)
	if not summary then
		return `no match for {player.Name}`
	end
	local session = matches:sessionOf(player)
	return `match={summary.matchId} kind={summary.kind} seat={summary.seat} score={summary.score} moves={summary.moves} sent={summary.sent} blocked={summary.blocked} taken={summary.taken} stuck={summary.stuck} ended={summary.ended} pending={table.concat(
		session.pending,
		","
	)} set={session.setIndex} lockedFor={math.max(0, session.lockedUntil - os.clock())} endsIn={math.max(
		0,
		session.endAt - os.clock()
	)}`
end

return PvpService
