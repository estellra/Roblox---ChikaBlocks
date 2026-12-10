--!strict
-- The Co-op tutorial: five lessons played as one run with a practice partner, Blocky, that plays on the server.
-- The player sits in seat 1 (tray slots 1-2) and Blocky in seat 2 (slots 3-4), as in any Co-op run. Shared so the
-- server deals and judges exactly what the client words and points at: boards, trays, what Blocky plays, when a
-- lesson is passed. The server decides (CoopRuns); to change a lesson, edit it here. tests/CoopTutorial.spec checks
-- that every one still teaches what it says.
local Board = require("./Board")
local Config = require("./Config")
local Generator = require("./Generator")
local Pieces = require("./Pieces")
local Rng = require("./Rng")

type Board = Board.Board
type Piece = Pieces.Piece

-- When a lesson is passed:
--   "ownPlaced"  both of the player's pieces are down
--   "newSet"     all four pieces are down and the next set is dealt
--   "clearRow"   a move of the player's clears a row
--   "placed"     the player places a piece
--   "score"      the team's score reaches the target
export type Goal = "ownPlaced" | "newSet" | "clearRow" | "placed" | "score"

-- A move: a tray slot and the board cell for the piece's top left corner.
export type Move = { slot: number, x: number, y: number }

export type Lesson = {
	copyKey: string, -- which text the client shows for the lesson
	rows: { string }?, -- the board, top row first ("#" is filled); nil: the lesson carries on where the last one ended
	tray: { string }?, -- piece ids by slot; nil with rows
	goal: Goal,
	script: { Move }?, -- Blocky's moves, in order (a cell that is taken gives way to the best one there is)
	waitFor: number?, -- the player may not place until Blocky has placed this slot
	hints: { Move }?, -- suggested moves for the player, in order
	botSeconds: number, -- how long after the last change Blocky waits before it moves
}

-- "next": the lesson is passed; "retry": it starts over (free play: the middle is cleared); "done": all of them.
export type Step = "next" | "retry" | "done"

export type MoveFacts = { clearedRows: { number }, refilled: boolean, awaitingSet: boolean }

local PLAYER_SEAT, PARTNER_SEAT = 1, 2
local SET_SIZE = Config.COOP.SET_SIZE
local SIZE = Config.GRID_SIZE
local FILLED_COLOR = 4

local LESSONS: { Lesson } = {
	-- 1: the tray is split; the player places their two.
	{
		copyKey = "split",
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
		tray = { "O2", "I3_H", "I2_V", "L3_1" },
		goal = "ownPlaced",
		hints = { { slot = 1, x = 2, y = 6 }, { slot = 2, x = 4, y = 7 } },
		botSeconds = 0, -- Blocky has no script here: it keeps its pieces
	},
	-- 2: a new set only comes once all four are down.
	{
		copyKey = "wait",
		goal = "newSet",
		script = { { slot = 3, x = 7, y = 6 }, { slot = 4, x = 0, y = 6 } },
		botSeconds = 2.6,
	},
	-- 3: one board and one score: Blocky nearly fills a row, the player finishes it.
	{
		copyKey = "shared",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"........",
			"........",
			"#......#",
			"###.....",
		},
		tray = { "I2_H", "O2", "I3_H", "Dot" },
		goal = "clearRow",
		script = { { slot = 3, x = 3, y = 7 } },
		waitFor = 3,
		hints = { { slot = 1, x = 6, y = 7 } },
		botSeconds = 4.2, -- the praise for the lesson before covers about half of it
	},
	-- 4: neither of the player's pieces fits until Blocky clears the middle row; the run is not over.
	{
		copyKey = "together",
		rows = {
			"###.###.",
			"#.######",
			"#####.##",
			"###..###",
			"#####.##",
			"##.#.###",
			"######.#",
			".#######",
		},
		tray = { "O2", "I3_V", "I2_H", "Dot" },
		goal = "placed",
		script = { { slot = 3, x = 3, y = 3 } },
		hints = { { slot = 2, x = 5, y = 2 } },
		botSeconds = 5.8, -- time to try the pieces and read that this is not game over
	},
	-- 5: play together with random pieces up to the target score.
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
		tray = { "T4_1", "O2", "I3_H", "L3_1" },
		goal = "score",
		botSeconds = Config.COOP_TUTORIAL.BOT_SECONDS,
	},
}

