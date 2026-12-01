--!strict
-- The client's side of the Co-op tutorial: a client copy (CoopSync) fed what the server (CoopRuns) sends stays the
-- same through every lesson, and what the bubble says and the hand shows (CoopTutorialSync) follows the lesson.
local Config = require("../src/shared/Config")
local CoopRuns = require("../src/server/CoopRuns")
local CoopSession = require("../src/shared/CoopSession")
local CoopSync = require("../src/client/Util/CoopSync")
local CoopTutorial = require("../src/shared/CoopTutorial")
local CoopTutorialSync = require("../src/client/Util/CoopTutorialSync")
local Pieces = require("../src/shared/Pieces")
local Rng = require("../src/shared/Rng")
local TestKit = require("./TestKit")

local SIZE = Config.GRID_SIZE
local ME, BLOCKY = "me", "blocky"
local DEPS: CoopTutorialSync.Deps = { CoopTutorial = CoopTutorial }

type Game = {
	runs: CoopRuns.CoopRuns,
	client: CoopSync.CoopSync,
	advance: (seconds: number) -> (),
	moveId: number,
	steps: { any },
}

local function newGame(seed: number): Game
	local now = 0
	local nextSeed = seed
	local runs = CoopRuns.new({
		CoopSession = CoopSession,
		CoopTutorial = CoopTutorial,
		Rng = Rng,
		clock = function(): number
			return now
		end,
		newSeed = function(): number
			nextSeed += 1
			return nextSeed
		end,
		afkSeconds = Config.COOP.AFK_SECONDS,
	})
	local states = assert(runs:startTutorial({ id = 1, players = { ME, BLOCKY }, present = { true, true } }))
	return {
		runs = runs,
		client = CoopSync.new({ CoopSession = CoopSession, Pieces = Pieces }, states[1]),
		advance = function(seconds: number)
			now += seconds
		end,
		moveId = 0,
		steps = {},
	}
end

local function sameAsServer(game: Game)
	local server = (game.runs:peek(ME) :: any).coop:snapshot()
	local client = game.client:session():snapshot()
	assert(game.client.runId == (game.runs:peek(ME) :: any).runId, "the run ids differ")
	assert(game.client:pendingCount() == 0, "a move is still pending")
	for _, key in { "cells", "tray" } do
		for i, value in server.game[key] do
			assert(client.game[key][i] == value, `{key}[{i}] differs`)
		end
	end
	assert(client.game.score == server.game.score, "the score differs")
	assert(client.game.combo == server.game.combo, "the combo differs")
	assert(client.contribution[1] == server.contribution[1], "the contributions differ")
	assert(client.contribution[2] == server.contribution[2], "the contributions differ")
end

-- What the server sends for an accepted move, fed to the client in order: the move, then the lesson change.
local function deliver(game: Game, outcome: any)
	local move = outcome.move
	local applied = game.client:applyMove(move)
	assert(applied.kind == "applied", `the client did not apply the move: {applied.kind}`)
	local step = outcome.step
	if step then
		table.insert(game.steps, step)
		game.client:reset(step.states[1])
	end
	sameAsServer(game)
end

local function mine(game: Game, slot: number, x: number, y: number): any
	game.advance(0.5)
	local result, moveId = game.client:place(slot, x, y)
	assert(result and moveId, "the client refused the move")
	local outcome: any = game.runs:place(ME, game.client.runId, moveId, slot, x, y)
	assert(outcome.kind == "accepted", `the server refused it: {outcome.kind}`)
	deliver(game, outcome)
	return outcome
end

local function theirs(game: Game): boolean
	game.advance(10)
	local move = game.runs:partnerMove(BLOCKY)
	if not move then
		return false
	end
	game.moveId += 1
	local outcome: any = game.runs:place(BLOCKY, move.runId, game.moveId, move.slot, move.x, move.y)
	assert(outcome.kind == "accepted", "Blocky's move was refused")
	deliver(game, outcome)
	return true
end

local function lesson(game: Game): number
	return (game.runs:summary(ME) :: any).tutorial.lesson
end

local function text(game: Game): (string, string)
	return CoopTutorialSync.copy(DEPS, lesson(game), game.client:session(), "pointer", tostring)
end

local function hint(game: Game): any
	return CoopTutorialSync.suggestion(DEPS, lesson(game), game.client:session())
end

