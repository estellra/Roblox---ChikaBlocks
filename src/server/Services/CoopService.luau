--!strict
-- Runs the Co-op games. Rooms (RoomService) say who is playing with whom; CoopRuns holds each room's run and
-- decides every move; this service wires them to the remotes and to the room's life: a run starts when a room is
-- formed (the players' solo runs end), a player who leaves the room leaves the run (the partner carries on with
-- every piece), and the run is forgotten when the room closes. Each move earns the players EXP and raises their
-- Co-op best (CoopProgress); a finished run pays out what it earned, counts as a game played and writes its score
-- to the pair's row on the Co-op board (LeaderboardService); how it all went is logged (GameService).
--
-- The Co-op tutorial (see CoopTutorial) is a run with a practice partner called Blocky that plays on the server:
-- startTutorial() makes a room of the two without an invitation, so it stays out of the invitation funnel, and
-- nothing of the run counts for EXP, records or the Co-op board. Completing it grants EXP once.
--
-- For the Studio debug bridge it can also pair a player with a practice partner that plays on the server (see
-- bot()), so one Studio window is enough to play a whole Co-op game.
--
-- A player can turn their pieces (Net.CoopRotate): the first turn of a piece costs their run's free rotation, then
-- one they bought (from their saved data, spent here before anything else can use it). Revives are paid for in
-- PurchaseService, which asks for the revive through revive() below; either player may pay, and it revives the run
-- for both.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArgConfig = require("../ArgConfig")
local ArgService = require("./ArgService")
local Config = require(ReplicatedStorage.Shared.Config)
local CoopProgress = require("../CoopProgress")
local CoopRuns = require("../CoopRuns")
local CoopSession = require(ReplicatedStorage.Shared.CoopSession)
local CoopTutorial = require(ReplicatedStorage.Shared.CoopTutorial)
local DataService = require("./DataService")
local GameService = require("./GameService")
local LeaderboardService = require("./LeaderboardService")
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require("../PlayerData")
local Progression = require(ReplicatedStorage.Shared.Progression)
local RateLimiter = require("../Util/RateLimiter")
local Rng = require(ReplicatedStorage.Shared.Rng)
local RewardService = require("./RewardService")
local RoomService = require("./RoomService")
local Rooms = require("../Rooms")

local IS_STUDIO = RunService:IsStudio()
local BOT_FIRST_USER_ID = -7001
local PAIR_FLUSH_GAP_SECONDS = 20 -- the pair's row on the Co-op board is written at most this often after a run
local PRACTICE_RATE = 1 -- how often the practice partner of practice() may move, a second
local TUTORIAL_TICK_SECONDS = 0.2 -- how often the tutorial's partner looks at the board
local TUTORIAL_AIM_SECONDS = 0.5 -- it holds a piece over its cell this long before letting go, like a person

type Bot = { rate: number, afk: boolean, nextMoveId: number, tutorial: boolean? }

local CoopService = {}

local runs: CoopRuns.CoopRuns
local bots: { [any]: Bot } = {}
local botCount = 0
local progressOf: { [any]: CoopProgress.Progress } = {} -- each player's progress through the run they are in
local inviteOf: { [number]: number } = {} -- the invitation that made each room, for the funnel
local tutorialSessionOf: { [any]: string } = {} -- each player's tutorial, for its funnel
local tutorialLimiter = RateLimiter.new(1, 2, os.clock)
local skipLimiter = RateLimiter.new(2, 2, os.clock)
local gameOverListeners: { (player: Player, runId: number) -> () } = {}

local function isPlayer(who: any): boolean
	return typeof(who) == "Instance"
end

-- Sends to a real player who is still in the server; the practice partner hears nothing.
local function fire(who: any, remote: RemoteEvent | UnreliableRemoteEvent, ...: any)
	if isPlayer(who) and (who :: Player).Parent == Players then
		remote:FireClient(who :: Player, ...)
	end
end

-- A state as the client wants it: the moment the take over button opens is in server time.
local function wireState(state: CoopRuns.State): any
	local at: number? = nil
	if state.takeOverIn then
		at = workspace:GetServerTimeNow() + state.takeOverIn
	end
	local userIds = {}
	for seat, member in state.players do
		userIds[seat] = (member :: Player).UserId
	end
	return {
		runId = state.runId,
		seq = state.seq,
		seat = state.seat,
		userIds = userIds,
		session = state.session,
		takeOverAt = at,
		tutorial = state.tutorial,
	}
