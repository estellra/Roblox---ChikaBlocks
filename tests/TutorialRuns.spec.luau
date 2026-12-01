--!strict
-- The tutorial run on the server (GameRuns): passing lessons, starting one over, free play, completion, and what
-- the tutorial leaves out of the records. Also the one-time reward and its analytics.
local Config = require("../src/shared/Config")
local GameRuns = require("../src/server/GameRuns")
local GameSession = require("../src/shared/GameSession")
local Generator = require("../src/shared/Generator")
local Pieces = require("../src/shared/Pieces")
local PlayerData = require("../src/server/PlayerData")
local Progression = require("../src/shared/Progression")
local Rng = require("../src/shared/Rng")
local Telemetry = require("../src/server/Telemetry")
local TestKit = require("./TestKit")
local Tutorial = require("../src/shared/Tutorial")

local SIZE = Config.GRID_SIZE
local PLAYER = "player-1"

type Move = { slot: number, x: number, y: number, turns: number? }

-- Moves that meet the goal of lessons 1 to 6.
local SOLUTIONS: { { Move } } = {
	{ { slot = 1, x = 3, y = 7 } },
	{ { slot = 1, x = 6, y = 5 } },
	{ { slot = 1, x = 3, y = 5 } },
	{ { slot = 1, x = 3, y = 5 }, { slot = 2, x = 5, y = 6 }, { slot = 3, x = 0, y = 7 } },
	{ { slot = 1, x = 3, y = 4, turns = 1 } },
	{ { slot = 1, x = 0, y = 4 }, { slot = 2, x = 5, y = 5 }, { slot = 3, x = 6, y = 6 } },
}

local function newRuns(generator: any?): (GameRuns.GameRuns, (seconds: number) -> ())
	local now = 0
	local seed = 0
	local runs = GameRuns.new({
		GameSession = GameSession,
		Generator = generator or Generator,
		Rng = Rng,
		Tutorial = Tutorial,
		clock = function(): number
			return now
		end,
		newSeed = function(): number
			seed += 1
			return seed
		end,
	})
	return runs, function(seconds: number)
		now += seconds
	end
end

local function stateOf(runs: GameRuns.GameRuns): GameRuns.RunState
	return runs:peek(PLAYER) :: GameRuns.RunState
end

-- Plays one move (turning first if it says so) and returns the accepted outcome.
local function play(runs: GameRuns.GameRuns, advance: (number) -> (), move: Move): any
	advance(1)
	local state = stateOf(runs)
	for _ = 1, move.turns or 0 do
		local turn = runs:rotate(PLAYER, state.runId, state.session.moveCount, move.slot, 0)
		assert(turn.kind == "accepted", "the rotation was refused")
	end
	local outcome = runs:place(PLAYER, state.runId, state.session.moveCount, move.slot, move.x, move.y)
	assert(outcome.kind == "accepted", `the move was not accepted: {outcome.kind}`)
	return outcome
end

-- A run that has just reached `lesson` (1 to 7) by solving the ones before it.
local function runAt(lesson: number, generator: any?): (GameRuns.GameRuns, (number) -> (), any)
	local runs, advance = newRuns(generator)
	runs:start(PLAYER, "tutorial")
	local last = nil
	for index = 1, lesson - 1 do
		for _, move in SOLUTIONS[index] do
			last = play(runs, advance, move)
		end
	end
	return runs, advance, last
end

-- The first move that fits, trying each piece as it lies.
local function anyMove(state: GameRuns.RunState): Move
	local session = GameSession.fromSnapshot(state.session, function()
		return nil
	end)
	for slot = 1, Config.PIECES_PER_SET do
		for y = 0, SIZE - 1 do
			for x = 0, SIZE - 1 do
				if session:canPlace(slot, x, y) then
					return { slot = slot, x = x, y = y }
				end
			end
		end
	end
	error("no move fits as the pieces lie")
end

-- Free play dealt only 3x3 squares, so it gets stuck quickly.
local SQUARES = {
	newSource = function(_rng: any)
		return function(): { Pieces.Piece }?
			local O3 = Pieces.BY_ID.O3
			return { O3, O3, O3 }
		end
	end,
}

