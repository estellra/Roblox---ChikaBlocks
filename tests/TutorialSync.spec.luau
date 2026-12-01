--!strict
-- The client's side of the tutorial (TutorialSync), and a lockstep with the real server: a client copy that
-- predicts each move and loads each lesson stays identical to GameRuns' run through the whole tutorial.
local GameRuns = require("../src/server/GameRuns")
local GameSession = require("../src/shared/GameSession")
local Generator = require("../src/shared/Generator")
local Pieces = require("../src/shared/Pieces")
local Rng = require("../src/shared/Rng")
local TestKit = require("./TestKit")
local Tutorial = require("../src/shared/Tutorial")
local TutorialSync = require("../src/client/Util/TutorialSync")

local deps: TutorialSync.Deps = { Tutorial = Tutorial, Pieces = Pieces }
local PLAYER = "player-1"

local function noSet(): { Pieces.Piece }?
	return nil
end

-- A client playing a tutorial run against a GameRuns of its own, the way GameController does.
local function newClient()
	local now = 0
	local runs = GameRuns.new({
		GameSession = GameSession,
		Generator = Generator,
		Rng = Rng,
		Tutorial = Tutorial,
		clock = function(): number
			return now
		end,
		newSeed = function(): number
			return 7
		end,
	})
	local state = runs:start(PLAYER, "tutorial") :: GameRuns.RunState
	local client = {
		runs = runs,
		runId = state.runId,
		session = GameSession.fromSnapshot(state.session, noSet),
		lesson = 1,
		done = false,
		events = {} :: { string },
	}
	function client.rotate(slot: number)
		now += 1
		assert(client.session:rotate(slot, 0), "the client could not turn the piece")
		local outcome = runs:rotate(PLAYER, client.runId, client.session.moveCount, slot, 0)
		assert(outcome.kind == "accepted", "the server refused the turn")
	end
	function client.play(slot: number, x: number, y: number)
		now += 1
		local moveIndex = client.session.moveCount
		local before = { unlocked = table.clone(client.session.unlocked) }
		local result = client.session:place(slot, x, y)
		assert(result, "the client could not place the piece")
		local expected = TutorialSync.expectsStep(deps, client.lesson, before, result, client.session)
		local outcome = runs:place(PLAYER, client.runId, moveIndex, slot, x, y) :: any
		assert(outcome.kind == "accepted", `the server did not accept the move: {outcome.kind}`)
		assert(outcome.score == client.session.score, "scores differ")
		local step = outcome.tutorial
		assert(expected == (step ~= nil), `the client expected a step: {expected}, lesson {client.lesson}`)
		if step then
			table.insert(client.events, `{step.event} {step.lesson}`)
			client.lesson = step.lesson
			if step.event == "done" then
				client.done = true
			else
				assert(TutorialSync.apply(deps, client.session, step, outcome.set), "the step could not be applied")
			end
		elseif outcome.set then
			local pieces = {}
			for i, id in outcome.set do
				pieces[i] = Pieces.BY_ID[id]
			end
			assert(client.session:receiveSet(pieces), "the set was not expected")
		end
	end
	function client.matches(t: TestKit.TestKit)
		local server = (runs:peek(PLAYER) :: GameRuns.RunState).session
		local mine = client.session:snapshot()
		t.expect(mine.cells).toEqual(server.cells)
		t.expect(mine.tray).toEqual(server.tray)
		t.expect(mine.unlocked).toEqual(server.unlocked)
		t.expect(mine.score).toBe(server.score)
		t.expect(mine.combo).toBe(server.combo)
		t.expect(mine.moveCount).toBe(server.moveCount)
		t.expect(mine.freeTurns).toBe(server.freeTurns)
		if not client.done then
			t.expect(mine.isOver).toBe(server.isOver)
		end
	end
	return client
end

-- Follows the hints through the lessons that have one, as a new player would.
local function followHint(client: any)
	local suggestion = TutorialSync.suggestion(deps, client.lesson, client.session)
	assert(suggestion, `no hint in lesson {client.lesson}`)
	if suggestion.kind == "turn" then
		client.rotate(suggestion.slot)
		suggestion = TutorialSync.suggestion(deps, client.lesson, client.session)
		assert(suggestion and suggestion.kind == "drag", "no drag hint after turning")
	end
	local move = suggestion :: any
	client.play(move.slot, move.x, move.y)
end

-- The first move that fits, as the pieces lie.
local function anyMove(session: GameSession.GameSession): (number, number, number)
	for slot = 1, session.setSize do
		for y = 0, 7 do
			for x = 0, 7 do
				if session:canPlace(slot, x, y) then
					return slot, x, y
				end
			end
		end
	end
	error("nothing fits as it lies")
