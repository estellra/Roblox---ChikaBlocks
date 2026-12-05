--!strict
-- The PVP tutorial (docs/PHASE7.md, M33): six lessons played as one run against Blocky, a practice opponent that
-- plays on the server. Lessons 1 to 5 each teach one rule on a prepared board with a fixed tray and no clock; lesson 6
-- is a match as long as a real one against a slow Blocky. Shared so the server deals and judges exactly what the client
-- words and points at; the server decides (PvpTutorialRuns). To change a lesson, edit it here; tests/PvpTutorial.spec
-- checks that every one still teaches what it says.
--
-- Every number the player reads comes from Config (the text functions take the config to read, so a test can change
-- the numbers and see the words follow). Nothing here may say "3:00" or "8" in plain text.
local Board = require("./Board")
local Config = require("./Config")
local Pieces = require("./Pieces")

type Board = Board.Board
type Piece = Pieces.Piece

-- When a lesson is passed:
--   "clear"       a move clears a line
--   "attack"      a move sends garbage (two lines or more at once)
--   "garbageIn"   garbage enters the board (after the last piece of the tray)
--   "blocked"     an attack empties the player's garbage queue
--   "stuck"       nothing fits any more
--   "match"       never by a move: the match ends when its clock runs out
export type Goal = "clear" | "attack" | "garbageIn" | "blocked" | "stuck" | "match"

-- A move: a tray slot and the board cell for the piece's top left corner.
export type Move = { slot: number, x: number, y: number }

export type Lesson = {
	copyKey: string, -- which words the bubble shows
	rows: { string }?, -- the board, top row first: "#" filled, "G" garbage; nil for the match
	tray: { string }?, -- piece ids by slot; nil for the match
	pending: { number }?, -- garbage already waiting on the player (side codes, nearest first)
	comboStart: number?, -- the combo the player starts with
	stuckTray: { string }?, -- what is dealt when the player gets stuck (default: the lesson's tray)
	goal: Goal,
	hints: { Move }?, -- suggested moves, in order
	script: { Move }?, -- Blocky's moves on its own board (a copy of the lesson's), one every botSeconds
	botSeconds: number?,
}

-- "next": the lesson is passed (the next board waits for the player's Next); "retry": it starts over; "done": the
-- tutorial is complete.
export type Step = "next" | "retry" | "done"

-- What one of the player's moves did, as the server worked it out (refill and stuck included).
export type MoveFacts = {
	lines: number, -- lines cleared that count (junk lines left out)
	attack: number,
	cancelled: number, -- of the attack, garbage taken off the player's own queue
	garbageIn: number, -- garbage lines that entered the board after it
	refilled: boolean, -- the tray ran out and was dealt again
	stuck: boolean, -- nothing fitted afterwards: the board was unstuck
	pending: number, -- garbage left waiting on the player afterwards
}

-- The words the bubble shows: what is being taught and, in a sentence or two, what to do or what happened.
export type Copy = { title: string, body: string }

-- The numbers the text reads: Config, or a copy of it with other numbers (tests).
export type Numbers = any

local SIZE = Config.GRID_SIZE
local FILLED_COLOR = 4

local BLOCKY_SEAT = 2

local LESSONS: { Lesson } = {
	-- 1: two boards, the same pieces, a race for points.
	{
		copyKey = "race",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"........",
			"........",
			"##......",
			"######..",
		},
		tray = { "I2_H", "O2", "L3_1" },
		goal = "clear",
		hints = { { slot = 1, x = 6, y = 7 } },
		script = { { slot = 1, x = 6, y = 7 }, { slot = 2, x = 3, y = 4 } },
		botSeconds = 3,
	},
	-- 2: two lines at once send garbage.
	{
		copyKey = "attack",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"........",
			"##......",
			"######..",
			"######..",
		},
		tray = { "O2", "I2_H", "Dot" },
		goal = "attack",
		hints = { { slot = 1, x = 6, y = 6 } },
	},
	-- 3: garbage waiting comes in once the tray is used up, one line per set, from the side its arrow shows.
	{
		copyKey = "incoming",
		rows = {
			"........",
			"........",
			"........",
			"...##...",
			"...##...",
			"........",
			"........",
			"........",
		},
		tray = { "Dot", "I2_H", "I3_H" },
		pending = { 1 },
		goal = "garbageIn",
	},
	-- 4: an attack cancels the player's own garbage first.
	{
		copyKey = "block",
		rows = {
			"........",
			"........",
			"........",
			"........",
			"........",
			"##......",
			"######..",
			"######..",
		},
		tray = { "O2", "I2_H", "Dot" },
		pending = { 2 },
		goal = "blocked",
		hints = { { slot = 1, x = 6, y = 6 } },
	},
	-- 5: nothing fits after the dot: the middle is cleared, the combo is lost and the tray locks.
	{
		copyKey = "stuck",
		rows = {
			".######.",
			"#.####.#",
			"##.##.##",
			"###..###",
			"###..###",
			"##.##.##",
			"#.####.#",
			".######.",
		},
		tray = { "Dot", "O3", "O3" },
		stuckTray = { "O2", "I2_H", "Dot" },
		pending = { 1 },
		comboStart = 3,
		goal = "stuck",
		hints = { { slot = 1, x = 0, y = 0 } },
	},
	-- 6: a full-length match against a slow Blocky.
	{
		copyKey = "match",
		goal = "match",
	},
}

