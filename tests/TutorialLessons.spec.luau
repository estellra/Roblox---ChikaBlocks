--!strict
-- The seven lessons: well formed, solvable with their own trays, and goalMet for each kind of goal.
local Board = require("../src/shared/Board")
local Config = require("../src/shared/Config")
local GameSession = require("../src/shared/GameSession")
local Generator = require("../src/shared/Generator")
local Pieces = require("../src/shared/Pieces")
local TestKit = require("./TestKit")
local Tutorial = require("../src/shared/Tutorial")

local SIZE = Config.GRID_SIZE

local function noSet(): { Pieces.Piece }?
	return nil
end

local function lessonSession(index: number): GameSession.GameSession
	local session = GameSession.new(noSet)
	session:resetBoard(Tutorial.newBoard(index), Tutorial.tray(index), Tutorial.canRotate(index))
	return session
end

type Move = { slot: number, x: number, y: number, turns: number }

-- Searches the lesson's tray for moves (turning pieces where the lesson allows it) that meet its goal.
local function solve(index: number): { Move }?
	local goal = Tutorial.LESSONS[index].goal
	local function search(session: GameSession.GameSession, moves: { Move }): { Move }?
		for slot = 1, Config.PIECES_PER_SET do
			for turns = 0, if Tutorial.canRotate(index) then 3 else 0 do
				for y = 0, SIZE - 1 do
					for x = 0, SIZE - 1 do
						local try = GameSession.fromSnapshot(session:snapshot(), noSet)
						for _ = 1, turns do
							try:rotate(slot, 0)
						end
						local before = { unlocked = table.clone(try.unlocked) }
						local result = try:place(slot, x, y)
						if not result then
							continue
						end
						local nextMoves = table.clone(moves)
						table.insert(nextMoves, { slot = slot, x = x, y = y, turns = turns })
						if Tutorial.goalMet(goal, before, result, try) then
							return nextMoves
						end
						-- Only follow moves that clear: every lesson with more than one move is made of clears.
						if #result.clearedRows + #result.clearedCols > 0 then
							local found = search(try, nextMoves)
							if found then
								return found
							end
						end
					end
				end
			end
		end
		return nil
	end
	return search(lessonSession(index), {})
end

local function result(fields: { [string]: any }): any
	local base: { [string]: any } = { slot = 1, clearedRows = {}, clearedCols = {}, combo = 0, boardCleared = false }
	for key, value in fields do
		base[key] = value
	end
	return base
end

