--!strict
-- What the Co-op tutorial says and points at, as pure logic so Lune can test it: the bubble's words for the lesson
-- and the moment it is at, the praise after a lesson, which move the hand shows and which of the player's slots are
-- marked as theirs. The server decides when a lesson is passed (CoopRuns); nothing here does.
-- The shared module is passed in because shared and client code sit in different places on disk and in the
-- DataModel.

export type Deps = { CoopTutorial: any }

export type Device = "pointer" | "keyboard" | "gamepad"

-- A lesson change, as CoopEvent("lesson") tells it: `lesson` is the one that starts (or starts over).
export type Step = { event: "next" | "retry" | "done", lesson: number }

-- Put the piece in `slot` with its top left corner on cell (x, y).
export type Suggestion = { slot: number, x: number, y: number, piece: any }

local CoopTutorialSync = {}

local DRAG: { [Device]: string } = {
	pointer = "Drag them in",
	keyboard = "Space · arrows · Space",
	gamepad = "A · D-pad · A",
}

-- The bubble's title and subtitle for the lesson, from the run as it is on screen (`coop` is its CoopSession).
-- Free play's title is the team's score toward the target.
function CoopTutorialSync.copy(
	deps: Deps,
	lesson: number,
	coop: any,
	device: Device,
	formatScore: (number) -> string
): (string, string)
	local CoopTutorial = deps.CoopTutorial
	local me = CoopTutorial.PLAYER_SEAT
	local name = CoopTutorial.PARTNER_NAME
	local key = CoopTutorial.LESSONS[lesson].copyKey
	if key == "split" then
		return "These 2 are yours", `{DRAG[device]} · the rest are {name}'s`
	elseif key == "wait" then
		return `Waiting for {name}…`, "New blocks after all 4 are placed"
	elseif key == "shared" then
		if not CoopTutorial.mayMove(lesson, coop.session.tray) then
			return "One board, one score", `Watch {name} build a row`
		end
		return "Finish the row!", "It scores for you both"
	elseif key == "together" then
		if not coop:hasMove(me) then
			return "Yours don't fit", `Not over: {name} can still play`
		end
		return "Room again!", "Now place a block"
	end
	local title = `Score {formatScore(coop.session.score)} / {formatScore(CoopTutorial.TARGET_SCORE)}`
	if not coop:hasMove(me) then
		return title, `Waiting for {name}…`
	end
	return title, "Play together!"
end

-- What the bubble says when the player reaches for a piece that is the partner's.
function CoopTutorialSync.refusal(deps: Deps): (string, string)
	return `That one is {deps.CoopTutorial.PARTNER_NAME}'s`, "You can only move your own"
end

-- What the bubble says for a moment when a lesson is passed or starts over; nil when the next lesson's own words
-- should show at once. `contribution` is what each seat's pieces have scored.
function CoopTutorialSync.praise(deps: Deps, step: Step, contribution: { number }): (string?, string?)
	local CoopTutorial = deps.CoopTutorial
	if step.event == "retry" then
		if step.lesson == #CoopTutorial.LESSONS then
			return "Board cleared", "Keep going!"
		end
		return "Try again!", "Same lesson, fresh board"
	elseif step.event ~= "next" then
		return nil, nil
	end
	local passed = CoopTutorial.LESSONS[step.lesson - 1].copyKey
	if passed == "wait" then
		return "A new set!", "All 4 were placed"
	elseif passed == "shared" then
		local mine = contribution[CoopTutorial.PLAYER_SEAT]
		local theirs = contribution[CoopTutorial.PARTNER_SEAT]
		return "Team points!", `You {mine} · {CoopTutorial.PARTNER_NAME} {theirs}`
	elseif passed == "together" then
		return "Saved!", "You only lose together"
	end
	return nil, nil
end

-- The move the hand shows: the lesson's first hint whose piece is still in the tray and fits, once the player may
-- move.
function CoopTutorialSync.suggestion(deps: Deps, lesson: number, coop: any): Suggestion?
	local CoopTutorial = deps.CoopTutorial
	local info = CoopTutorial.LESSONS[lesson]
	if not info.hints or not CoopTutorial.mayMove(lesson, coop.session.tray) then
		return nil
	end
	local prepared = CoopTutorial.tray(lesson)
	for _, hint in info.hints do
		local piece = coop.session.tray[hint.slot]
		if
			piece
			and piece == prepared[hint.slot]
			and coop:canPlace(CoopTutorial.PLAYER_SEAT, hint.slot, hint.x, hint.y)
		then
			return { slot = hint.slot, x = hint.x, y = hint.y, piece = piece }
		end
	end
	return nil
end

-- The player's slots to outline as theirs, while the lesson about the split tray runs.
function CoopTutorialSync.markedSlots(deps: Deps, lesson: number): { number }?
	if deps.CoopTutorial.LESSONS[lesson].copyKey == "split" then
		return { 1, 2 }
	end
	return nil
end

-- The rules the tutorial only tells, on its last panel.
function CoopTutorialSync.closingNote(afkSeconds: number): string
	return `Leaving a run locks its Co-op score. If your partner is idle for {afkSeconds} s while you're stuck, you can Take over. Rotations are each player's own.`
end

return CoopTutorialSync