for _, lesson in LESSONS do
	if lesson.rows then
		table.freeze(lesson.rows)
	end
	if lesson.tray then
		table.freeze(lesson.tray)
	end
	for _, list in { lesson.script, lesson.hints } :: { { Move } } do
		for _, move in list do
			table.freeze(move)
		end
		table.freeze(list)
	end
	table.freeze(lesson)
end

local CoopTutorial = {}

CoopTutorial.LESSONS = table.freeze(LESSONS)
CoopTutorial.PLAYER_SEAT = PLAYER_SEAT
CoopTutorial.PARTNER_SEAT = PARTNER_SEAT
CoopTutorial.PARTNER_NAME = "Blocky"
CoopTutorial.TARGET_SCORE = Config.COOP_TUTORIAL.TARGET_SCORE

local function lessonAt(index: number): Lesson
	return LESSONS[index] or error(`there is no Co-op tutorial lesson {index}`)
end

-- The nearest lesson at or before `index` that brings its own board.
local function boardLesson(index: number): Lesson
	for i = index, 1, -1 do
		if lessonAt(i).rows then
			return lessonAt(i)
		end
	end
	error(`no board for lesson {index}`)
end

-- A fresh copy of the lesson's board.
function CoopTutorial.newBoard(index: number): Board
	local board = Board.new()
	for y, row in boardLesson(index).rows :: { string } do
		for x = 1, #row do
			if string.sub(row, x, x) == "#" then
				board.cells[Board.index(x - 1, y - 1)] = FILLED_COLOR
			end
		end
	end
	return board
end

-- The lesson's tray.
function CoopTutorial.tray(index: number): { Piece }
	local pieces = {}
	for slot, id in boardLesson(index).tray :: { string } do
		pieces[slot] = Pieces.BY_ID[id]
	end
	return pieces
end

-- The set source of a tutorial run, to be read with the run's lesson in `progress`. The first set is the first
-- lesson's. A set used up during a scripted lesson is followed by the next prepared tray, so what arrives is what
-- the next lesson plays with; free play deals random pieces with more mercy than a real run.
function CoopTutorial.newSource(progress: { lesson: number }, rng: Rng.Rng): Generator.SetSource
	local random = Generator.newSource(rng, SET_SIZE, Config.COOP_TUTORIAL.GENERATOR)
	local dealt = false
	return function(board: Board, score: number, reason: Generator.DealReason): { Piece }?
		if not dealt then
			dealt = true
			return CoopTutorial.tray(1)
		end
		if progress.lesson >= #LESSONS then
			return random(board, score, reason)
		end
		for index = progress.lesson + 1, #LESSONS do
			if lessonAt(index).tray then
				return CoopTutorial.tray(index)
			end
		end
		return random(board, score, reason)
	end
end

-- Whether the player may place in this lesson right now (in one they have to watch Blocky first).
function CoopTutorial.mayMove(index: number, tray: { any }): boolean
	local waitFor = lessonAt(index).waitFor
	return waitFor == nil or tray[waitFor] == false
end

-- How long Blocky waits after the last change before it moves.
function CoopTutorial.botSeconds(index: number): number
	return lessonAt(index).botSeconds
end