return function(t: TestKit.TestKit)
	t.describe("Tutorial lessons", function()
		t.it("has seven lessons ending in free play to the target score", function()
			t.expect(#Tutorial.LESSONS).toBe(7)
			local kinds = {}
			for i, lesson in Tutorial.LESSONS do
				kinds[i] = lesson.goal.kind
			end
			t.expect(kinds).toEqual({ "rows", "cols", "lines", "combo", "rotated", "boardCleared", "score" })
			t.expect(Tutorial.TARGET_SCORE).toBe(1000)
			t.expect(Config.TUTORIAL.REWARD_EXP).toBe(100)
			t.expect((Tutorial.LESSONS[7].goal :: any).count).toBe(Tutorial.TARGET_SCORE)
		end)

		t.it("lays out every lesson as an 8x8 board with no full line and a tray of real pieces", function()
			for index, lesson in Tutorial.LESSONS do
				t.expect(#lesson.rows).toBe(SIZE)
				for _, row in lesson.rows do
					t.expect(#row).toBe(SIZE)
					t.expect(string.match(row, "^[#%.]+$") ~= nil).toBe(true)
				end
				t.expect(Board.findCompleteLines(Tutorial.newBoard(index))).toEqual({ rows = {}, cols = {} })
				t.expect(#lesson.tray).toBe(Config.PIECES_PER_SET)
				for _, id in lesson.tray do
					t.expect(Pieces.BY_ID[id] ~= nil).toBe(true)
				end
				t.expect(#lesson.copyKey > 0).toBe(true)
				t.expect(lessonSession(index).isOver).toBe(false)
			end
		end)

		t.it("lets the whole tray of every lesson be placed", function()
			for index, _ in Tutorial.LESSONS do
				local tray = Tutorial.tray(index)
				if index == 5 then
					tray[1] = Pieces.rotateCW(tray[1]) -- the long bar only fits turned
				end
				t.expect(Generator.isSetSolvable(Tutorial.newBoard(index), tray)).toBe(true)
			end
		end)

		t.it("can meet the goal of lessons 1 to 6 with their own trays", function()
			local movesNeeded = { 1, 1, 1, 3, 1, 3 }
			for index = 1, 6 do
				local moves = solve(index)
				assert(moves, `lesson {index} cannot be solved`)
				t.expect(#moves).toBe(movesNeeded[index])
			end
		end)

		t.it("points every hint at a move that meets the goal or builds toward it", function()
			for index, lesson in Tutorial.LESSONS do
				local hint = lesson.hint
				if not hint then
					continue
				end
				local session = lessonSession(index)
				for _ = 1, hint.turns or 0 do
					t.expect(session:rotate(hint.slot, 0) ~= nil).toBe(true)
				end
				local before = { unlocked = table.clone(session.unlocked) }
				local placed = session:place(hint.slot, hint.x, hint.y)
				assert(placed, `lesson {index}'s hint cannot be placed`)
				if lesson.goal.kind ~= "combo" then
					t.expect(Tutorial.goalMet(lesson.goal, before, placed, session)).toBe(true)
				else
					t.expect(placed.combo).toBe(1)
				end
				t.expect(placed.boardCleared).toBe(false)
			end
		end)

		t.it("fits the rotate lesson's long bar nowhere until it is turned", function()
			local board = Tutorial.newBoard(5)
			local bar = Tutorial.tray(5)[1]
			t.expect(Board.hasAnyPlacement(board, bar)).toBe(false)
			t.expect(Board.hasAnyPlacement(board, Pieces.rotateCW(bar))).toBe(true)
		end)

		t.it("allows rotating from the lesson that teaches it", function()
			local allowed = {}
			for index = 1, 7 do
				allowed[index] = Tutorial.canRotate(index)
			end
			t.expect(allowed).toEqual({ false, false, false, false, true, true, true })
		end)

		t.it("meets a rows, cols or lines goal by what one move cleared", function()
			local before = { unlocked = { false, false, false } }
			local session = { score = 0 }
			local row = result({ clearedRows = { 7 } })
			local col = result({ clearedCols = { 6 } })
			local both = result({ clearedRows = { 5 }, clearedCols = { 3 } })
			local none = result({})
			local function met(goal: Tutorial.Goal, move: any): boolean
				return Tutorial.goalMet(goal, before, move, session)
			end
			t.expect(met({ kind = "rows", count = 1 }, row)).toBe(true)
			t.expect(met({ kind = "rows", count = 1 }, col)).toBe(false)
			t.expect(met({ kind = "cols", count = 1 }, col)).toBe(true)
			t.expect(met({ kind = "cols", count = 1 }, row)).toBe(false)
			t.expect(met({ kind = "lines", count = 2 }, both)).toBe(true)
			t.expect(met({ kind = "lines", count = 2 }, row)).toBe(false)
			t.expect(met({ kind = "lines", count = 2 }, none)).toBe(false)
		end)

		t.it("meets the combo, rotated, board cleared and score goals", function()
			local plain = { unlocked = { false, false, false } }
			local turned = { unlocked = { false, true, false } }
			local session = { score = 999 }
			local move = result({ slot = 2, combo = 2 })
			t.expect(Tutorial.goalMet({ kind = "combo", count = 3 }, plain, move, session)).toBe(false)
			t.expect(Tutorial.goalMet({ kind = "combo", count = 3 }, plain, result({ combo = 3 }), session)).toBe(true)
			t.expect(Tutorial.goalMet({ kind = "rotated" }, plain, move, session)).toBe(false)
			t.expect(Tutorial.goalMet({ kind = "rotated" }, turned, move, session)).toBe(true)
			t.expect(Tutorial.goalMet({ kind = "rotated" }, turned, result({ slot = 1 }), session)).toBe(false)
			t.expect(Tutorial.goalMet({ kind = "boardCleared" }, plain, move, session)).toBe(false)
			t.expect(Tutorial.goalMet({ kind = "boardCleared" }, plain, result({ boardCleared = true }), session))
				.toBe(true)
			t.expect(Tutorial.goalMet({ kind = "score", count = 1000 }, plain, move, session)).toBe(false)
			t.expect(Tutorial.goalMet({ kind = "score", count = 1000 }, plain, move, { score = 1000 })).toBe(true)
		end)
	end)

	t.describe("GameSession lesson support", function()
		t.it("swaps the board and tray, keeping the score and move count and starting the combo over", function()
			local session = GameSession.new(function()
				return Tutorial.tray(1)
			end, Tutorial.newBoard(1))
			session:place(1, 3, 7)
			t.expect(session.combo.combo).toBe(1)
			session:resetBoard(Tutorial.newBoard(2), Tutorial.tray(2))
			t.expect(session.score).toBe(13)
			t.expect(session.moveCount).toBe(1)
			t.expect(session.combo.combo).toBe(0)
			t.expect(session.board.cells).toEqual(Tutorial.newBoard(2).cells)
			t.expect(session:snapshot().tray).toEqual({ "I3_V", "O2", "I2_H" })
			t.expect(session:snapshot().freeTurns).toBe(nil)
		end)

		t.it("turns for nothing after a free-turn reset, and the snapshot carries that", function()
			local session = lessonSession(5)
			t.expect(session.freeRotations).toBe(Config.FREE_ROTATIONS_PER_RUN)
			t.expect((session:rotate(1, 0) :: any).charged).toBe("free")
			t.expect((session:rotate(2, 0) :: any).charged).toBe("free")
			t.expect(session.freeRotations).toBe(Config.FREE_ROTATIONS_PER_RUN)
			local copy = GameSession.fromSnapshot(session:snapshot(), noSet)
			t.expect(copy.freeTurns).toBe(true)
		end)

		t.it("is not over while a piece fits turned and turning is free", function()
			local session = lessonSession(5)
			session:place(2, 0, 0)
			session:place(3, 3, 0)
			t.expect(session.isOver).toBe(false) -- only the long bar is left, and it must be turned
			t.expect(session:hasPlacement(1)).toBe(true)
		end)
	end)
end
