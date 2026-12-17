--!strict
-- The PVP tutorial (docs/PHASE7.md, M33): that every lesson still teaches what it says (PvpTutorial), that the
-- server's runs walk through them against Blocky (PvpTutorialRuns), that the words follow Config, and what completing
-- it leaves in the saved data.
local Board = require("../src/shared/Board")
local Config = require("../src/shared/Config")
local Pieces = require("../src/shared/Pieces")
local PlayerData = require("../src/server/PlayerData")
local PvpSession = require("../src/shared/PvpSession")
local PvpTutorial = require("../src/shared/PvpTutorial")
local PvpTutorialRuns = require("../src/server/PvpTutorialRuns")
local Rng = require("../src/shared/Rng")
local Telemetry = require("../src/server/Telemetry")
local TestKit = require("./TestKit")

local PVP = Config.PVP
local SIZE = Config.GRID_SIZE
local LESSONS = PvpTutorial.LESSONS
local MATCH = PvpTutorial.MATCH_LESSON
local ME = "me"

type Harness = { runs: PvpTutorialRuns.PvpTutorialRuns, advance: (seconds: number) -> (), now: () -> number }

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function harness(): Harness
	local now = 100
	local seed = 0
	local runs = PvpTutorialRuns.new({
		PvpSession = PvpSession,
		PvpTutorial = PvpTutorial,
		Rng = Rng,
		settings = PVP,
		gridSize = SIZE,
		clock = function(): number
			return now
		end,
		newSeed = function(): number
			seed += 1
			return seed
		end,
	})
	return {
		runs = runs,
		advance = function(seconds: number)
			now += seconds
		end,
		now = function(): number
			return now
		end,
	}
end

local function state(h: Harness): any
	return h.runs:peek(ME) :: any
end

local function session(h: Harness): any
	return h.runs:sessionOf(ME)
end

local function place(h: Harness, slot: number, x: number, y: number): any
	h.advance(0.5)
	local s = session(h)
	return h.runs:place(ME, state(h).matchId, s.game.moveCount, slot, x, y)
end

local function accepted(outcome: any): any
	assert(outcome.kind == "accepted", `the move was not accepted: {outcome.kind} {outcome.reason or ""}`)
	return outcome
end

-- Presses Next (a retry has nothing to press) and lets the swap run out, as PvpService's loop would; returns tick()'s
-- events.
local function swap(h: Harness): { any }
	h.runs:advance(ME, state(h).matchId)
	h.advance(PvpTutorial.SWAP_SECONDS + 0.01)
	return h.runs:tick()
end

-- The first legal move of the player's tray, from the bottom row up.
local function anyMove(game: any): (number?, number, number)
	for slot, piece in game.tray do
		if piece then
			for y = SIZE - piece.height, 0, -1 do
				for x = 0, SIZE - piece.width do
					if game:canPlace(slot, x, y) then
						return slot, x, y
					end
				end
			end
		end
	end
	return nil, 0, 0
end

-- Plays the lesson the run is in the way the bubble asks, and returns the move that ends it.
local function pass(h: Harness): any
	local lesson = state(h).tutorial.lesson
	local goal = LESSONS[lesson].goal
	local last
	if goal == "garbageIn" then
		for _ = 1, Config.PIECES_PER_SET do
			local slot, x, y = anyMove(session(h).game)
			last = accepted(place(h, slot :: number, x, y))
		end
	elseif goal == "stuck" then
		last = accepted(place(h, 1, 0, 0))
	else
		for _, hint in LESSONS[lesson].hints :: { any } do
			last = accepted(place(h, hint.slot, hint.x, hint.y))
		end
	end
	return last
end

local function reach(h: Harness, lesson: number)
	while state(h).tutorial.lesson < lesson do
		local outcome = pass(h)
		assert(outcome.step and outcome.step.event == "next", `lesson {state(h).tutorial.lesson} was not passed`)
		swap(h)
	end
end