end

local function sendStates(players: { any }, states: { CoopRuns.State }, reason: string)
	for seat, player in players do
		fire(player, Net.CoopState, wireState(states[seat]), reason)
	end
end

-- The player's saved data, or nil for the practice partner and for a player whose data isn't loaded.
local function dataOf(member: any): any
	if isPlayer(member) then
		return DataService.get(member :: Player)
	end
	return nil
end

-- A run begins (or begins again) for these players: each starts counting what it earns them.
local function beginRun(players: { any }, roomId: number)
	for _, member in players do
		local data = dataOf(member)
		if data then
			progressOf[member] = CoopProgress.start(data)
		end
	end
	local invite = inviteOf[roomId]
	if invite then
		GameService.logCoopInvite(players[1], invite, 3) -- RunStarted
	end
end

-- A move was accepted: every player still in the run earns EXP for the team's score and may raise their Co-op best
-- with the score that counts.
local function creditMove(players: { any }, present: { boolean }, teamScore: number, countedScore: number)
	for seat, member in players do
		local data = if present[seat] then dataOf(member) else nil
		if data then
			local progress = progressOf[member]
			if not progress then
				progress = CoopProgress.start(data)
				progressOf[member] = progress
			end
			local gained = CoopProgress.credit(Progression, progress, data, teamScore, countedScore)
			if gained > 0 then
				LeaderboardService.recordRun(data, 0, gained) -- the weekly EXP; the score is not a solo score
			end
			for _, milestone in RewardService.sync(member :: Player, data) do
				table.insert(progress.titles, milestone.title)
			end
		end
	end
end

-- The pair's counted score goes to the Co-op board's row for them (written by LeaderboardService). A pair with the
-- practice partner has no row: the board is for two people.
local function recordPair(players: { any }, countedScore: number, writeNow: boolean)
	local first, second = players[1], players[2]
	if first and second and isPlayer(first) and isPlayer(second) then
		LeaderboardService.recordCoop((first :: Player).UserId, (second :: Player).UserId, countedScore, writeNow)
	end
end

-- The team has no moves left: the players still in the run are paid what it earned (what it has earned so far, if
-- it was revived and ended again), it counts as a game played once, and the pair's score is written. `first` is
-- the first time this run ends: only then is it logged, and only then does it close the "run finished" funnel step.
-- Then the players still in the run are offered a revive (PurchaseService listens).
local function finishRun(summary: CoopRuns.Summary, players: { any }, first: boolean)
	local both = summary.present[1] and summary.present[2]
	for seat, member in players do
		if summary.present[seat] and isPlayer(member) then
			local data = dataOf(member)
			local progress = progressOf[member]
			if data and progress then
				if summary.moves > 0 then
					CoopProgress.countGame(progress, data) -- once per run: the progress remembers it did
				end
				Net.CoopRewards:FireClient(member :: Player, summary.runId, CoopProgress.rewards(progress, data))
				GameService.sendProfile(member :: Player)
				LeaderboardService.flush(member :: Player, data, PAIR_FLUSH_GAP_SECONDS)
			end
			if first then
				GameService.logCoopRunEnded(member :: Player, summary, if both then "gameover" else "partner_left")
			end
		end
	end
	recordPair(players, summary.countedScore, true)
	local invite = inviteOf[summary.roomId]
	if invite and first then
		GameService.logCoopInvite(players[1], invite, 4) -- RunFinished
	end
	for seat, member in players do
		if summary.present[seat] and isPlayer(member) then
			for _, listener in gameOverListeners do
				task.spawn(listener, member :: Player, summary.runId)
			end
		end
	end
end

