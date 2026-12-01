--!strict
-- The solo tutorial: seven lessons played as one run, each a prepared board, a fixed tray and a goal. Shared so
-- the server deals exactly this and the client points its hints at the same cells. The server decides when a
-- goal is met (GameRuns): a met goal loads the next lesson, a used-up tray loads the same one again, and the
-- last lesson is free play up to TARGET_SCORE. To change a lesson, edit it here; tests/TutorialLessons.spec
-- checks that every one can still be solved.
local Board = require("./Board")
local Config = require("./Config")
local Pieces = require("./Pieces")

export type Goal =
	{ kind: "rows" | "cols" | "lines", count: number } -- cleared by one move
	| { kind: "combo", count: number } -- the combo reached
	| { kind: "rotated" } -- a piece placed after it was turned
	| { kind: "boardCleared" }
	| { kind: "score", count: number } -- the run's score

-- A suggested move: tray slot, the board cell for the piece's top-left corner, and how many quarter turns the
-- piece needs first.
export type Hint = { slot: number, x: number, y: number, turns: number? }

export type Lesson = {
	copyKey: string, -- which text the client shows for the lesson
	rows: { string }, -- the board, top row first; "#" is a filled cell
	tray: { string }, -- piece ids
	goal: Goal,
	hint: Hint?,
}

-- What goalMet looks at: the slots that had been turned before the move, what the move did and the score after it.
export type Before = { unlocked: { boolean } }
export type MoveFacts = {
	slot: number,
	clearedRows: { number },
	clearedCols: { number },
	combo: number,
	boardCleared: boolean,
}
export type SessionFacts = { score: number }

local FILLED_COLOR = 4
local TARGET_SCORE = Config.TUTORIAL.TARGET_SCORE

local LESSONS: { Lesson } = {
	-- 1: drag a piece into the row's gap.
	{
		copyKey = "row",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"........",
			"........",
			"#.......",
			"###...##",
		},
		tray = { "I3_H", "O2", "L3_1" },
		goal = { kind = "rows", count = 1 },
		hint = { slot = 1, x = 3, y = 7 },
	},
	-- 2: columns clear too.
	{
		copyKey = "column",
		rows = {
			"......#.",
			"......#.",
			"......#.",
			"......#.",
			"......#.",
			"........",
			"#.......",
			"##......",
		},
		tray = { "I3_V", "O2", "I2_H" },
		goal = { kind = "cols", count = 1 },
		hint = { slot = 1, x = 6, y = 5 },
	},
	-- 3: a row and a column in one move, where they cross.
	{
		copyKey = "multi",
		rows = {
			"...#....",
			"...#....",
			"...#....",
			"...#....",
			"...#....",
			"###..###",
			"........",
			"#..#...#",
		},
		tray = { "L3_1", "I2_H", "O2" },
		goal = { kind = "lines", count = 2 },
		hint = { slot = 1, x = 3, y = 5 },
	},
	-- 4: three clears in a row build the combo.
	{
		copyKey = "combo",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"#.......",
			"###..###",
			"#####...",
			"....####",
		},
		tray = { "I2_H", "I3_H", "I4_H" },
		goal = { kind = "combo", count = 3 },
		hint = { slot = 1, x = 3, y = 5 },
	},
	-- 5: the long bar fits nowhere as it lies; turned, it drops into the shaft.
	{
		copyKey = "rotate",
		rows = {
			"..#..#..",
			"..#..#..",
			"..#..#..",
			"..#..#..",
			"###.####",
			"###.####",
			"###.####",
			"##..#.##",
		},
		tray = { "I4_H", "I2_H", "Dot" },
		goal = { kind = "rotated" },
		hint = { slot = 1, x = 3, y = 4, turns = 1 },
	},
	-- 6: all three pieces, in any order, leave nothing behind.
	{
		copyKey = "empty",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"....####",
			"#####...",
			"######..",
			"######..",
		},
		tray = { "I4_H", "I3_H", "O2" },
		goal = { kind = "boardCleared" },
	},
	-- 7: free play with random pieces up to the target score.
	{
		copyKey = "free",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"........",
			"........",
			"........",
			"........",
		},
		tray = { "T4_1", "I3_H", "O2" },
		goal = { kind = "score", count = TARGET_SCORE },
	},
}

local ROTATE_LESSON = 0 -- the lesson that teaches turning; rotating is available from it on
for index, lesson in LESSONS do
	table.freeze(lesson.rows)
	table.freeze(lesson.tray)
	table.freeze(lesson.goal)
	if lesson.hint then
		table.freeze(lesson.hint)
	end
	table.freeze(lesson)
	if lesson.goal.kind == "rotated" then
		ROTATE_LESSON = index
	end
end

local Tutorial = {}

Tutorial.LESSONS = table.freeze(LESSONS)
Tutorial.TARGET_SCORE = TARGET_SCORE
-- Replaces numbers in Config.GENERATOR for the pieces dealt in free play (Generator.Overrides).
Tutorial.GENERATOR = Config.TUTORIAL.GENERATOR

-- The first lesson's hint: the opening move.
Tutorial.HINT = LESSONS[1].hint :: Hint

local function lessonAt(index: number?): Lesson
	return LESSONS[index or 1] or error(`there is no tutorial lesson {index}`)
end

-- A fresh copy of the lesson's board (lesson 1 by default).
function Tutorial.newBoard(index: number?): Board.Board
	local board = Board.new()
	for y, row in lessonAt(index).rows do
		for x = 1, #row do
			if string.sub(row, x, x) == "#" then
				board.cells[Board.index(x - 1, y - 1)] = FILLED_COLOR
			end
		end
	end
	return board
end

-- The lesson's tray (lesson 1 by default).
function Tutorial.tray(index: number?): { Pieces.Piece }
	local pieces = {}
	for i, id in lessonAt(index).tray do
		pieces[i] = Pieces.BY_ID[id]
	end
	return pieces
end

-- Whether pieces can be turned in this lesson. Turning is free there (see GameSession.resetBoard).
function Tutorial.canRotate(index: number): boolean
	return index >= ROTATE_LESSON
end

-- Whether a move met the goal. Pure: reads its arguments only.
function Tutorial.goalMet(goal: Goal, before: Before, result: MoveFacts, session: SessionFacts): boolean
	local g = goal :: any
	if g.kind == "rows" then
		return #result.clearedRows >= g.count
	elseif g.kind == "cols" then
		return #result.clearedCols >= g.count
	elseif g.kind == "lines" then
		return #result.clearedRows + #result.clearedCols >= g.count
	elseif g.kind == "combo" then
		return result.combo >= g.count
	elseif g.kind == "rotated" then
		return before.unlocked[result.slot] == true
	elseif g.kind == "boardCleared" then
		return result.boardCleared
	elseif g.kind == "score" then
		return session.score >= g.count
	end
	return false
end

return table.freeze(Tutorial)