-- A copy of Config with other numbers, for the words.
local function otherNumbers(): any
	local numbers = table.clone(Config) :: any
	local pvp = table.clone(Config.PVP) :: any
	pvp.MATCH_SECONDS = 120
	pvp.ATTACK_COMBO_FROM = 6
	pvp.ATTACK_COMBO_BONUS = 2
	pvp.ATTACK_BOARD_CLEAR_BONUS = 4
	pvp.ATTACK_BY_LINES = { 0, 0, 2, 3 }
	pvp.STUCK_LOCK_SECONDS = 7
	pvp.GARBAGE_QUEUE_MAX = 6
	pvp.JUNK_LINE_GARBAGE_SHARE = 0.75
	pvp.MIN_LEVEL = 5
	numbers.PVP = pvp
	numbers.PIECES_PER_SET = 4
	return numbers
end

return function(t: TestKit.TestKit)
	t.describe("PvpTutorial lessons", function()
		t.it("have 8x8 boards with no full line, trays of a whole set and legal garbage queues", function()
			t.expect(#LESSONS).toBe(6)
			for index, lesson in LESSONS do
				if index == MATCH then
					t.expect(lesson.rows).toBe(nil)
					t.expect(PvpTutorial.isMatch(index)).toBe(true)
					continue
				end
				t.expect(#(lesson.rows :: { string })).toBe(SIZE)
				for _, row in lesson.rows :: { string } do
					t.expect(#row).toBe(SIZE)
				end
				local lines = Board.findCompleteLines(PvpTutorial.newBoard(index))
				t.expect(#lines.rows + #lines.cols).toBe(0)
				t.expect(#PvpTutorial.tray(index)).toBe(Config.PIECES_PER_SET)
				t.expect(#PvpTutorial.stuckTray(index)).toBe(Config.PIECES_PER_SET)
				t.expect(#(lesson.pending or {}) <= PVP.GARBAGE_QUEUE_MAX).toBe(true)
				for _, hint in lesson.hints or {} do
					t.expect(Pieces.BY_ID[(lesson.tray :: { string })[hint.slot]] ~= nil).toBe(true)
				end
			end
		end)

		t.it("are each passed with their own tray, in order, to the match", function()
			local h = harness()
			h.runs:start(ME)
			for lesson = 1, MATCH - 1 do
				t.expect(state(h).tutorial.lesson).toBe(lesson)
				local outcome = pass(h)
				t.expect(outcome.step.event).toBe("next")
				t.expect(outcome.step.lesson).toBe(lesson)
				swap(h)
			end
			t.expect(state(h).tutorial.lesson).toBe(MATCH)
		end)

		t.it("lesson 2 sends garbage to Blocky for two lines at once", function()
			local h = harness()
			h.runs:start(ME, 2)
			local outcome = pass(h)
			t.expect(outcome.sent).toBe(PVP.ATTACK_BY_LINES[2])
			t.expect((h.runs:board(ME) :: any).pending).toBe(PVP.ATTACK_BY_LINES[2])
		end)

		t.it("lesson 3 lets the waiting line in after the third piece, from its side", function()
			local h = harness()
			h.runs:start(ME, 3)
			local first = LESSONS[3].pending :: { number }
			local outcome = pass(h)
			t.expect(outcome.step.event).toBe("next")
			t.expect(#outcome.refill.garbage).toBe(PVP.GARBAGE_PER_SET)
			t.expect(outcome.refill.garbage[1].side).toBe(first[1])
			t.expect(outcome.pending).toEqual({})
		end)

		t.it("lesson 4 cancels the player's own garbage and sends nothing", function()
			local h = harness()
			h.runs:start(ME, 4)
			t.expect(session(h).pending).toEqual({ 2 })
			local outcome = pass(h)
			t.expect(outcome.cancelled).toBe(1)
			t.expect(outcome.sent).toBe(0)
			t.expect(outcome.pending).toEqual({})
			t.expect((h.runs:board(ME) :: any).pending).toBe(0)
		end)

		t.it("lesson 5 is really stuck after one piece: middle cleared, combo lost, tray locked", function()
			for _, slotOne in { { 0, 0 }, { 3, 3 }, { 7, 0 } } do
				local h = harness()
				h.runs:start(ME, 5)
				local outcome = accepted(place(h, 1, slotOne[1], slotOne[2]))
				t.expect(outcome.stuck ~= nil).toBe(true)
				t.expect(outcome.step.event).toBe("next")
				t.expect(outcome.stuck.lockedUntil).toBe(h.now() + PVP.STUCK_LOCK_SECONDS)
				t.expect(session(h).game.combo.combo).toBe(0)
				t.expect(outcome.pending).toEqual({ 1 }) -- waiting garbage stays
			end
		end)

		t.it("keeps a passed lesson on screen until Next, and takes Next only once", function()
			local h = harness()
			h.runs:start(ME, 1)
			local id = state(h).matchId
			t.expect(h.runs:advance(ME, id)).toBe(false) -- nothing passed yet
			pass(h)
			h.advance(60)
			t.expect(h.runs:tick()).toEqual({})
			t.expect(state(h).tutorial.lesson).toBe(1)
			t.expect(h.runs:advance(ME, id + 1)).toBe(false)
			t.expect(h.runs:advance(ME, id)).toBe(true)
			t.expect(h.runs:tick()[1].kind).toBe("start")
			t.expect(state(h).tutorial.lesson).toBe(2)
			t.expect(h.runs:advance(ME, id)).toBe(false)
		end)

		t.it("starts a lesson over when the tray runs out without its goal, on a fresh board", function()
			local h = harness()
			h.runs:start(ME, 1)
			local firstId = state(h).matchId
			accepted(place(h, 2, 0, 0))
			accepted(place(h, 3, 3, 0))
			local outcome = accepted(place(h, 1, 0, 3))
			t.expect(outcome.step.event).toBe("retry")
			t.expect(outcome.refill ~= nil).toBe(true)
			t.expect(state(h).tutorial.swapping).toBe(true)
			t.expect(h.runs:advance(ME, firstId)).toBe(false) -- a new try comes by itself
			t.expect(place(h, 1, 6, 7).kind).toBe("ignored") -- nothing goes while the board changes
			local events = swap(h)
			t.expect(events[1].kind).toBe("start")
			t.expect(state(h).tutorial.lesson).toBe(1)
			t.expect(state(h).matchId ~= firstId).toBe(true)
			t.expect(session(h).game.moveCount).toBe(0)
		end)

		t.it("ignores a stale match id and resyncs a move from the future", function()
			local h = harness()
			local first = h.runs:start(ME, 2)
			t.expect(h.runs:place(ME, first.matchId + 1, 0, 1, 6, 6).kind).toBe("ignored")
			t.expect(h.runs:place(ME, first.matchId, 3, 1, 6, 6).kind).toBe("resync")
			t.expect(h.runs:place(ME, "x", 0, 1, 6, 6).kind).toBe("ignored")
			t.expect(h.runs:place(ME, first.matchId, 0, 1, 7, 7).kind).toBe("resync") -- off the board
		end)

		t.it("Blocky plays its scripted move in lesson 1", function()
			local h = harness()
			h.runs:start(ME, 1)
			local before = (h.runs:board(ME) :: any).version
			h.advance(PvpTutorial.botSeconds(1))
			local events = h.runs:tick()
			t.expect(#events).toBe(1)
			t.expect(events[1].kind).toBe("board")
			local board = h.runs:board(ME) :: any
			t.expect(board.version).toBe(before + 1)
			t.expect(board.score > 0).toBe(true)
		end)

		t.it("plays the match lesson to the end of its clock, with Blocky moving and attacking", function()
			local h = harness()
			local start = h.runs:start(ME, MATCH)
			t.expect(start.endAt - start.startAt).toBe(PVP.MATCH_SECONDS)
			t.expect(start.startAt).toBe(h.now() + PVP.COUNTDOWN_SECONDS)
			local ended, boards = nil, 0
			while not ended do
				h.advance(0.5)
				local s = session(h)
				if h.now() >= start.startAt and s:canAct(h.now()) then
					local slot, x, y = anyMove(s.game)
					if slot then
						h.runs:place(ME, start.matchId, s.game.moveCount, slot, x, y)
					end
				end
				for _, event in h.runs:tick() do
					if event.kind == "board" then
						boards += 1
					elseif event.kind == "end" then
						ended = event.info
					end
				end
				assert(h.now() < start.endAt + 10, "the match lesson never ended")
			end
			t.expect(ended.kind).toBe("tutorial")
			t.expect(ended.reason).toBe("time")
			t.expect(#ended.results).toBe(2)
			t.expect(boards > PVP.MATCH_SECONDS * PVP.TUTORIAL_BOT_RATE / 2).toBe(true)
			local lesson, over = h.runs:where(ME)
			t.expect(lesson).toBe(MATCH)
			t.expect(over).toBe(true)
			t.expect(h.runs:tick()).toEqual({})
			t.expect(h.runs:stop(ME)).toBe(MATCH)
			t.expect(h.runs:has(ME)).toBe(false)
		end)

		t.it("gives each lesson and each try its own match id, far from PvpMatches'", function()
			local h = harness()
			local ids = { [h.runs:start(ME, 1).matchId] = true }
			for _ = 1, 3 do
				pass(h)
				swap(h)
				local id = state(h).matchId
				t.expect(ids[id]).toBe(nil)
				ids[id] = true
				t.expect(id > PvpTutorialRuns.FIRST_MATCH_ID).toBe(true)
			end
		end)
	end)

	t.describe("PvpTutorial words", function()
		t.it("follow Config's numbers", function()
			local numbers = otherNumbers()
			local all = {}
			for index = 1, MATCH do
				local copy = PvpTutorial.copy(index, numbers)
				table.insert(all, copy.title .. " " .. copy.body)
				local title, after = PvpTutorial.praise("next", index, numbers)
				table.insert(all, `{title} {after}`)
			end
			local text = table.concat(all, "\n")
			t.expect(string.find(text, "2:00", 1, true) ~= nil).toBe(true)
			t.expect(string.find(text, "3:00", 1, true)).toBe(nil)
			t.expect(string.find(text, "you wait 7 s", 1, true) ~= nil).toBe(true)
			t.expect(string.find(text, "Clear 3 lines at once", 1, true) ~= nil).toBe(true)
			t.expect(string.find(text, "4th piece", 1, true) ~= nil).toBe(true)
			t.expect(PvpTutorial.attackTable(numbers)).toBe("1→0 · 2→0 · 3→2 · 4+→3")
			local rules = table.concat(PvpTutorial.rankedRules(numbers), " ")
			t.expect(string.find(rules, "level 5", 1, true) ~= nil).toBe(true)
			t.expect(string.find(PvpTutorial.matchHint("stuck", numbers), "7 s", 1, true) ~= nil).toBe(true)
			local page = {}
			for _, rule in PvpTutorial.rules(numbers) do
				table.insert(page, rule.text)
			end
			t.expect(string.find(table.concat(page, " "), "2:00", 1, true) ~= nil).toBe(true)
		end)

		t.it("read today's Config by default", function()
			local copy = PvpTutorial.copy(1)
			t.expect(string.find(copy.body, PvpTutorial.clock(PVP.MATCH_SECONDS), 1, true) ~= nil).toBe(true)
			t.expect(PvpTutorial.clock(180)).toBe("3:00")
			t.expect(PvpTutorial.ordinal(1)).toBe("1st")
			t.expect(PvpTutorial.ordinal(3)).toBe("3rd")
			t.expect(PvpTutorial.ordinal(11)).toBe("11th")
			t.expect(PvpTutorial.ordinal(22)).toBe("22nd")
		end)

		t.it("explain a lost match lesson by its likeliest reason", function()
			local title, why =
				PvpTutorial.matchSummary({ scores = { 50, 80 }, sent = 0, blocked = 0, taken = 0, stuck = 1 })
			t.expect(title).toBe("Blocky wins")
			t.expect(string.find(why, `{PVP.STUCK_LOCK_SECONDS} s`, 1, true) ~= nil).toBe(true)
			local won = PvpTutorial.matchSummary({ scores = { 90, 80 }, sent = 2, blocked = 0, taken = 0, stuck = 0 })
			t.expect(won).toBe("You beat Blocky!")
			t.expect(PvpTutorial.matchSummary({ scores = { 5, 5 }, sent = 0, blocked = 0, taken = 0, stuck = 0 }))
				.toBe("Draw!")
		end)

		t.it("praise every lesson passed and a retry", function()
			for index = 1, MATCH - 1 do
				local title, subtitle = PvpTutorial.praise("next", index)
				t.expect(title ~= nil and subtitle ~= nil).toBe(true)
			end
			t.expect(PvpTutorial.praise("retry", 3)).toBe("Try again!")
		end)
	end)

	t.describe("PvpTutorial hints", function()
		t.it("point at the lesson's move while its piece is there and fits", function()
			local h = harness()
			h.runs:start(ME, 2)
			local first = PvpTutorial.suggestion(2, session(h).game) :: any
			t.expect(first.slot).toBe(1)
			accepted(place(h, 1, first.x, first.y))
			t.expect(PvpTutorial.suggestion(2, session(h).game)).toBe(nil) -- its piece is gone
			t.expect(PvpTutorial.suggestion(3, session(h).game)).toBe(nil) -- lesson 3 has no hint
		end)

		t.it("Blocky's match move clears what it can", function()
			local game = PvpSession.fromLesson(PvpTutorial.setup(2, 2), 2, 0, 1).game
			local move = PvpTutorial.botMove(game) :: any
			t.expect(move.slot).toBe(1) -- the O2 into the gap clears two lines
			t.expect(move.x).toBe(6)
			t.expect(move.y).toBe(6)
		end)
	end)

	t.describe("PvpTutorial data", function()
		t.it("counts as done once played or skipped, and rewards only the first completion", function()
			local data = deepCopy(PlayerData.TEMPLATE)
			t.expect(PlayerData.pvpTutorialDone(data)).toBe(false)
			data.pvp.games = 1
			t.expect(PlayerData.pvpTutorialDone(data)).toBe(true) -- a PVP match played is enough
			data.pvp.games = 0
			t.expect(PlayerData.markPvpTutorialDone(data)).toBe(true)
			t.expect(PlayerData.markPvpTutorialDone(data)).toBe(false)
			t.expect(PlayerData.pvpTutorialDone(data)).toBe(true)
			t.expect(PlayerData.claimPvpTutorialReward(data)).toBe(true)
			t.expect(PlayerData.claimPvpTutorialReward(data)).toBe(false)
		end)

		t.it("logs the funnel steps and the skip by lesson or at the popup", function()
			local funnels, customs = {}, {}
			local telemetry = Telemetry.new({
				funnel = function(_player, funnel, _session, step, name)
					table.insert(funnels, `{funnel}:{step}:{name}`)
				end,
				custom = function(_player, name, _value, fields)
					table.insert(customs, `{name}:{fields[1]}`)
				end,
			} :: any)
			telemetry:pvpTutorialStep(ME, "s", 1)
			telemetry:pvpTutorialStep(ME, "s", MATCH)
			telemetry:pvpTutorialStep(ME, "s", MATCH + 1)
			telemetry:pvpTutorialSkipped(ME, 4)
			telemetry:pvpTutorialSkipped(ME, nil)
			t.expect(funnels).toEqual({ "TutorialPvp:1:Lesson1", "TutorialPvp:6:Lesson6", "TutorialPvp:7:Completed" })
			t.expect(customs).toEqual({ "PvpTutorialSkipped:Lesson4", "PvpTutorialSkipped:Popup" })
		end)
	end)
end