-- A player is out of the run (they left, or the partner put them out). The score that counts is fixed from now on,
-- so for both players the run counts as a game played, and the pair's score is written.
local function departed(
	leaver: any,
	stayer: any?,
	players: { any },
	summary: CoopRuns.Summary,
	how: "left" | "takeover"
)
	if isPlayer(leaver) then
		local data = dataOf(leaver)
		local progress = progressOf[leaver]
		if data and progress and summary.moves > 0 then
			CoopProgress.countGame(progress, data)
		end
		GameService.logCoopRunEnded(leaver :: Player, summary, how)
		if data then
			LeaderboardService.flush(leaver :: Player, data, PAIR_FLUSH_GAP_SECONDS)
		end
	end
	progressOf[leaver] = nil
	-- A Co-op game played also means the tutorial isn't offered again, which the profile says.
	if isPlayer(leaver) and (leaver :: Player).Parent == Players then
		GameService.sendProfile(leaver :: Player)
	end
	if stayer then
		local data = dataOf(stayer)
		local progress = progressOf[stayer]
		if data and progress and summary.moves > 0 then
			CoopProgress.countGame(progress, data)
			if isPlayer(stayer) then
				GameService.sendProfile(stayer :: Player)
			end
		end
	end
	recordPair(players, summary.countedScore, true)
end

-- The tutorial is complete: it counts as done, and the first time it grants its EXP. Level EXP only: it isn't score,
-- so the weekly boards don't count it. The client hears what it earned as after a Co-op game (CoopRewards).
local function completeTutorial(player: Player, runId: number)
	local data = dataOf(player)
	if not data then
		return
	end
	local progress = CoopProgress.start(data)
	PlayerData.markCoopTutorialDone(data)
	if PlayerData.claimCoopTutorialReward(data) then
		progress.expGranted = Config.COOP.TUTORIAL_REWARD_EXP
		Progression.addExp(data, progress.expGranted)
	end
	for _, milestone in RewardService.sync(player, data) do
		table.insert(progress.titles, milestone.title)
	end
	Net.CoopRewards:FireClient(player, runId, CoopProgress.rewards(progress, data))
	GameService.sendProfile(player)
	RoomService.refresh(player) -- the level may have gone up
end