for _, lesson in LESSONS do
	for _, list in { lesson.rows, lesson.tray, lesson.pending, lesson.stuckTray } :: { { any } } do
		table.freeze(list)
	end
	for _, list in { lesson.script, lesson.hints } :: { { Move } } do
		for _, move in list do
			table.freeze(move)
		end
		table.freeze(list)
	end
	table.freeze(lesson)
end

local PvpTutorial = {}

PvpTutorial.LESSONS = table.freeze(LESSONS)
PvpTutorial.MATCH_LESSON = #LESSONS
PvpTutorial.BLOCKY_NAME = "Blocky"
PvpTutorial.BLOCKY_SEAT = BLOCKY_SEAT
-- The lessons before the match have no clock: they last this long (the HUD says "No clock").
PvpTutorial.NO_CLOCK_SECONDS = 24 * 60 * 60
-- From a lesson being failed to its fresh board ("Try again!" shows meanwhile). A passed lesson waits for the
-- player's Next instead.
PvpTutorial.SWAP_SECONDS = 1.6

local function lessonAt(index: number): Lesson
	return LESSONS[index] or error(`there is no PVP tutorial lesson {index}`)
end

-- A fresh copy of the lesson's board.
function PvpTutorial.newBoard(index: number): Board
	local board = Board.new()
	for y, row in lessonAt(index).rows or error(`lesson {index} has no board`) do
		for x = 1, #row do
			local char = string.sub(row, x, x)
			if char == "#" then
				board.cells[Board.index(x - 1, y - 1)] = FILLED_COLOR
			elseif char == "G" then
				board.cells[Board.index(x - 1, y - 1)] = Config.PVP.GARBAGE_COLOR
			end
		end
	end
	return board
end

local function piecesOf(ids: { string }): { Piece }
	local pieces = {}
	for slot, id in ids do
		pieces[slot] = Pieces.BY_ID[id] or error(`unknown piece {id}`)
	end
	return pieces
end

-- The lesson's tray.
function PvpTutorial.tray(index: number): { Piece }
	return piecesOf(lessonAt(index).tray or error(`lesson {index} has no tray`))
end

-- What is dealt when the player is stuck in the lesson (and, for the match, nil: the session deals itself).
function PvpTutorial.stuckTray(index: number): { Piece }
	local lesson = lessonAt(index)
	return piecesOf(lesson.stuckTray or lesson.tray or error(`lesson {index} has no tray`))
end

-- The setup PvpSession.fromLesson builds a side of the lesson from: the player's (seat 1) carries the lesson's
-- garbage and combo, Blocky's (seat 2) only the board and the tray.
function PvpTutorial.setup(index: number, seat: number): any
	local lesson = lessonAt(index)
	local mine = seat ~= BLOCKY_SEAT
	return {
		board = PvpTutorial.newBoard(index),
		tray = PvpTutorial.tray(index),
		pending = if mine and lesson.pending then table.clone(lesson.pending) else {},
		combo = if mine then lesson.comboStart or 0 else 0,
	}
end

-- Whether the lesson is the match (a clock, random pieces, Blocky playing for real).
function PvpTutorial.isMatch(index: number): boolean
	return lessonAt(index).goal == "match"
end

-- What a move (already made, with the refill or the unstick after it) does to lesson `index`; nil when it goes on.
function PvpTutorial.outcome(index: number, facts: MoveFacts): Step?
	local goal = lessonAt(index).goal
	if goal == "match" then
		return nil
	end
	local passed = false
	if goal == "clear" then
		passed = facts.lines > 0
	elseif goal == "attack" then
		passed = facts.attack > 0
	elseif goal == "garbageIn" then
		passed = facts.garbageIn > 0
	elseif goal == "blocked" then
		passed = facts.cancelled > 0 and facts.pending == 0
	elseif goal == "stuck" then
		passed = facts.stuck
	end
	if passed then
		return if index >= PvpTutorial.MATCH_LESSON then "done" else "next"
	end
	-- Out of pieces without the goal (the garbage has come in, or the board was unstuck): from the start.
	if facts.refilled or facts.stuck then
		return "retry"
	end
	return nil