return function(t: TestKit.TestKit)
	t.describe("Tutorial runs", function()
		t.it("loads the next lesson when the goal is met, keeping the score", function()
			local runs, advance = newRuns()
			local state = runs:start(PLAYER, "tutorial") :: GameRuns.RunState
			t.expect(state.tutorial).toEqual({ lesson = 1, done = false })
			t.expect(runs:tutorialLesson(PLAYER)).toBe(1)

			local outcome = play(runs, advance, SOLUTIONS[1][1])
			t.expect(outcome.tutorial).toEqual({ lesson = 2, event = "next", board = Tutorial.newBoard(2).cells })
			t.expect(outcome.set).toEqual({ "I3_V", "O2", "I2_H" })
			t.expect(outcome.score).toBe(13)
			t.expect(outcome.isOver).toBe(false)

			local now = stateOf(runs)
			t.expect(now.tutorial).toEqual({ lesson = 2, done = false })
			t.expect(now.session.cells).toEqual(Tutorial.newBoard(2).cells)
			t.expect(now.session.score).toBe(13)
			t.expect(now.session.moveCount).toBe(1)
			t.expect(now.session.combo).toBe(0)
		end)

		t.it("goes through all of lessons 1 to 6", function()
			local runs, advance = newRuns()
			runs:start(PLAYER, "tutorial")
			local score = 0
			for index = 1, 6 do
				for i, move in SOLUTIONS[index] do
					local outcome = play(runs, advance, move)
					t.expect(outcome.score > score).toBe(true)
					score = outcome.score
					if i < #SOLUTIONS[index] then
						t.expect(outcome.tutorial).toBe(nil)
						t.expect(outcome.set).toBe(nil)
					else
						t.expect(outcome.tutorial.lesson).toBe(index + 1)
						t.expect(outcome.tutorial.event).toBe("next")
					end
				end
			end
			t.expect(score < Tutorial.TARGET_SCORE).toBe(true) -- free play still has something to do
		end)

		t.it("starts the lesson over when the tray is used up without meeting the goal", function()
			local runs, advance = newRuns()
			runs:start(PLAYER, "tutorial")
			-- Three moves that clear nothing.
			t.expect(play(runs, advance, { slot = 1, x = 0, y = 0 }).tutorial).toBe(nil)
			t.expect(play(runs, advance, { slot = 2, x = 0, y = 1 }).tutorial).toBe(nil)
			local outcome = play(runs, advance, { slot = 3, x = 3, y = 0 })
			t.expect(outcome.tutorial).toEqual({ lesson = 1, event = "retry", board = Tutorial.newBoard(1).cells })
			t.expect(outcome.set).toEqual({ "I3_H", "O2", "L3_1" })
			t.expect(outcome.isOver).toBe(false)
			t.expect(stateOf(runs).session.cells).toEqual(Tutorial.newBoard(1).cells)
			t.expect(stateOf(runs).session.score).toBe(outcome.score) -- kept
			-- And it can then be passed.
			t.expect(play(runs, advance, SOLUTIONS[1][1]).tutorial.event).toBe("next")
		end)

		t.it("starts the lesson over rather than ending when nothing in the tray fits", function()
			local runs, advance = runAt(2)
			play(runs, advance, { slot = 3, x = 3, y = 0 })
			local state = stateOf(runs)
			-- A board with room for the square and then none for the tall bar, and no line that placing it completes.
			local session = runs.runs[PLAYER].session :: any
			for index = 1, SIZE * SIZE do
				session.board.cells[index] = 1
			end
			local holes = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 }, { 7, 0 }, { 6, 1 }, { 2, 2 }, { 3, 3 }, { 4, 4 } }
			for _, cell in { { 5, 5 }, { 0, 6 }, { 6, 6 }, { 1, 7 }, { 7, 7 } } do
				table.insert(holes, cell)
			end
			for _, cell in holes do
				session.board.cells[cell[2] * SIZE + cell[1] + 1] = 0
			end
			advance(1)
			local outcome = runs:place(PLAYER, state.runId, state.session.moveCount, 2, 0, 0) :: any
			t.expect(outcome.kind).toBe("accepted")
			t.expect(outcome.tutorial.event).toBe("retry")
			t.expect(outcome.tutorial.lesson).toBe(2)
			t.expect(outcome.isOver).toBe(false)
			t.expect(outcome.endsRun).toBe(false)
		end)

		t.it("allows rotating from lesson 5, free and without spending a bought rotation", function()
			local runs, advance = runAt(4)
			local state = stateOf(runs)
			t.expect(runs:rotate(PLAYER, state.runId, state.session.moveCount, 1, 5).kind).toBe("ignored")
			for _, move in SOLUTIONS[4] do
				play(runs, advance, move)
			end
			advance(1)
			state = stateOf(runs)
			t.expect(state.tutorial).toEqual({ lesson = 5, done = false })
			for slot = 1, 2 do
				local turn = runs:rotate(PLAYER, state.runId, state.session.moveCount, slot, 5)
				t.expect(turn).toEqual({ kind = "accepted", runId = state.runId, charged = nil })
			end
		end)

		t.it("does not pass the rotate lesson for a piece placed without turning", function()
			local runs, advance = runAt(5)
			local outcome = play(runs, advance, { slot = 2, x = 0, y = 0 })
			t.expect(outcome.tutorial).toBe(nil)
		end)

		t.it("clears the middle in free play when nothing fits, as often as needed", function()
			local runs, advance = runAt(7, SQUARES)
			t.expect(stateOf(runs).tutorial).toEqual({ lesson = 7, done = false })
			local cleared = 0
			for _ = 1, 60 do
				local outcome = play(runs, advance, anyMove(stateOf(runs)))
				t.expect(outcome.isOver).toBe(false)
				t.expect(outcome.endsRun).toBe(false)
				local step = outcome.tutorial
				if step and step.event == "retry" then
					cleared += 1
					t.expect(step.lesson).toBe(7)
					local state = stateOf(runs)
					t.expect(step.board).toEqual(state.session.cells)
					t.expect(outcome.set).toEqual(state.session.tray)
					t.expect(state.session.isOver).toBe(false)
					t.expect(state.session.revivesUsed).toBe(0) -- not a revive
					for y = 2, 5 do
						for x = 2, 5 do
							t.expect(state.session.cells[y * SIZE + x + 1]).toBe(0)
						end
					end
					if cleared == 2 then
						break
					end
				elseif step and step.event == "done" then
					break
				end
			end
			t.expect(cleared).toBe(2)
		end)

		t.it("completes at the target score and locks the tray", function()
			local runs, advance = runAt(7)
			local session = runs.runs[PLAYER].session :: any
			session.score = Tutorial.TARGET_SCORE - 1
			local outcome = play(runs, advance, anyMove(stateOf(runs)))
			t.expect(outcome.tutorial).toEqual({ lesson = 7, event = "done" })
			t.expect(outcome.isOver).toBe(false)
			t.expect(outcome.endsRun).toBe(false)
			t.expect(outcome.score >= Tutorial.TARGET_SCORE).toBe(true)

			local state = stateOf(runs)
			t.expect(state.tutorial).toEqual({ lesson = 7, done = true })
			t.expect((runs:summary(PLAYER) :: GameRuns.RunSummary).completed).toBe(true)
			t.expect(runs:tutorialLesson(PLAYER)).toBe(nil)
			advance(1)
			local move = anyMove(state)
			local more = runs:place(PLAYER, state.runId, state.session.moveCount, move.slot, move.x, move.y)
			t.expect(more.kind).toBe("resync")
			t.expect(runs:rotate(PLAYER, state.runId, state.session.moveCount, 1, 5).kind).toBe("ignored")
			t.expect(runs:revive(PLAYER, state.runId)).toBe(nil)
		end)

		t.it("never takes a tutorial's score as the best", function()
			local runs, advance = newRuns()
			runs:setBest(PLAYER, 5)
			runs:start(PLAYER, "tutorial")
			local outcome = play(runs, advance, SOLUTIONS[1][1])
			t.expect(outcome.score).toBe(13)
			t.expect(outcome.best).toBe(5)
			t.expect(runs:getBest(PLAYER)).toBe(5)
			advance(1)
			t.expect((runs:start(PLAYER) :: GameRuns.RunState).best).toBe(5)
			t.expect(stateOf(runs).tutorial).toBe(nil)
			t.expect(runs:tutorialLesson(PLAYER)).toBe(nil)
		end)
	end)

	t.describe("Tutorial reward", function()
		local function data(): any
			local copy = table.clone(PlayerData.TEMPLATE) :: any
			copy.milestonesClaimed = {}
			copy.badgesAwarded = {}
			return copy
		end

		t.it(
			"defaults to not rewarded, with no migration, also for old players who finished the old tutorial",
			function()
				t.expect(PlayerData.TEMPLATE.tutorialRewarded).toBe(false)
				t.expect(PlayerData.VERSION).toBe(3)
				local old = data()
				old.tutorialDone = true
				t.expect(PlayerData.claimTutorialReward(PlayerData.migrate(old))).toBe(true)
			end
		)

		t.it("is claimed once, even by a player who skipped first", function()
			local player = data()
			t.expect(PlayerData.markTutorialDone(player)).toBe(true) -- Skip
			t.expect(player.tutorialRewarded).toBe(false)
			t.expect(PlayerData.claimTutorialReward(player)).toBe(true) -- later, through "How to play"
			t.expect(PlayerData.claimTutorialReward(player)).toBe(false)
		end)

		t.it("is just enough EXP for level 2", function()
			local player = data()
			t.expect(Progression.addExp(player, Config.TUTORIAL.REWARD_EXP)).toBe(1)
			t.expect(player.level).toBe(2)
			t.expect(player.exp).toBe(0)
		end)
	end)

	t.describe("Tutorial analytics", function()
		local function newTelemetry(): (Telemetry.Telemetry, { any })
			local logged: { any } = {}
			return Telemetry.new({
				onboardingStep = function() end,
				custom = function(_player: any, name: string, _value: number, fields: { string })
					table.insert(logged, { name, fields })
				end,
				funnel = function(_player: any, funnel: string, session: string, step: number, name: string)
					table.insert(logged, { funnel, session, step, name })
				end,
			}),
				logged
		end

		t.it("logs the TutorialSolo funnel by lesson, then Completed", function()
			local telemetry, logged = newTelemetry()
			telemetry:tutorialStep(PLAYER, "4", 1)
			telemetry:tutorialStep(PLAYER, "4", #Telemetry.TUTORIAL_STEPS)
			t.expect(logged).toEqual({ { "TutorialSolo", "4", 1, "Lesson1" }, { "TutorialSolo", "4", 8, "Completed" } })
			t.expect(#Telemetry.TUTORIAL_STEPS).toBe(#Tutorial.LESSONS + 1)
		end)

		t.it("says which lesson a skip was in", function()
			local telemetry, logged = newTelemetry()
			telemetry:tutorialSkipped(PLAYER, 3)
			t.expect(logged).toEqual({ { "TutorialSkipped", { "Lesson3" } } })
		end)
	end)
end