local NEIGHBORS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- How good a spot is for Blocky: lines cleared first, then how snugly the piece sits, then low on the board.
local function rate(board: Board, piece: Piece, x: number, y: number): number
	local lines = Board.previewLines(board, piece, x, y)
	local own: { [number]: boolean } = {}
	for _, cell in piece.cells do
		own[Board.index(x + cell.x, y + cell.y)] = true
	end
	local contact = 0
	for _, cell in piece.cells do
		for _, step in NEIGHBORS do
			local nx, ny = x + cell.x + step[1], y + cell.y + step[2]
			local wall = nx < 0 or ny < 0 or nx >= SIZE or ny >= SIZE
			if wall or (not own[Board.index(nx, ny)] and Board.get(board, nx, ny) ~= 0) then
				contact += 1
			end
		end
	end
	return (#lines.rows + #lines.cols) * 1000 + contact * 10 + y
end

-- The best move for `seat` among `slots`, or nil when none of them fits.
local function bestMove(coop: any, seat: number, slots: { number }): Move?
	local board = coop.session.board
	local best: Move? = nil
	local bestRating = -math.huge
	for _, slot in slots do
		local piece = coop.session.tray[slot]
		if piece and coop:mayPlace(seat, slot) then
			for y = 0, SIZE - piece.height do
				for x = 0, SIZE - piece.width do
					if coop:canPlace(seat, slot, x, y) then
						local rating = rate(board, piece, x, y)
						if rating > bestRating then
							best, bestRating = { slot = slot, x = x, y = y }, rating
						end
					end
				end
			end
		end
	end
	return best
end

local function piecesOf(coop: any, seat: number): ({ number }, number)
	local slots, count = {}, 0
	local perSeat = SET_SIZE // 2
	for i = 1, perSeat do
		local slot = (seat - 1) * perSeat + i
		table.insert(slots, slot)
		if coop.session.tray[slot] then
			count += 1
		end
	end
	return slots, count
end

-- What a bot partner in `seat` plays in free play, or nil when it waits: it leaves the other player the first go
-- and answers each of their pieces, unless they have nothing that fits. Also the practice partner outside the
-- tutorial (CoopService).
function CoopTutorial.freePlayMove(coop: any, seat: number): Move?
	local slots, mine = piecesOf(coop, seat)
	local _, theirs = piecesOf(coop, 3 - seat)
	if mine > theirs or not coop:hasMove(3 - seat) then
		return bestMove(coop, seat, slots)
	end
	return nil
end

-- What Blocky plays now in lesson `index`, or nil when it waits. `coop` is the run's CoopSession.
function CoopTutorial.botMove(index: number, coop: any): Move?
	local lesson = lessonAt(index)
	if lesson.goal == "score" then
		return CoopTutorial.freePlayMove(coop, PARTNER_SEAT)
	end
	for _, move in lesson.script or {} do
		if coop.session.tray[move.slot] then
			if coop:canPlace(PARTNER_SEAT, move.slot, move.x, move.y) then
				return move
			end
			return bestMove(coop, PARTNER_SEAT, { move.slot })
		end
	end
	return nil
end

-- What a move (already made on `coop`) does to lesson `index`; nil when it goes on.
function CoopTutorial.outcome(index: number, seat: number, result: MoveFacts, coop: any): Step?
	local goal = lessonAt(index).goal
	local tray = coop.session.tray
	if goal == "score" then
		if coop.session.score >= CoopTutorial.TARGET_SCORE then
			return "done"
		end
	elseif goal == "ownPlaced" then
		if tray[1] == false and tray[2] == false then
			return "next"
		end
	elseif goal == "newSet" then
		if result.refilled or result.awaitingSet then
			return "next"
		end
	elseif goal == "clearRow" then
		if seat == PLAYER_SEAT then
			if #result.clearedRows > 0 then
				return "next"
			elseif not coop:hasMove(PLAYER_SEAT) then
				return "retry" -- the row was left unfinished and there is nothing left to finish it with
			end
		end
	elseif goal == "placed" then
		if seat == PLAYER_SEAT then
			return "next"
		end
	end
	return if coop.session.isOver then "retry" else nil
end

return table.freeze(CoopTutorial)