local function followHint(game: Game): any
	local suggestion = assert(hint(game), `no hint in lesson {lesson(game)}`)
	return mine(game, suggestion.slot, suggestion.x, suggestion.y)
end

local function anyMove(game: Game): boolean
	local coop = game.client:session()
	for slot = 1, 2 do
		local piece = coop.session.tray[slot]
		if piece then
			for y = SIZE - piece.height, 0, -1 do
				for x = 0, SIZE - piece.width do
					if coop:canPlace(1, slot, x, y) then
						mine(game, slot, x, y)
						return true
					end
				end
			end
		end
	end
	return false
end

return function(t: TestKit.TestKit)
	t.describe("CoopTutorialSync", function()
		t.it("keeps the client's copy the same through every lesson, following the hints", function()
			for seed = 1, 10 do
				local game = newGame(seed)
				sameAsServer(game)

				-- 1: both own pieces, marked as the player's.
				t.expect(CoopTutorialSync.markedSlots(DEPS, 1)).toEqual({ 1, 2 })
				t.expect((text(game))).toBe("These 2 are yours")
				followHint(game)
				followHint(game)
				t.expect(lesson(game)).toBe(2)

				-- 2: nothing for the player to do.
				t.expect((text(game))).toBe("Waiting for Blocky…")
				t.expect(hint(game)).toBe(nil)
				t.expect(theirs(game)).toBe(true)
				t.expect(theirs(game)).toBe(true)
				t.expect(lesson(game)).toBe(3)

				-- 3: watch, then finish the row.
				t.expect((text(game))).toBe("One board, one score")
				t.expect(hint(game)).toBe(nil)
				theirs(game)
				t.expect((text(game))).toBe("Finish the row!")
				followHint(game)
				t.expect(lesson(game)).toBe(4)

				-- 4: nothing fits, then it does.
				t.expect((text(game))).toBe("Yours don't fit")
				t.expect(hint(game)).toBe(nil)
				theirs(game)
				t.expect((text(game))).toBe("Room again!")
				followHint(game)
				t.expect(lesson(game)).toBe(5)

				-- 5: play to the end.
				local title = text(game)
				t.expect(title).toBe(`Score {game.client:session().session.score} / {CoopTutorial.TARGET_SCORE}`)
				for _ = 1, 600 do
					local last = game.steps[#game.steps]
					if last.event == "done" then
						break
					end
					if not theirs(game) then
						assert(anyMove(game), `seed {seed}: nobody moves`)
					end
				end
				t.expect(game.steps[#game.steps].event).toBe("done")
			end
		end)

		t.it("praises each passed lesson but the first, and says when one starts over", function()
			local function praise(event: "next" | "retry" | "done", number: number): { string? }
				local title, subtitle = CoopTutorialSync.praise(DEPS, { event = event, lesson = number }, { 21, 3 })
				return { title, subtitle }
			end
			t.expect(praise("next", 2)).toEqual({})
			t.expect(praise("next", 3)).toEqual({ "A new set!", "All 4 were placed" })
			t.expect(praise("next", 4)).toEqual({ "Team points!", "You 21 · Blocky 3" })
			t.expect(praise("next", 5)).toEqual({ "Saved!", "You only lose together" })
			t.expect(praise("retry", 3)).toEqual({ "Try again!", "Same lesson, fresh board" })
			t.expect(praise("retry", 5)).toEqual({ "Board cleared", "Keep going!" })
			t.expect(praise("done", 5)).toEqual({})
		end)

		t.it("words the first lesson for the device, and the closing rules with the idle time", function()
			local game = newGame(1)
			local coop = game.client:session()
			local _, pointer = CoopTutorialSync.copy(DEPS, 1, coop, "pointer", tostring)
			local _, keyboard = CoopTutorialSync.copy(DEPS, 1, coop, "keyboard", tostring)
			local _, gamepad = CoopTutorialSync.copy(DEPS, 1, coop, "gamepad", tostring)
			t.expect(pointer).toBe("Drag them in · the rest are Blocky's")
			t.expect(keyboard).toBe("Space · arrows · Space · the rest are Blocky's")
			t.expect(gamepad).toBe("A · D-pad · A · the rest are Blocky's")
			t.expect(string.find(CoopTutorialSync.closingNote(45), "45 s", 1, true) ~= nil).toBe(true)
		end)
	end)
end