end

-- The move the hand shows: the lesson's first hint whose piece is still in its slot and fits.
function PvpTutorial.suggestion(index: number, game: any): { slot: number, x: number, y: number, piece: Piece }?
	local hints = lessonAt(index).hints
	if not hints then
		return nil
	end
	local prepared = PvpTutorial.tray(index)
	for _, hint in hints do
		local piece = game.tray[hint.slot]
		if piece and piece == prepared[hint.slot] and game:canPlace(hint.slot, hint.x, hint.y) then
			return { slot = hint.slot, x = hint.x, y = hint.y, piece = piece }
		end
	end
	return nil
end

-- Blocky's next scripted move in a lesson, the `done`-th of its script (nil when it has none left or it doesn't fit).
function PvpTutorial.scriptedMove(index: number, done: number, game: any): Move?
	local script = lessonAt(index).script
	local move = if script then script[done + 1] else nil
	if move and game:canPlace(move.slot, move.x, move.y) then
		return move
	end
	return nil
end

-- How long Blocky waits before each scripted move.
function PvpTutorial.botSeconds(index: number): number
	return lessonAt(index).botSeconds or 0
end

local NEIGHBORS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- Blocky's move in the match: the one clearing the most lines, then the tidiest fit, then the lowest. Nil when
-- nothing fits.
function PvpTutorial.botMove(game: any): Move?
	local board = game.board
	local best: Move? = nil
	local bestValue = -math.huge
	for slot, piece in game.tray do
		if piece then
			for y = 0, SIZE - piece.height do
				for x = 0, SIZE - piece.width do
					if Board.canPlace(board, piece, x, y) then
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
						local value = (#lines.rows + #lines.cols) * 1000 + contact * 10 + y
						if value > bestValue then
							best, bestValue = { slot = slot, x = x, y = y }, value
						end
					end
				end
			end
		end
	end
	return best
end

-- Words ----------------------------------------------------------------------------------------------------------

-- "3:00"
function PvpTutorial.clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- "1st", "2nd", "3rd", "4th"…
function PvpTutorial.ordinal(n: number): string
	local lastTwo = n % 100
	local suffix = "th"
	if lastTwo < 11 or lastTwo > 13 then
		local last = n % 10
		suffix = if last == 1 then "st" elseif last == 2 then "nd" elseif last == 3 then "rd" else "th"
	end
	return `{n}{suffix}`
end

local function plural(n: number, word: string): string
	return if n == 1 then `{n} {word}` else `{n} {word}s`
end

-- "1→0 · 2→1 · 3→2 · 4+→3": garbage sent by lines cleared at once.
function PvpTutorial.attackTable(numbers: Numbers?): string
	local byLines = (numbers or Config).PVP.ATTACK_BY_LINES
	local parts = {}
	for lines, attack in byLines do
		local label = if lines == #byLines then `{lines}+` else tostring(lines)
		table.insert(parts, `{label}→{attack}`)
	end
	return table.concat(parts, " · ")
end

-- The fewest lines at once that send garbage (2 with today's table).
local function firstAttackingLines(byLines: { number }): number
	for lines, attack in byLines do
		if attack > 0 then
			return lines
		end
	end
	return #byLines
end

-- The most garbage cells a line may have and still count ("4 of 8").
local function junkLimit(numbers: Numbers): number
	return math.floor(numbers.GRID_SIZE * numbers.PVP.JUNK_LINE_GARBAGE_SHARE)
end

-- The bubble's words while lesson `index` is being played (for the match: before it starts).
function PvpTutorial.copy(index: number, numbers: Numbers?): Copy
	local n = numbers or Config
	local pvp = n.PVP
	local key = lessonAt(index).copyKey
	local name = PvpTutorial.BLOCKY_NAME
	local lines = firstAttackingLines(pvp.ATTACK_BY_LINES)
	local last = PvpTutorial.ordinal(n.PIECES_PER_SET)
	if key == "race" then
		return {
			title = "Clear a line",
			body = `Fill a whole row or column to clear it and score. The highest score after {PvpTutorial.clock(
				pvp.MATCH_SECONDS
			)} wins.`,
		}
	elseif key == "attack" then
		return {
			title = `Clear {lines} lines at once`,
			body = `Clearing {lines} lines with one piece attacks {name}. Put your piece where the hand shows.`,
		}
	elseif key == "incoming" then
		return {
			title = `Now {name} attacks you`,
			body = `The IN column shows a grey line waiting for you. Place all {n.PIECES_PER_SET} pieces and watch it arrive.`,
		}
	elseif key == "block" then
		return {
			title = "Block the next attack",
			body = `Clear {lines} lines before your {last} piece. Your attack will cancel the line waiting for you.`,
		}
	elseif key == "stuck" then
		return {
			title = "What if nothing fits?",
			body = "Place the small block where the hand shows. Your other pieces will then have no room.",
		}
	end
	return {
		title = "Practice match",
		body = `Now play a real {PvpTutorial.clock(pvp.MATCH_SECONDS)} match. Clear lines and score more than {name} to win.`,
	}
end

-- What the bubble says when a lesson is passed (it stays until the player presses Next) or starts over; nil when the
-- next lesson's own words should show at once. `passed` is the lesson just passed (for "next").
function PvpTutorial.praise(event: Step, passed: number, numbers: Numbers?): (string?, string?)
	local n = numbers or Config
	local pvp = n.PVP
	if event == "retry" then
		return "Try again!", "The board is reset. Follow the instruction once more."
	elseif event ~= "next" then
		return nil, nil
	end
	local key = lessonAt(passed).copyKey
	local name = PvpTutorial.BLOCKY_NAME
	if key == "race" then
		return "You scored points!", `{name} has a separate board and gets the same pieces as you.`
	elseif key == "attack" then
		return `You attacked {name}!`,
			`A grey garbage line is now waiting for {name}. It will push into that board and take up space.`
	elseif key == "incoming" then
		return "The garbage came in",
			`Waiting garbage enters your board after you place your {PvpTutorial.ordinal(n.PIECES_PER_SET)} piece. Each line has one hole.`
	elseif key == "block" then
		return "You blocked it!", "Your attack removed the waiting line, so nothing entered your board."
	elseif key == "stuck" then
		return "You got stuck",
			`You don't lose: the middle is cleared, but your combo (clears in a row) resets and you wait {pvp.STUCK_LOCK_SECONDS} s.`
	end
	return nil, nil
end

-- Ranked's own rules, for the panel after the tutorial.
function PvpTutorial.rankedRules(numbers: Numbers?): { string }
	local pvp = (numbers or Config).PVP
	local rating = pvp.RATING
	local hours = pvp.PAIR_WINDOW_SECONDS / 3600
	return {
		"Leaving or Forfeit is a loss.",
		`Rank points work like Elo; your first {rating.PLACEMENT_GAMES} ranked games move them most.`,
		`The same two players count for rank {plural(pvp.PAIR_RATED_LIMIT, "time")} per {hours} h.`,
		`{plural(pvp.FREE_ROTATIONS, "free rotation")} per match, no revives.`,
		`Ranked needs level {pvp.MIN_LEVEL}.`,
	}
end

-- What the panel after the match lesson says about how it went: who won and the likeliest reason.
export type MatchFacts = {
	scores: { number }, -- the player's, Blocky's
	sent: number,
	blocked: number,
	taken: number,
	stuck: number,
}

function PvpTutorial.matchSummary(facts: MatchFacts, numbers: Numbers?): (string, string)
	local pvp = (numbers or Config).PVP
	local mine, theirs = facts.scores[1], facts.scores[2]
	local name = PvpTutorial.BLOCKY_NAME
	local title = if mine > theirs then "You beat Blocky!" elseif mine < theirs then `{name} wins` else "Draw!"
	local why
	if mine == theirs then
		why = "Same score: a draw."
	elseif mine > theirs then
		why = if facts.sent > 0
			then `You won by {mine - theirs}. Your {plural(facts.sent, "garbage line")} slowed {name} down.`
			else `You won by {mine - theirs}.`
	elseif facts.stuck > 0 then
		why = `Getting stuck cost you {facts.stuck * pvp.STUCK_LOCK_SECONDS} s and your combo.`
	elseif facts.taken > facts.sent then
		why = `{plural(facts.taken, "garbage line")} came in, you sent {facts.sent}: clear 2+ lines at once.`
	else
		why = `{name} scored {theirs - mine} more: chain clears for combos.`
	end
	return title, why
end

-- The reference page: every rule of PVP with its number, from Config.
function PvpTutorial.rules(numbers: Numbers?): { { title: string, text: string } }
	local n = numbers or Config
	local pvp = n.PVP
	local points = {}
	for lines, value in n.CLEAR_POINTS do
		table.insert(points, if lines == #n.CLEAR_POINTS then `{lines}+: {value}` else `{lines}: {value}`)
	end
	return {
		{
			title = "Match",
			text = `Your own {n.GRID_SIZE}×{n.GRID_SIZE} board, a tray of {n.PIECES_PER_SET}, {PvpTutorial.clock(
				pvp.MATCH_SECONDS
			)}. Highest score wins; the same score is a draw.`,
		},
		{
			title = "Points",
			text = `As in solo: {n.SCORE_PER_CELL} per cell placed; lines at once {table.concat(points, ", ")}; combo adds ×{n.COMBO_STEP} a step and ends after {n.COMBO_GRACE_MOVES} moves without a clear; empty board +{n.BOARD_CLEAR_BONUS}.`,
		},
		{
			title = "Same pieces",
			text = "Both players draw the same sets. Pieces get harder with each set played, not with your score.",
		},
		{
			title = "Attack",
			text = `Garbage sent by lines cleared at once: {PvpTutorial.attackTable(n)}. +{pvp.ATTACK_COMBO_BONUS} when your combo after the move is {pvp.ATTACK_COMBO_FROM}+. +{pvp.ATTACK_BOARD_CLEAR_BONUS} for emptying the board.`,
		},
		{
			title = "Cancelling",
			text = "Your attack first cancels garbage waiting on you, nearest first; only the rest goes to your opponent.",
		},
		{
			title = "Garbage queue",
			text = `At most {pvp.GARBAGE_QUEUE_MAX} lines wait; attack beyond that is lost.`,
		},
		{
			title = "Garbage in",
			text = `After your {PvpTutorial.ordinal(n.PIECES_PER_SET)} piece, when the new set comes, {plural(
				pvp.GARBAGE_PER_SET,
				"line"
			)} enters. The IN column and the arrow show the side (bottom, left, right); the hole is random.`,
		},
		{
			title = "Pushes",
			text = "Garbage pushes the board one cell; whatever is pushed off the far edge is lost. Lines left full clear with no points and no combo.",
		},
		{
			title = "Junk lines",
			text = `A cleared line with more than {junkLimit(n)} of {n.GRID_SIZE} garbage cells scores nothing: no points, no combo, no attack.`,
		},
		{
			title = "Stuck",
			text = `When nothing fits: the middle {n.REVIVE_CLEAR_SIZE}×{n.REVIVE_CLEAR_SIZE} is cleared, the combo is lost, a set that fits is dealt and the tray locks for {pvp.STUCK_LOCK_SECONDS} s. Waiting garbage stays. You don't lose.`,
		},
		{
			title = "Rotation",
			text = `{plural(pvp.FREE_ROTATIONS, "free rotation")} per match; bought rotations and revives don't work in PVP.`,
		},
		{
			title = "Timing",
			text = `A move counts when the server gets it; moves more than {pvp.END_GRACE_SECONDS} s after the end are dropped.`,
		},
		{
			title = "Leaving",
			text = "Leaving, dropping out or Forfeit loses the match at once.",
		},
		{
			title = "Rank",
			text = `Elo-style points from {pvp.RATING.START}. Your first {pvp.RATING.PLACEMENT_GAMES} ranked games use K {pvp.RATING.K_PLACEMENT}, then K {pvp.RATING.K}, K {pvp.RATING.K_HIGH} from {pvp.RATING.K_HIGH_FROM}. Beating a higher-ranked player earns more. The same pair counts {plural(
				pvp.PAIR_RATED_LIMIT,
				"time"
			)} per {pvp.PAIR_WINDOW_SECONDS / 3600} h. Needs level {pvp.MIN_LEVEL}.`,
		},
	}
end

-- In-match tips for players who haven't done the tutorial: the first attack they send, the first garbage that comes
-- in, the first time they are stuck.
export type HintKind = "sent" | "garbage" | "stuck"

function PvpTutorial.matchHint(kind: HintKind, numbers: Numbers?): string
	local n = numbers or Config
	local pvp = n.PVP
	if kind == "sent" then
		return `Attack! {firstAttackingLines(pvp.ATTACK_BY_LINES)}+ lines at once send garbage`
	elseif kind == "garbage" then
		return `Garbage enters after your {PvpTutorial.ordinal(n.PIECES_PER_SET)} piece · clear to block it`
	end
	return `Stuck: middle cleared, combo lost, {pvp.STUCK_LOCK_SECONDS} s lock`
end

return table.freeze(PvpTutorial)