-- A move of the tutorial changed its lesson: tells the player (after the move, on the same remote, so it arrives in
-- order), logs the funnel and rewards a completion.
local function tutorialStepped(players: { any }, step: CoopRuns.TutorialStep)
	for seat, member in players do
		fire(member, Net.CoopEvent, "lesson", wireState(step.states[seat]))
	end
	local player = players[CoopTutorial.PLAYER_SEAT]
	if not isPlayer(player) then
		return
	end
	local session = tutorialSessionOf[player]
	if step.event == "next" and session then
		GameService.getTelemetry():coopTutorialStep(player, session, step.lesson)
	elseif step.event == "done" then
		if session then
			GameService.getTelemetry():coopTutorialStep(player, session, #CoopTutorial.LESSONS + 1)
		end
		completeTutorial(player, step.states[1].runId)
	end
end

-- Applies a move from `player` (a client, or the practice partner) and tells the clients what happened.
function CoopService.place(player: any, runId: unknown, moveId: unknown, slot: unknown, x: unknown, y: unknown)
	local outcome = runs:place(player, runId, moveId, slot, x, y)
	if outcome.kind == "accepted" then
		local roomId = runs:roomOf(player)
		if roomId and runs:setEcho(roomId, false) then
			ArgService.thirdEvent(outcome.players, { done = true }) -- a move ends the Third Player
		end
		local move = outcome.move
		local now = workspace:GetServerTimeNow()
		for seat, member in outcome.players do
			local wait = outcome.takeOverIn[seat]
			fire(
				member,
				Net.CoopEvent,
				"move",
				move.runId,
				move.seq,
				move.seat,
				move.moveId,
				move.slot,
				move.x,
				move.y,
				move.score,
				move.set,
				move.isOver,
				if wait then now + wait else nil
			)
		end
		if outcome.tutorialRun then
			-- Nothing of a tutorial counts: no EXP, records, board or Co-op analytics.
			if outcome.step then
				tutorialStepped(outcome.players, outcome.step)
			end
			return
		end
		creditMove(outcome.players, outcome.present, move.score, outcome.countedScore)
		recordPair(outcome.players, outcome.countedScore, false) -- written within a minute, or at the end
		-- Every time the team runs out of moves, not just the first: a revived run ends again with more to pay out.
		if move.isOver then
			local summary = runs:summary(player)
			if summary then
				finishRun(summary, outcome.players, outcome.endsRun)
			end
		end
	elseif outcome.kind == "rejected" then
		fire(player, Net.CoopReject, outcome.runId, outcome.moveId)
		if not outcome.tutorialRun then
			GameService.logCoopConflict(player)
		end
	end
end

-- Turns a piece for `player` (a client, or the practice partner) and tells the players still in the run. A turn paid
-- for with a bought rotation spends it from the player's data right here, before anything can use it twice, and
-- sends the new count. A turn that does not work goes back to the sender, with their profile, since the client
-- may have been wrong about how many rotations it had.
function CoopService.rotate(player: any, runId: unknown, moveId: unknown, slot: unknown)
	local data = dataOf(player)
	local outcome = runs:rotate(player, runId, moveId, slot, if data then data.rotations else 0)
	if outcome.kind == "accepted" then
		local turn = outcome.turn
		if turn.charged == "paid" and data then
			PlayerData.useRotation(data) -- the turn was only paid because data.rotations was above zero
		end
		for seat, member in outcome.players do
			if outcome.present[seat] then
				fire(
					member,
					Net.CoopEvent,
					"turn",
					turn.runId,
					turn.seq,
					turn.seat,
					turn.moveId,
					turn.slot,
					turn.charged
				)
			end
		end
		if turn.charged and isPlayer(player) then
			GameService.logCoopRotationUsed(player :: Player, turn.charged)
			if turn.charged == "paid" then
				GameService.sendProfile(player :: Player)
			end
		end
	elseif outcome.kind == "rejected" then
		fire(player, Net.CoopReject, outcome.runId, outcome.moveId)
		if isPlayer(player) then
			GameService.sendProfile(player :: Player)
		end
	end
end

-- Revives the finished run for both players, on behalf of `player`, who has paid (or used a revive they bought
-- earlier). Tells the players still in the run. False when it can't be revived (nothing has been spent yet): the run
-- isn't over, is not this player's, or the partner revived it first.
function CoopService.revive(player: Player, runId: number): boolean
	local before = runs:summary(player)
	local outcome = runs:revive(player, runId)
	if not before or not outcome then
		return false
	end
	for seat, member in outcome.players do
		if outcome.present[seat] then
			fire(member, Net.CoopState, wireState(outcome.states[seat]), "revive")
		end
	end
	GameService.logCoopRevive(player, `c{before.runId}.{before.revives}`, 4)
	return true
end

-- The player's Co-op run in a few numbers, or nil when they are not in one (for PurchaseService). A tutorial run
-- sells nothing, so it doesn't count.
function CoopService.summaryOf(player: Player): CoopRuns.Summary?
	local summary = runs:summary(player)
	return if summary and not summary.tutorial then summary else nil
end

-- Called with a player and the run's id every time a Co-op run ends in game over, for each player still in it
-- (again after each revive).
function CoopService.onGameOver(callback: (player: Player, runId: number) -> ())
	table.insert(gameOverListeners, callback)
end

-- "Play again": both players have to ask.
local function rematch(player: any)
	local outcome = runs:rematch(player)
	if outcome.kind == "waiting" then
		for _, member in outcome.players do
			fire(member, Net.CoopRematchVotes, outcome.votes)
		end
	elseif outcome.kind == "restarted" then
		sendStates(outcome.players, outcome.states, "start")
		local summary = runs:summary(outcome.players[1])
		beginRun(outcome.players, if summary then summary.roomId else 0)
		for _, member in outcome.players do
			fire(member, Net.CoopRematchVotes, { false, false })
		end
	end
end

-- The room startTutorial() made: the player's tutorial begins.
local function beginTutorial(room: Rooms.Room)
	local player = room.players[CoopTutorial.PLAYER_SEAT]
	GameService.abandonRun(player :: Player)
	local states = runs:startTutorial({ id = room.id, players = room.players, present = room.present })
	if not states then
		return
	end
	local session = tostring(states[1].runId)
	tutorialSessionOf[player] = session
	sendStates(room.players, states, "start")
	GameService.getTelemetry():coopTutorialStep(player, session, 1)
end

local function onRoomFormed(room: Rooms.Room, inviteId: number?)
	if room.mode ~= "coop" then
		return
	end
	if inviteId == nil then
		-- No invitation: only the tutorial and practice() make a Co-op room that way.
		local partner = bots[room.players[CoopTutorial.PARTNER_SEAT]]
		if not partner then
			return
		elseif partner.tutorial then
			beginTutorial(room)
			return
		end
	else
		inviteOf[room.id] = inviteId
	end
	for _, member in room.players do
		if isPlayer(member) then
			GameService.abandonRun(member :: Player) -- one thing at a time: the solo run is over
		end
	end
	local states = runs:start({ id = room.id, players = room.players, present = room.present })
	if states then
		sendStates(room.players, states, "start")
		beginRun(room.players, room.id)
	end
end

local function onMemberLeft(room: Rooms.Room, player: Player, _seat: number, how: RoomService.LeftHow)
	local outcome = runs:leave(player)
	-- Leaving a tutorial ends nothing worth recording.
	if outcome and not outcome.summary.tutorial then
		if outcome.stayer and outcome.state then
			-- The stayer is asked whether to play on: "left" the room, or "lost" (Roblox took them off the server).
			fire(outcome.stayer, Net.CoopState, wireState(outcome.state), if how == "server" then "lost" else "left")
		end
		departed(player, outcome.stayer, room.players, outcome.summary, "left")
	end
	-- A practice partner has nothing to do alone: it leaves when the player does.
	for seat, member in room.players do
		if bots[member] and room.present[seat] and member ~= player then
			RoomService.leave(member)
		end
	end
	bots[player :: any] = nil
end

local function onRoomClosed(room: Rooms.Room)
	runs:close(room.id)
	inviteOf[room.id] = nil
	for _, member in room.players do
		bots[member] = nil
		progressOf[member] = nil
		tutorialSessionOf[member] = nil
	end
end

function CoopService.init(_self: any)
	runs = CoopRuns.new({
		CoopSession = CoopSession,
		Rng = Rng,
		clock = os.clock,
		newSeed = function(): number
			return Random.new():NextInteger(1, 2 ^ 31 - 1)
		end,
		afkSeconds = Config.COOP.AFK_SECONDS,
		CoopTutorial = CoopTutorial,
	})
end

-- The ARG's Third Player (PHASE10 M45, ARG_LORE 4.5): nobody in the run has moved for a while and one of its players
-- may see it, so the Echo "places" The Forgotten piece by piece as faded pieces on both screens (never on the board:
-- no score, no seq), and both players find it. A move ends it; so does a new run (isEchoing turns false).
local function playThird(roomId: number, players: { any })
	if not runs:setEcho(roomId, true) then
		return
	end
	if not ArgService.thirdMay(players) then
		runs:setEcho(roomId, false) -- not this time: wait for the next stillness
		return
	end
	ArgService.thirdFound(players)
	local started = os.clock()
	for _, step in ArgService.thirdSteps() do
		task.wait(math.max(0, started + step.at - os.clock()))
		if not runs:isEchoing(roomId) then
			return
		end
		ArgService.thirdEvent(players, { piece = step.piece, text = step.text, toast = step.toast })
	end
	task.wait(4) -- the last line fades
	if runs:setEcho(roomId, false) then
		ArgService.thirdEvent(players, { done = true })
	end
end

function CoopService.start(_self: any)
	task.spawn(function()
		local seconds = ArgConfig.EGGS.third_player.idleSeconds
		while true do
			task.wait(1)
			for _, still in runs:stillRuns(seconds) do
				task.spawn(playThird, still.roomId, still.players)
			end
		end
	end)
	RoomService.onRoomFormed(onRoomFormed)
	RoomService.onMemberLeft(onMemberLeft)
	RoomService.onRoomClosed(onRoomClosed)

	Net.CoopPlace.OnServerEvent:Connect(
		function(player: Player, runId: unknown, moveId: unknown, slot: unknown, x: unknown, y: unknown)
			CoopService.place(player, runId, moveId, slot, x, y)
		end
	)

	Net.CoopRotate.OnServerEvent:Connect(function(player: Player, runId: unknown, moveId: unknown, slot: unknown)
		CoopService.rotate(player, runId, moveId, slot)
	end)

	Net.CoopRequestState.OnServerEvent:Connect(function(player: Player)
		local state = runs:state(player)
		if state then
			fire(player, Net.CoopState, wireState(state), "resync")
			if state.session.game.isOver then
				for _, listener in gameOverListeners do
					task.spawn(listener, player, state.runId) -- the client may have missed the revive offer
				end
			end
		end
	end)

	Net.CoopTakeOver.OnServerEvent:Connect(function(player: Player, runId: unknown)
		local outcome = runs:takeOver(player, runId)
		if outcome.kind == "tookOver" then
			fire(player, Net.CoopState, wireState(outcome.state), "takeover")
			departed(outcome.evicted, player, { player, outcome.evicted }, outcome.summary, "takeover")
			RoomService.leave(outcome.evicted) -- the idle partner goes back to the menu
		end
	end)

	Net.CoopRematch.OnServerEvent:Connect(rematch)

	Net.CoopTutorialStart.OnServerEvent:Connect(function(player: Player)
		if tutorialLimiter:allow(player) then
			CoopService.startTutorial(player)
		end
	end)

	-- No arguments: who plays with Blocky, and whether they may, is all the server's.
	Net.CoopPractice.OnServerEvent:Connect(function(player: Player)
		if tutorialLimiter:allow(player) then
			CoopService.practice(player)
		end
	end)

	-- Skip inside the tutorial, or "Don't ask again" on the popup. Leaving the room is the client's CoopLeave.
	Net.CoopTutorialSkip.OnServerEvent:Connect(function(player: Player, playing: unknown)
		if not skipLimiter:allow(player) then
			return
		end
		local data = DataService.get(player)
		if data and PlayerData.markCoopTutorialDone(data) then
			-- `playing` only says whether to count it: somebody who ticks the box and plays the tutorial skips nothing.
			if playing ~= true then
				local summary = runs:summary(player)
				local tutorial = if summary then summary.tutorial else nil
				GameService.getTelemetry():coopTutorialSkipped(player, if tutorial then tutorial.lesson else nil)
			end
			GameService.sendProfile(player)
		end
	end)

	-- Where the player is aiming a piece, for the partner to see. Checked and rate limited in CoopRuns.
	Net.CoopHover.OnServerEvent:Connect(function(player: Player, slot: unknown, x: unknown, y: unknown)
		local outcome = runs:hover(player, slot, x, y)
		if outcome then
			fire(outcome.to, Net.CoopPartnerHover, outcome.slot, outcome.x, outcome.y)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		-- Out of the room first, so onMemberLeft hands their pieces to the partner and stops the score counting;
		-- RoomService's own PlayerRemoving may not have run yet.
		RoomService.forget(player)
		runs:remove(player)
		progressOf[player] = nil
		tutorialSessionOf[player] = nil
		tutorialLimiter:forget(player)
		skipLimiter:forget(player)
	end)
end

-- A practice partner outside the tutorial: answers the player's pieces with its best move (CoopTutorial's free
-- play), every 1 / rate seconds at most, and plays again when the game is over.
local function playBot(bot: any, state: Bot)
	while bots[bot] == state do
		task.wait(1 / state.rate)
		if state.afk or bots[bot] ~= state then
			continue
		end
		local view = runs:peek(bot)
		if view and view.coop.session.isOver then
			rematch(bot) -- a practice partner is always up for another game
		elseif view then
			local move = CoopTutorial.freePlayMove(view.coop, view.seat)
			if move then
				-- Like a person, it holds the piece over the cell for a moment before letting go.
				local aim = runs:hover(bot, move.slot, move.x, move.y)
				if aim then
					fire(aim.to, Net.CoopPartnerHover, aim.slot, aim.x, aim.y)
					task.wait(math.min(0.5, 0.4 / state.rate))
				end
				view = runs:peek(bot) -- the board may have changed under it meanwhile
				local still = if view then CoopTutorial.freePlayMove(view.coop, view.seat) else nil
				if view and still and bots[bot] == state and not state.afk then
					state.nextMoveId += 1
					CoopService.place(bot, view.runId, state.nextMoveId, still.slot, still.x, still.y)
				end
			end
		end
	end
