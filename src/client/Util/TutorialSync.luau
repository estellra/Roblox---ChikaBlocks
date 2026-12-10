--!strict
-- The client's side of the solo tutorial, as pure logic so Lune can test it against the server: loading the lesson
-- a move led to, which move the hint should show right now, and what the card says on each kind of device. The
-- server decides when a lesson is passed (GameRuns); nothing here does.
-- The shared modules are passed in because shared and client code sit in different places on disk and in the
-- DataModel.

export type Deps = { Tutorial: any, Pieces: any }

export type Device = "pointer" | "keyboard" | "gamepad"

-- What MoveResult carries when a move changed the lesson (see GameRuns.TutorialStep).
export type Step = { lesson: number, event: "next" | "retry" | "done", board: { number }? }

-- "turn": the piece in `slot` needs turning first. "drag": put it with its top-left corner on cell (x, y).
export type Suggestion =
	{ kind: "turn", slot: number }
	| { kind: "drag", slot: number, piece: any, x: number, y: number }

local TutorialSync = {}

-- Whether the server will answer this move with a step. The client asks right after predicting the move, with the
-- slots that had been turned before it, and holds the tray until the answer: the server has moved on by then, and a
-- second move made in between would be played on a board the client doesn't have yet.
function TutorialSync.expectsStep(
	deps: Deps,
	lesson: number,
	before: { unlocked: { boolean } },
	result: any,
	session: any
): boolean
	if deps.Tutorial.goalMet(deps.Tutorial.LESSONS[lesson].goal, before, result, session) then
		return true
	end
	if lesson == #deps.Tutorial.LESSONS then
		return result.isOver -- free play only restarts when nothing fits
	end
	return result.isOver or result.awaitingSet
end

-- Loads the board and tray of a "next" or "retry" step into the client's session, as the server did into its own:
-- the score and the move count stay, the combo starts over. False (and nothing changes) when the message doesn't
-- carry a full board and tray, so the caller asks for the full state.
function TutorialSync.apply(deps: Deps, session: any, step: Step, set: { string }?): boolean
	local cells = step.board
	if not cells or #cells ~= #session.board.cells or not set or #set ~= session.setSize then
		return false
	end
	local pieces = {}
	for i, id in set do
		local piece = deps.Pieces.BY_ID[id]
		if not piece then
			return false
		end
		pieces[i] = piece
	end
	session:resetBoard({ cells = table.clone(cells) }, pieces, deps.Tutorial.canRotate(step.lesson))
	return true
end

-- The move to point at: only while the lesson's board is still untouched, and only for lessons with a hint.
function TutorialSync.suggestion(deps: Deps, lesson: number, session: any): Suggestion?
	local info = deps.Tutorial.LESSONS[lesson]
	local hint = info and info.hint
	if not hint then
		return nil
	end
	local start = deps.Tutorial.newBoard(lesson).cells
	for index, value in session.board.cells do
		if (value ~= 0) ~= (start[index] ~= 0) then
			return nil
		end
	end
	local piece = session.tray[hint.slot]
	if not piece then
		return nil
	end
	local wanted = deps.Pieces.BY_ID[info.tray[hint.slot]]
	for _ = 1, hint.turns or 0 do
		wanted = deps.Pieces.rotateCW(wanted)
	end
	if piece ~= wanted then
		return { kind = "turn", slot = hint.slot }
	end
	return { kind = "drag", slot = hint.slot, piece = piece, x = hint.x, y = hint.y }
end

type Text = { title: string, subtitle: string }

local COPY: { [string]: { [Device]: Text } } = {
	row = {
		pointer = { title = "Drag the block", subtitle = "to fill the row!" },
		keyboard = { title = "Fill the row", subtitle = "Space · arrows · Space" },
		gamepad = { title = "Fill the row", subtitle = "A · D-pad · A" },
	},
	column = {
		pointer = { title = "Columns too!", subtitle = "Drag it to fill the column" },
		keyboard = { title = "Columns too!", subtitle = "Fill the column" },
		gamepad = { title = "Columns too!", subtitle = "Fill the column" },
	},
	multi = {
		pointer = { title = "Two at once", subtitle = "Fill a row and a column" },
		keyboard = { title = "Two at once", subtitle = "Fill a row and a column" },
		gamepad = { title = "Two at once", subtitle = "Fill a row and a column" },
	},
	combo = {
		pointer = { title = "Build a combo", subtitle = "Clear 3 times in a row" },
		keyboard = { title = "Build a combo", subtitle = "Clear 3 times in a row" },
		gamepad = { title = "Build a combo", subtitle = "Clear 3 times in a row" },
	},
	rotate = {
		pointer = { title = "Turn the block", subtitle = "Press the arrow, then place it" },
		keyboard = { title = "Turn the block", subtitle = "R turns, then place it" },
		gamepad = { title = "Turn the block", subtitle = "Y turns, then place it" },
	},
	empty = {
		pointer = { title = "Empty the board!", subtitle = "Use all three blocks" },
		keyboard = { title = "Empty the board!", subtitle = "Use all three blocks" },
		gamepad = { title = "Empty the board!", subtitle = "Use all three blocks" },
	},
	-- Free play's title is the score (progressText).
	free = {
		pointer = { title = "Free play", subtitle = "Real runs end when none fit" },
		keyboard = { title = "Free play", subtitle = "Real runs end when none fit" },
		gamepad = { title = "Free play", subtitle = "Real runs end when none fit" },
	},
}

local PRAISE: { [string]: Text } = {
	row = { title = "Nice!", subtitle = "Full rows clear" },
	column = { title = "Nice!", subtitle = "Full columns clear too" },
	multi = { title = "Great!", subtitle = "More lines, more points" },
	combo = { title = "Combo!", subtitle = "Combos multiply points" },
	rotate = { title = "Well turned!", subtitle = "Turning can save a run" },
	empty = { title = "Spotless!", subtitle = "An empty board pays big" },
}

-- The card's title and subtitle for a lesson.
function TutorialSync.copy(deps: Deps, lesson: number, device: Device): (string, string)
	local text = COPY[deps.Tutorial.LESSONS[lesson].copyKey][device]
	return text.title, text.subtitle
end

-- What the card says for a moment when a lesson is passed or starts over.
function TutorialSync.flash(deps: Deps, step: Step): (string, string)
	local last = #deps.Tutorial.LESSONS
	if step.event == "retry" then
		if step.lesson == last then
			return "Board cleared", "Keep going!"
		end
		return "Try again!", "Same lesson, fresh board"
	end
	local passed = if step.event == "done" then step.lesson else step.lesson - 1
	local text = PRAISE[deps.Tutorial.LESSONS[passed].copyKey]
	if not text then
		return "Nice!", ""
	end
	return text.title, text.subtitle
end

return TutorialSync
