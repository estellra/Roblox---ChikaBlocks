--!strict
-- Every PVP tutorial on the server (docs/PHASE7.md, M33): one player against Blocky, who plays on the server. Six
-- lessons (see PvpTutorial): lessons 1 to 5 are prepared boards with a fixed tray and no clock, lesson 6 a match as long
-- as a real one. Apart from PvpMatches and the rooms: a tutorial has no room, no rank, no queue and no rematch, and
-- nothing of it counts anywhere. Pure Luau so Lune can test it with fake players and a fake clock; PvpService wires it
-- to the remotes, the player's data and the analytics.
--
-- Each lesson (and each new try of one) is a match of its own to the client, with a new match id, so the PVP screen
-- (PvpRunController) plays it as it plays any match: "start", "result", "incoming", "state" and "end" have the
-- shapes PvpMatches gives them. A lesson's sides are built with PvpSession.fromLesson, which deals nothing by itself,
-- so the refill (the lesson's tray again, after the garbage waiting) and the unstick are done here, and reported in the
-- move's result as PvpMatches reports a match's.
--
-- Everything a client sends is untrusted: requests are rate limited and arguments validated. Outcomes are those of
-- PvpMatches: "accepted", "resync" (send the client the state) or "ignored" (send nothing).
local RateLimiter = require("./Util/RateLimiter")
local Validate = require("./Util/Validate")

-- The part of Config.PVP this module reads.
export type Settings = {
	MATCH_SECONDS: number,
	COUNTDOWN_SECONDS: number,
	END_GRACE_SECONDS: number,
	STUCK_LOCK_SECONDS: number,
	GARBAGE_PER_SET: number,
	TUTORIAL_BOT_RATE: number,
}

export type Deps = {
	PvpSession: any,
	PvpTutorial: any,
	Rng: any,
	settings: Settings,
	gridSize: number,
	clock: () -> number,
	newSeed: () -> number,
}

-- What the client sees of Blocky's board (see PvpBoardCodec).
export type BoardView = { cells: { number }, score: number, pending: number, version: number }

-- Where the player is in the tutorial; `swapping`: the lesson was just passed (the next board comes after advance())
-- or failed (it comes after PvpTutorial.SWAP_SECONDS).
export type Where = { lesson: number, total: number, swapping: boolean }

export type EndInfo = {
	matchId: number,
	kind: "tutorial",
	reason: "time",
	results: { string }, -- by seat: "win", "loss" or "draw"
	scores: { number },
	sent: { number },
	blocked: { number },
	taken: number, -- garbage that entered the player's board
	stuck: number, -- times the player was stuck
}

-- What the client needs to (re)build its copy of the lesson, as PvpMatches.MatchState plus where the tutorial is.
export type State = {
	matchId: number,
	kind: "tutorial",
	seat: number,
	startAt: number,
	endAt: number,
	you: any, -- PvpSession.Snapshot
	opponent: BoardView,
	ended: EndInfo?,
	tutorial: Where,
}

-- A lesson passed ("next"), failed ("retry"); the move's result goes first.
export type Step = { event: string, lesson: number }

export type PlaceOutcome =
	{
		kind: "accepted",
		matchId: number,
		moveIndex: number,
		score: number,
		sent: number,
		cancelled: number,
		pending: { number },
		refill: any?,
		stuck: any?,
		step: Step?,
	}
	| { kind: "resync", state: State }
	| { kind: "ignored", reason: string }

-- What tick() found to do: a lesson's board is up ("start"), Blocky's board changed ("board"), Blocky sent the
-- player garbage ("incoming", with the player's queue), or the match lesson is over ("end").
export type Event =
	{ kind: "start", key: any, state: State }
	| { kind: "board", key: any }
	| { kind: "incoming", key: any, matchId: number, pending: { number } }
	| { kind: "end", key: any, info: EndInfo }

type Run = {
	key: any,
	lesson: number,
	matchId: number,
	you: any, -- PvpSession
	blocky: any, -- PvpSession
	seed: number,
	holes: any, -- Rng for the holes of a lesson's garbage
	startAt: number,
	endAt: number,
	version: number, -- of Blocky's board
	scriptDone: number, -- Blocky's scripted moves made in this lesson
	botAt: number, -- when Blocky moves next
	swap: { at: number, lesson: number }?,
	ended: EndInfo?,
}

local LIMITS = {
	place = { 8, 1 },
	rotate = { 12, 1 },
	state = { 2, 1 },
	advance = { 4, 1 },
}
-- Tutorial match ids start here, far from PvpMatches' own (which count from 1).
local FIRST_MATCH_ID = 2 ^ 30
local MAX_MATCH_ID = 2 ^ 31
local MAX_MOVE_INDEX = 1e6

local PvpTutorialRuns = {}
PvpTutorialRuns.__index = PvpTutorialRuns
PvpTutorialRuns.FIRST_MATCH_ID = FIRST_MATCH_ID

export type PvpTutorialRuns = typeof(setmetatable(
	{} :: {
		deps: Deps,
		runs: { [any]: Run },
		nextMatchId: number,
		placeLimiter: RateLimiter.RateLimiter,
		rotateLimiter: RateLimiter.RateLimiter,
		stateLimiter: RateLimiter.RateLimiter,
		advanceLimiter: RateLimiter.RateLimiter,
	},
	PvpTutorialRuns
))

local function ignored(reason: string): any
	return { kind = "ignored", reason = reason }
end

function PvpTutorialRuns.new(deps: Deps): PvpTutorialRuns
	local function limiter(limit: { number }): RateLimiter.RateLimiter
		return RateLimiter.new(limit[1], limit[2], deps.clock)
	end
	return setmetatable({
		deps = deps,
		runs = {},
		nextMatchId = FIRST_MATCH_ID,
		placeLimiter = limiter(LIMITS.place),
		rotateLimiter = limiter(LIMITS.rotate),
		stateLimiter = limiter(LIMITS.state),
		advanceLimiter = limiter(LIMITS.advance),
	}, PvpTutorialRuns)
end

local function boardOf(run: Run): BoardView
	local blocky = run.blocky
	return {
		cells = table.clone(blocky.game.board.cells),
		score = blocky.game.score,
		pending = #blocky.pending,
		version = run.version,
	}
end

local function stateOf(self: PvpTutorialRuns, run: Run): State
	return {
		matchId = run.matchId,
		kind = "tutorial",
		seat = 1,
		startAt = run.startAt,
		endAt = run.endAt,
		you = run.you:snapshot(),
		opponent = boardOf(run),
		ended = run.ended,
		tutorial = {
			lesson = run.lesson,
			total = #self.deps.PvpTutorial.LESSONS,
			swapping = run.swap ~= nil,
		},
	}
end

-- Puts lesson `index` on the run's boards, with a new match id.
local function begin(self: PvpTutorialRuns, run: Run, index: number)
	local deps, Tutorial = self.deps, self.deps.PvpTutorial
	local now = deps.clock()
	local seed = deps.newSeed()
	self.nextMatchId += 1
	if self.nextMatchId > MAX_MATCH_ID then
		self.nextMatchId = FIRST_MATCH_ID + 1
	end
	run.lesson = index
	run.matchId = self.nextMatchId
	run.seed = seed
	run.holes = deps.Rng.new(deps.Rng.mix(seed, "holes"))
	run.version += 1
	run.scriptDone = 0
	run.swap = nil
	run.ended = nil
	if Tutorial.isMatch(index) then
		run.startAt = now + deps.settings.COUNTDOWN_SECONDS
		run.endAt = run.startAt + deps.settings.MATCH_SECONDS
		run.you = deps.PvpSession.new(seed, 1, run.startAt, run.endAt)
		run.blocky = deps.PvpSession.new(seed, Tutorial.BLOCKY_SEAT, run.startAt, run.endAt)
		run.botAt = run.startAt + 1 / deps.settings.TUTORIAL_BOT_RATE
	else
		run.startAt = now
		run.endAt = now + Tutorial.NO_CLOCK_SECONDS
		run.you = deps.PvpSession.fromLesson(Tutorial.setup(index, 1), 1, run.startAt, run.endAt, seed)
		run.blocky = deps.PvpSession.fromLesson(
			Tutorial.setup(index, Tutorial.BLOCKY_SEAT),
			Tutorial.BLOCKY_SEAT,
			run.startAt,
			run.endAt,
			seed
		)
		run.botAt = now + Tutorial.botSeconds(index)
	end
end

local function idsOf(pieces: { any }): { string }
	local ids = {}
	for i, piece in pieces do
		ids[i] = piece.id
	end
	return ids
end

-- A lesson's side ran out of pieces: the garbage waiting comes in (GARBAGE_PER_SET lines, holes drawn now), then the
-- lesson's tray again. As PvpSession's own refill in a match.
local function refillLesson(self: PvpTutorialRuns, run: Run): any
	local side = run.you
	local garbage = {}
	for _ = 1, self.deps.settings.GARBAGE_PER_SET do
		local edge = table.remove(side.pending, 1)
		if edge == nil then
			break
		end
		table.insert(garbage, { side = edge, hole = run.holes:nextInt(0, self.deps.gridSize - 1) })
	end
	local set = idsOf(self.deps.PvpTutorial.tray(run.lesson))
	side:deliver(garbage, set)
	return { garbage = garbage, set = set }
end

-- A lesson's side is stuck: the middle is cleared and the lesson's stuck tray dealt. Only the stuck lesson locks the
-- tray (elsewhere being stuck starts the lesson over anyway).
local function unstickLesson(self: PvpTutorialRuns, run: Run, now: number): any
	local Tutorial = self.deps.PvpTutorial
	local lockedUntil = if Tutorial.LESSONS[run.lesson].goal == "stuck"
		then now + self.deps.settings.STUCK_LOCK_SECONDS
		else now
	local set = idsOf(Tutorial.stuckTray(run.lesson))
	run.you:applyStuck(set, lockedUntil)
	return { set = set, lockedUntil = lockedUntil }
end

-- The player's tutorial when `matchId` names its lesson; otherwise nil and why.
local function runFor(self: PvpTutorialRuns, key: any, matchId: unknown): (Run?, string?)
	local run = self.runs[key]
	if not run then
		return nil, "no tutorial"
	end
	if Validate.integer(matchId, 1, MAX_MATCH_ID) ~= run.matchId then
		return nil, "stale or malformed match id"
	end
	if run.ended then
		return nil, "ended"
	end
	if run.swap then
		return nil, "changing lessons"
	end
	return run, nil
end

--- Starts the tutorial for `key` at lesson 1 (or `lesson`, for the Studio debug bridge), replacing any it had.
--- Returns the lesson's state.
function PvpTutorialRuns.start(self: PvpTutorialRuns, key: any, lesson: number?): State
	local total = #self.deps.PvpTutorial.LESSONS
	local run: Run = {
		key = key,
		lesson = 1,
		matchId = 0,
		you = nil,
		blocky = nil,
		seed = 0,
		holes = nil,
		startAt = 0,
		endAt = 0,
		version = 0,
		scriptDone = 0,
		botAt = 0,
		swap = nil,
		ended = nil,
	}
	begin(self, run, math.clamp(math.floor(lesson or 1), 1, total))
	self.runs[key] = run
	return stateOf(self, run)
end

--- Whether `key` has a tutorial on (ended or not).
function PvpTutorialRuns.has(self: PvpTutorialRuns, key: any): boolean
	return self.runs[key] ~= nil
end

--- The lesson `key` is in, and whether the tutorial is over (its match ended); nil without a tutorial.
function PvpTutorialRuns.where(self: PvpTutorialRuns, key: any): (number?, boolean)
	local run = self.runs[key]
	if not run then
		return nil, false
	end
	return run.lesson, run.ended ~= nil
end

--- Applies a move, as PvpMatches.place does. In a lesson, the move may pass it ("next") or make it start over
--- ("retry"): `step` says so, and the next board comes from tick(): after advance() for a lesson passed, after
--- PvpTutorial.SWAP_SECONDS for a new try.
function PvpTutorialRuns.place(
	self: PvpTutorialRuns,
	key: any,
	matchId: unknown,
	moveIndex: unknown,
	slot: unknown,
	x: unknown,
	y: unknown
): PlaceOutcome
	if not self.placeLimiter:allow(key) then
		return ignored("rate limited")
	end
	local run, reason = runFor(self, key, matchId)
	if not run then
		return ignored(reason :: string)
	end
	local index = Validate.integer(moveIndex, 0, MAX_MOVE_INDEX)
	if index == nil then
		return ignored("malformed move index")
	end
	local deps, Tutorial = self.deps, self.deps.PvpTutorial
	local now = deps.clock()
	if now > run.endAt + deps.settings.END_GRACE_SECONDS then
		return ignored("too late")
	end
	local side = run.you
	if index < side.game.moveCount then
		return ignored("stale move")
	elseif index > side.game.moveCount then
		return { kind = "resync", state = stateOf(self, run) }
	end
	local result = side:place(slot, x, y, now)
	if not result then
		return { kind = "resync", state = stateOf(self, run) }
	end

	local match = Tutorial.isMatch(run.lesson)
	local refill, stuck = result.refill, result.stuck
	if not match then
		if side.game.awaitingSet then
			refill = refillLesson(self, run)
		end
		if side.game.isOver then
			stuck = unstickLesson(self, run, now)
		end
	end
	if result.sent > 0 and run.blocky:receiveAttack(result.sent) > 0 then
		run.version += 1
	end

	local step: Step? = nil
	if not match then
		local move = result.move
		local event = Tutorial.outcome(run.lesson, {
			lines = #move.clearedRows + #move.clearedCols - result.junkLines,
			attack = result.attack,
			cancelled = result.cancelled,
			garbageIn = if refill then #refill.garbage else 0,
			refilled = refill ~= nil,
			stuck = stuck ~= nil,
			pending = #side.pending,
		})
		if event then
			local nextLesson = if event == "retry" then run.lesson else run.lesson + 1
			local at = if event == "retry" then now + Tutorial.SWAP_SECONDS else math.huge -- until advance()
			run.swap = { at = at, lesson = nextLesson }
			step = { event = event, lesson = run.lesson }
		end
	end
	return {
		kind = "accepted",
		matchId = run.matchId,
		moveIndex = index,
		score = side.game.score,
		sent = result.sent,
		cancelled = result.cancelled,
		pending = table.clone(side.pending),
		refill = refill,
		stuck = stuck,
		step = step,
	}
end

--- The player has read what the passed lesson `matchId` taught: its next board comes with the next tick(). False when
--- nothing was waiting for that.
function PvpTutorialRuns.advance(self: PvpTutorialRuns, key: any, matchId: unknown): boolean
	if not self.advanceLimiter:allow(key) then
		return false
	end
	local run = self.runs[key]
	if not run or Validate.integer(matchId, 1, MAX_MATCH_ID) ~= run.matchId then
		return false
	end
	local swap = run.swap
	if not swap or swap.at ~= math.huge then
		return false
	end
	swap.at = self.deps.clock()
	return true
end

--- Turns a piece with the lesson's free rotations, as PvpMatches.rotate does.
function PvpTutorialRuns.rotate(
	self: PvpTutorialRuns,
	key: any,
	matchId: unknown,
	moveIndex: unknown,
	slot: unknown
): any
	if not self.rotateLimiter:allow(key) then
		return ignored("rate limited")
	end
	local run, reason = runFor(self, key, matchId)
	if not run then
		return ignored(reason :: string)
	end
	local index = Validate.integer(moveIndex, 0, MAX_MOVE_INDEX)
	if index == nil then
		return ignored("malformed move index")
	end
	if index < run.you.game.moveCount then
		return ignored("stale rotation")
	elseif index > run.you.game.moveCount then
		return { kind = "resync", state = stateOf(self, run) }
	end
	local result = run.you:rotate(slot, self.deps.clock())
	if not result then
		return { kind = "resync", state = stateOf(self, run) }
	end
	return { kind = "accepted", matchId = run.matchId }
end

--- The full state, for a client that noticed it disagrees with the server. Nil when asked too often.
function PvpTutorialRuns.state(self: PvpTutorialRuns, key: any): State?
	local run = self.runs[key]
	if not run or not self.stateLimiter:allow(key) then
		return nil
	end
	return stateOf(self, run)
end

--- Read-only access for the service and the Studio debug bridge; no rate limit.
function PvpTutorialRuns.peek(self: PvpTutorialRuns, key: any): State?
	local run = self.runs[key]
	return if run then stateOf(self, run) else nil
end

--- Blocky's board as the player sees it, or nil without a tutorial.
function PvpTutorialRuns.board(self: PvpTutorialRuns, key: any): BoardView?
	local run = self.runs[key]
	return if run then boardOf(run) else nil
end

--- The player's own side (PvpSession), for the Studio debug bridge and analytics.
function PvpTutorialRuns.sessionOf(self: PvpTutorialRuns, key: any): any
	local run = self.runs[key]
	return if run then run.you else nil
end

--- Ends `key`'s tutorial (left, skipped, or something else started). Returns the lesson it was in and whether it had
--- been completed, or nil when there was none.
function PvpTutorialRuns.stop(self: PvpTutorialRuns, key: any): (number?, boolean)
	local run = self.runs[key]
	if not run then
		return nil, false
	end
	self.runs[key] = nil
	return run.lesson, run.ended ~= nil
end

--- Forgets everything about `key` (they left the server).
function PvpTutorialRuns.remove(self: PvpTutorialRuns, key: any)
	self.runs[key] = nil
	self.placeLimiter:forget(key)
	self.rotateLimiter:forget(key)
	self.stateLimiter:forget(key)
	self.advanceLimiter:forget(key)
end

local function finishMatch(run: Run): EndInfo
	local you, blocky = run.you, run.blocky
	local scores = { you.game.score, blocky.game.score }
	local results = if scores[1] > scores[2]
		then { "win", "loss" }
		elseif scores[1] < scores[2] then { "loss", "win" }
		else { "draw", "draw" }
	local info: EndInfo = {
		matchId = run.matchId,
		kind = "tutorial",
		reason = "time",
		results = results,
		scores = scores,
		sent = { you.sentTotal, blocky.sentTotal },
		blocked = { you.blockedTotal, blocky.blockedTotal },
		taken = you.takenTotal,
		stuck = you.stuckCount,
	}
	run.ended = info
	return info
end

-- Blocky's move in a run, if it is time for one. Returns whether its board changed and the player's queue when Blocky
-- sent garbage.
local function playBlocky(self: PvpTutorialRuns, run: Run, now: number): (boolean, { number }?)
	if now < run.botAt then
		return false, nil
	end
	local deps, Tutorial = self.deps, self.deps.PvpTutorial
	local blocky = run.blocky
	local game = blocky.game
	local move = nil
	if Tutorial.isMatch(run.lesson) then
		run.botAt = now + 1 / deps.settings.TUTORIAL_BOT_RATE
		if blocky:canAct(now) and not game.awaitingSet and not game.isOver then
			move = Tutorial.botMove(game)
		end
	else
		move = Tutorial.scriptedMove(run.lesson, run.scriptDone, game)
		run.botAt = if move then now + Tutorial.botSeconds(run.lesson) else math.huge
		if move then
			run.scriptDone += 1
		end
	end
	if not move then
		return false, nil
	end
	local result = blocky:place(move.slot, move.x, move.y, now)
	if not result then
		return false, nil
	end
	run.version += 1
	if result.sent > 0 and run.you:receiveAttack(result.sent) > 0 then
		return true, table.clone(run.you.pending)
	end
	return true, nil
end

-- Whether the run's match lesson has run out of time.
local function timeIsUp(self: PvpTutorialRuns, run: Run, now: number): boolean
	return self.deps.PvpTutorial.isMatch(run.lesson) and now > run.endAt + self.deps.settings.END_GRACE_SECONDS
end

--- Moves every tutorial on: Blocky's moves, the next lesson's board once a swap is due, and the end of the match
--- lesson once its clock has run out (plus the grace period). Returns what the service should send.
function PvpTutorialRuns.tick(self: PvpTutorialRuns): { Event }
	local now = self.deps.clock()
	local events: { Event } = {}
	for key, run in self.runs do
		if run.ended then
			continue
		end
		local swap = run.swap
		if swap then
			if now >= swap.at then
				begin(self, run, swap.lesson)
				table.insert(events, { kind = "start", key = key, state = stateOf(self, run) })
				table.insert(events, { kind = "board", key = key })
			end
			continue
		end
		if timeIsUp(self, run, now) then
			table.insert(events, { kind = "end", key = key, info = finishMatch(run) })
			continue
		end
		local changed, incoming = playBlocky(self, run, now)
		if incoming then
			table.insert(events, { kind = "incoming", key = key, matchId = run.matchId, pending = incoming })
		end
		if changed then
			table.insert(events, { kind = "board", key = key })
		end
	end
	return events
end

--- For the Studio debug bridge: ends the match lesson now, as if its clock had run out. Nil unless `key` is in it.
function PvpTutorialRuns.finishNow(self: PvpTutorialRuns, key: any): EndInfo?
	local run = self.runs[key]
	if not run or run.ended or run.swap or not self.deps.PvpTutorial.isMatch(run.lesson) then
		return nil
	end
	return finishMatch(run)
end

--- For the Studio debug bridge: jumps to lesson `index` (as a fresh try). Returns the new state, or nil.
function PvpTutorialRuns.jump(self: PvpTutorialRuns, key: any, index: number): State?
	local run = self.runs[key]
	if not run or index < 1 or index > #self.deps.PvpTutorial.LESSONS then
		return nil
	end
	begin(self, run, index)
	return stateOf(self, run)
end

--- How many tutorials are on (a memory check for the debug bridge).
function PvpTutorialRuns.count(self: PvpTutorialRuns): number
	local count = 0
	for _ in self.runs do
		count += 1
	end
	return count
end

return PvpTutorialRuns