end

return function(t: TestKit.TestKit)
	t.describe("TutorialSync", function()
		t.it("keeps the client in step with the server through every lesson to the end", function()
			local client = newClient()
			followHint(client)
			client.matches(t)
			followHint(client)
			followHint(client)
			followHint(client) -- lesson 4's hint is its first clear
			client.play(2, 5, 6)
			client.play(3, 0, 7)
			client.matches(t)
			followHint(client)
			client.matches(t)
			client.play(1, 0, 4)
			client.play(2, 5, 5)
			client.play(3, 6, 6)
			client.matches(t)
			t.expect(client.events).toEqual({ "next 2", "next 3", "next 4", "next 5", "next 6", "next 7" })

			-- Free play, a move at a time, until done.
			for _ = 1, 400 do
				if client.done then
					break
				end
				client.play(anyMove(client.session))
				client.matches(t)
			end
			t.expect(client.done).toBe(true)
			t.expect(client.events[#client.events]).toBe("done 7")
		end)

		t.it("stays in step when a lesson starts over", function()
			local client = newClient()
			client.play(1, 0, 0)
			client.play(2, 0, 1)
			client.play(3, 3, 0)
			t.expect(client.events).toEqual({ "retry 1" })
			client.matches(t)
		end)

		t.it("refuses a step without a full board and tray", function()
			local client = newClient()
			local before = client.session:snapshot()
			local set = { "I3_V", "O2", "I2_H" }
			local board = Tutorial.newBoard(2).cells
			t.expect(TutorialSync.apply(deps, client.session, { lesson = 2, event = "next" }, set)).toBe(false)
			t.expect(TutorialSync.apply(deps, client.session, { lesson = 2, event = "next", board = { 1 } }, set))
				.toBe(false)
			t.expect(TutorialSync.apply(deps, client.session, { lesson = 2, event = "next", board = board }, nil))
				.toBe(false)
			t.expect(TutorialSync.apply(deps, client.session, { lesson = 2, event = "next", board = board }, { "O2" }))
				.toBe(false)
			t.expect(
				TutorialSync.apply(
					deps,
					client.session,
					{ lesson = 2, event = "next", board = board },
					{ "O2", "O2", "nope" }
				)
			).toBe(false)
			t.expect(client.session:snapshot()).toEqual(before)
		end)

		t.it("hints only while the lesson's board is untouched, and only where there is a hint", function()
			local client = newClient()
			t.expect(TutorialSync.suggestion(deps, 1, client.session))
				.toEqual({ kind = "drag", slot = 1, piece = Pieces.BY_ID.I3_H, x = 3, y = 7 })
			client.play(2, 0, 0)
			t.expect(TutorialSync.suggestion(deps, 1, client.session)).toBe(nil)
			for _, lesson in { 6, 7 } do
				local session = GameSession.new(noSet)
				session:resetBoard(Tutorial.newBoard(lesson), Tutorial.tray(lesson), true)
				t.expect(TutorialSync.suggestion(deps, lesson, session)).toBe(nil)
			end
		end)

		t.it("asks for another turn when the piece has been turned past the one the hint needs", function()
			local session = GameSession.new(noSet)
			session:resetBoard(Tutorial.newBoard(5), Tutorial.tray(5), true)
			t.expect(TutorialSync.suggestion(deps, 5, session)).toEqual({ kind = "turn", slot = 1 })
			session:rotate(1, 0)
			t.expect((TutorialSync.suggestion(deps, 5, session) :: any).kind).toBe("drag")
			session:rotate(1, 0)
			t.expect((TutorialSync.suggestion(deps, 5, session) :: any).kind).toBe("turn")
		end)

		t.it("has card text for every lesson on every device, and praise for every pass", function()
			for lesson = 1, #Tutorial.LESSONS do
				for _, device in { "pointer", "keyboard", "gamepad" } :: { TutorialSync.Device } do
					local title, subtitle = TutorialSync.copy(deps, lesson, device)
					t.expect(#title > 0 and #subtitle > 0).toBe(true)
				end
				t.expect(#(TutorialSync.flash(deps, { lesson = lesson, event = "retry" })) > 0).toBe(true)
				if lesson > 1 then
					t.expect(#(TutorialSync.flash(deps, { lesson = lesson, event = "next" })) > 0).toBe(true)
				end
			end
			t.expect((TutorialSync.flash(deps, { lesson = 7, event = "retry" }))).toBe("Board cleared")
			t.expect((TutorialSync.flash(deps, { lesson = 2, event = "retry" }))).toBe("Try again!")
		end)
	end)
end