end

-- The tutorial's partner: plays its moves when CoopTutorial says so, until its room is gone.
local function playTutorialPartner(bot: any, state: Bot)
	while bots[bot] == state do
		task.wait(TUTORIAL_TICK_SECONDS)
		local move = runs:partnerMove(bot)
		if not move or bots[bot] ~= state then
			continue
		end
		-- Like a person, it holds the piece over the cell for a moment before letting go.
		local aim = runs:hover(bot, move.slot, move.x, move.y)
		if aim then
			fire(aim.to, Net.CoopPartnerHover, aim.slot, aim.x, aim.y)
		end
		task.wait(TUTORIAL_AIM_SECONDS)
		local still = runs:partnerMove(bot) -- the board may have changed under it meanwhile
		if still and bots[bot] == state then
			state.nextMoveId += 1
			CoopService.place(bot, still.runId, state.nextMoveId, still.slot, still.x, still.y)
		end
	end
end

local function newBot(name: string, displayName: string): any
	botCount += 1
	return { UserId = BOT_FIRST_USER_ID - botCount, Name = name, DisplayName = displayName, IsBot = true }
end

-- Starts the Co-op tutorial for a player who has done the solo one and is in nothing else: a room with Blocky,
-- made without an invitation. False when they can't have it right now.
function CoopService.startTutorial(player: Player): boolean
	if not (Config.COOP.ENABLED or IS_STUDIO) or RoomService.roomOf(player) then
		return false
	end
	local bot = newBot(CoopTutorial.PARTNER_NAME, CoopTutorial.PARTNER_NAME)
	local state: Bot = { rate = 1, afk = false, nextMoveId = 0, tutorial = true }
	bots[bot] = state -- before the room: onRoomFormed looks here
	if not RoomService.form(player, bot, "coop") then
		bots[bot] = nil
		return false
	end
	task.spawn(playTutorialPartner, bot, state)
	return true
end

-- A Co-op game with Blocky, for when nobody else in the server can play: a room of the two without an invitation
-- (so it stays out of the invitation funnel), then a run like any other, except that it has no row on the Co-op
-- board. False when the player can't have it right now (in a room, in the queue, solo tutorial not done).
function CoopService.practice(player: Player): boolean
	if not (Config.COOP.ENABLED or IS_STUDIO) or RoomService.roomOf(player) then
		return false
	end
	local bot = newBot(CoopTutorial.PARTNER_NAME, CoopTutorial.PARTNER_NAME)
	local state: Bot = { rate = PRACTICE_RATE, afk = false, nextMoveId = 0 }
	bots[bot] = state -- before the room: onRoomFormed looks here
	if not RoomService.form(player, bot, "coop") then
		bots[bot] = nil
		return false
	end
	task.spawn(playBot, bot, state)
	return true
end

-- For the Studio debug bridge. Pairs the player with a practice partner that plays its best moves
-- (`rate` a second), or changes the one they have: "afk" stops it moving (so the take over button can be tried),
-- "back" lets it move again, "leave" takes it out of the room, "lost" as if it had left the server. Returns a line
-- saying what happened.
function CoopService.bot(player: Player, action: string, rate: number?): string
	if not IS_STUDIO then
		return "practice partners are for Studio only"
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
	if action == "afk" or action == "back" or action == "leave" or action == "lost" then
		if not partner then
			return "no practice partner in the player's room"
		elseif action == "leave" then
			RoomService.leave(partner)
			return "the partner left"
		elseif action == "lost" then
			RoomService.forget(partner)
			return "the partner left the server"
		end
		(bots[partner] :: Bot).afk = action == "afk"
		return `the partner is {if action == "afk" then "idle" else "playing"}`
	end

	if partner then
		RoomService.leave(partner)
	end
	RoomService.leave(player)
	local bot = newBot("CoopBot", "Coop bot")
	local state: Bot = { rate = math.max(0.2, rate or 1), afk = false, nextMoveId = 0 }
	bots[bot] = state
	if not RoomService.pairWithBot(player, bot) then
		bots[bot] = nil
		return "could not make a room: the player must have finished the tutorial"
	end
	task.spawn(playBot, bot, state)
	return `playing with a practice partner ({state.rate} moves a second)`
end

-- For the Studio debug bridge: the player's run in a few numbers, and what the server thinks is possible.
function CoopService.describe(player: Player): string
	local summary = runs:summary(player)
	if not summary then
		return `no Co-op run for {player.Name}`
	end
	local view = runs:peek(player)
	local stuck = ""
	if summary.tutorial then
		stuck = ` tutorial={summary.tutorial.lesson}{if summary.tutorial.done then " done" else ""}`
	end
	if view then
		stuck ..= ` seq={view.seq} revives={summary.revives} free={table.concat(view.coop.freeRotations, "/")} hasMove={view.coop:hasMove(
			view.seat
		)} partnerHasMove={view.coop:hasMove(3 - view.seat)}`
	end
	return `run={summary.runId} room={summary.roomId} score={summary.score} counted={summary.countedScore} moves={summary.moves} over={summary.isOver} present={table.concat(
		{ tostring(summary.present[1]), tostring(summary.present[2]) },
		","
	)} contribution={table.concat(summary.contribution, "/")}{stuck}`
end

return CoopService
