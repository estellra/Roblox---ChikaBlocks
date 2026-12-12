--!strict
-- The ARG's rules (PHASE10): which eggs exist, when one can be found, chapters, trigger conditions, and what a client
-- is told. Pure Luau so Lune can test it; ArgService applies it to the live profile. Server-only, like everything
-- about the ARG's story (PHASE10 decision 13).
local ArgConfig = require("./ArgConfig")
local ArgContent = require("./ArgContent")
local ArgPatterns = require("./ArgPatterns")

-- Saved in PlayerData.arg.
export type State = {
	chapter: number, -- 1..5; ENDED after the ending
	found: { [string]: number }, -- egg id -> os.time() it was found
	rotateStage: number, -- which Rotate Secret line is used, 1..3
	chapterAt: number, -- os.time() the current chapter opened
	runsInChapter: number, -- runs played since then
	tries: { [string]: number }, -- egg id -> chances rolled without a hit (chance + pityAfter)
	seenChapter: number, -- the chapter the Lobby was last entered in: its notes are no longer new
}

export type Egg = {
	chapter: number, -- the chapter it belongs to; it can't be found before
	key: boolean, -- finding it in its chapter opens the next one
	by: "server" | "client", -- who notices it; client reports go through Arg.report
	anyChapter: boolean?, -- found whatever the chapter, and without `needs` (The Third Player: a partner who qualifies is
	-- enough; only that partner needs `needs`)
	after: string?, -- another egg that must be found first, ENDING_MIN_SECONDS before
	needs: string?, -- another egg that unlocks this one: until it is found, this one neither happens nor is found
}

-- One condition of ArgConfig.EGGS[id].conditions; all must hold.
export type Condition = {
	kind: "chapter"
		| "found"
		| "hours"
		| "dates"
		| "weekdays"
		| "waitAfterChapter"
		| "runs"
		| "level"
		| "bestScore"
		| "mode"
		| "chance"
		| "cooldown"
		| "perSession",
	min: number?, -- chapter, runs, level, bestScore
	id: string?, -- found
	from: number?, -- hours: from this hour (local, 0..23) ...
	to: number?, -- ... up to, not including, this one; from > to wraps past midnight
	list: { any }?, -- dates "MM-DD", weekdays 1 (Sunday) .. 7, mode names
	seconds: number?, -- waitAfterChapter, cooldown
	p: number?, -- chance: 0..1 per try
	pityAfter: number?, -- chance: a hit for sure on this try
	max: number?, -- perSession
}

-- What a check needs besides the saved state. session is per player and per server visit, kept by ArgService.
export type Context = {
	now: number,
	offsetMinutes: number, -- the player's time zone (ArgClock); 0 until known
	level: number?,
	bestScore: number?,
	mode: string?,
	random: () -> number,
	session: { [string]: { count: number, lastAt: number } },
}

-- What the server knows when a client reports an egg (ArgReport).
export type Facts = {
	musicOff: boolean, -- the saved Music volume is 0
	visitedLobby: boolean, -- entered the Lobby during this server visit
	idleSince: number?, -- os.time() of the last move of the solo run on screen; nil when there is none
}

-- Turns of the piece being turned in a solo run, for Rotate Secret. Kept per player by ArgService.
export type Turns = { slot: number?, count: number }

-- What a client is told (ArgState): only what the current chapter needs.
export type Note = {
	id: number,
	chapter: number,
	title: string?,
	text: string,
	image: string?,
	drawing: boolean?, -- the house drawing: finding it is Chapter 03's key
	pieces: { ArgPatterns.PiecePlacement }?, -- what the drawing shows, until its image exists
}
export type ClientState = {
	chapter: number,
	lobby: boolean, -- the Lobby's door is open
	ended: boolean,
	seenChapter: number, -- notes of a later chapter are new
	notes: { Note },
	eggs: { [string]: { [string]: number } }, -- eggs the client runs now -> their thresholds
	memory: boolean, -- the Lobby offers the Pacifist game (Chapter 05)
	lobbyText: typeof(ArgContent.LOBBY)?, -- the Lobby's words, once its door is open
	keepsake: typeof(ArgConfig.KEEPSAKE_IMAGES)?, -- after the ending: the Moonlit Keepsake menu's images
	musicBox: typeof(ArgConfig.MUSIC_BOX_SFX)?, -- after the ending: the Music Box Sfx set
	house: { ArgPatterns.PiecePlacement }?, -- after the ending: the little house on that menu
}

local ENDED = 6
local OFFSET_MIN, OFFSET_MAX, OFFSET_STEP = -720, 840, 15
local MAX_EGG_ID = 32

-- The order (PHASE10 "Điều kiện kích hoạt", settled 2026-12-12): Chapter 01 is a chain, Rotate Secret -> The
-- Forgotten Move -> Silence Secret (its key). In Chapter 02 the Lobby unlocks the rest; The Third Player unlocks note
-- #11, so Chapter 03's key needs it too. The house drawing unlocks the rest of Chapter 03.
local EGGS: { [string]: Egg } = {
	rotate = { chapter = 1, key = false, by = "server" },
	forgotten_move = { chapter = 1, key = false, by = "client", needs = "rotate" },
	silence = { chapter = 1, key = true, by = "server", needs = "forgotten_move" },
	lobby = { chapter = 2, key = false, by = "client" },
	missing_player = { chapter = 2, key = true, by = "server", needs = "lobby" },
	giftcode = { chapter = 2, key = false, by = "server", needs = "lobby" },
	wrong_piece = { chapter = 2, key = false, by = "server", needs = "lobby" },
	third_player = { chapter = 2, key = false, by = "server", anyChapter = true, needs = "lobby" },
	house_drawing = { chapter = 3, key = true, by = "client", needs = "third_player" },
	board_remembers = { chapter = 3, key = false, by = "server", needs = "house_drawing" },
	river = { chapter = 4, key = true, by = "server" },
	-- Pacifist is Chapter 05's key in the story; the chapter number moves on with the ending it opens.
	pacifist = { chapter = 5, key = false, by = "server" },
	ending = { chapter = 5, key = true, by = "client", after = "pacifist" },
}

-- ARG codes by the chapter of their answer: an answer waits for the egg that unlocks that chapter's codes (the giftcode's
-- `needs` in Chapter 02, the house drawing in Chapter 03).
local CODE_NEEDS: { [number]: string } = { [2] = "lobby", [3] = "house_drawing" }

local Arg = {}

Arg.ENDED = ENDED
Arg.EGGS = table.freeze(EGGS)

function Arg.newState(now: number): State
	return {
		chapter = 1,
		found = {},
		rotateStage = 1,
		chapterAt = now,
		runsInChapter = 0,
		tries = {},
		seenChapter = 1,
	}
end

-- Moves to `chapter` (also used by the Studio debug command).
function Arg.enterChapter(state: State, chapter: number, now: number)
	local rotate = ArgConfig.EGGS.rotate
	state.chapter = chapter
	state.chapterAt = now
	state.runsInChapter = 0
	state.rotateStage = if chapter >= rotate.stage3Chapter then 3 elseif chapter >= rotate.stage2Chapter then 2 else 1
end

-- Whether egg `id` can be found now. Unknown, already found, after the ending, before its chapter, before the egg
-- that unlocks it, or before the egg it comes after: no. The ending also waits ENDING_MIN_SECONDS after Pacifist.
function Arg.canDiscover(state: State, id: string, now: number): boolean
	local egg = EGGS[id]
	if not egg or state.found[id] or state.chapter >= ENDED then
		return false
	end
	if state.chapter < egg.chapter and not egg.anyChapter then
		return false
	end
	if egg.needs and not state.found[egg.needs] and not egg.anyChapter then
		return false
	end
	if egg.after then
		local at = state.found[egg.after]
		if not at or now - at < ArgConfig.ENDING_MIN_SECONDS then
			return false
		end
	end
	return true
end

-- Records egg `id` as found. Returns whether it was, and the chapter it opened (a key found in its own chapter).
function Arg.discover(state: State, id: string, now: number): (boolean, number?)
	if not Arg.canDiscover(state, id, now) then
		return false, nil
	end
	state.found[id] = now
	local egg = EGGS[id]
	if egg.key and egg.chapter == state.chapter then
		Arg.enterChapter(state, state.chapter + 1, now)
		return true, state.chapter
	end
	return true, nil
end

-- The piece in `slot` was turned. Turning another piece starts the count again. True exactly when this piece reaches
-- `threshold` turns, so turning on past it doesn't bring the moment back.
function Arg.turned(turns: Turns, slot: number, threshold: number): boolean
	if turns.slot ~= slot then
		turns.slot, turns.count = slot, 0
	end
	turns.count += 1
	return turns.count == threshold
end

-- A piece was placed (or a new run began): no piece is being turned.
function Arg.resetTurns(turns: Turns)
	turns.slot, turns.count = nil, 0
end

-- A run ended (counts toward "runs" conditions).
function Arg.countRun(state: State)
	state.runsInChapter += 1
end

-- The time zone a client sends: whole minutes from UTC, clamped to real zones and rounded to 15 minutes. Nil for
-- anything that isn't a finite number.
function Arg.cleanOffset(value: unknown): number?
	if typeof(value) ~= "number" then
		return nil
	end
	local n = value :: number
	if n ~= n or math.abs(n) == math.huge then
		return nil
	end
	return math.round(math.clamp(n, OFFSET_MIN, OFFSET_MAX) / OFFSET_STEP) * OFFSET_STEP
end

-- The player's local date and time.
function Arg.localTime(now: number, offsetMinutes: number): { hour: number, month: number, day: number, wday: number }
	return os.date("!*t", now + offsetMinutes * 60) :: any
end

local function inHours(hour: number, from: number, to: number): boolean
	if from <= to then
		return hour >= from and hour < to
	end
	return hour >= from or hour < to -- wraps past midnight
end

-- Whether one condition holds, apart from chance (rolled last, so only real chances count toward pity).
local function holds(state: State, id: string, c: Condition, ctx: Context): boolean
	local kind = c.kind
	if kind == "chapter" then
		return state.chapter >= (c.min :: number)
	elseif kind == "found" then
		return state.found[c.id :: string] ~= nil
	elseif kind == "hours" or kind == "dates" or kind == "weekdays" then
		local t = Arg.localTime(ctx.now, ctx.offsetMinutes)
		if kind == "hours" then
			return inHours(t.hour, c.from :: number, c.to :: number)
		elseif kind == "dates" then
			return table.find(c.list :: { any }, string.format("%02d-%02d", t.month, t.day)) ~= nil
		end
		return table.find(c.list :: { any }, t.wday) ~= nil
	elseif kind == "waitAfterChapter" then
		return ctx.now - state.chapterAt >= (c.seconds :: number)
	elseif kind == "runs" then
		return state.runsInChapter >= (c.min :: number)
	elseif kind == "level" then
		return (ctx.level or 0) >= (c.min :: number)
	elseif kind == "bestScore" then
		return (ctx.bestScore or 0) >= (c.min :: number)
	elseif kind == "mode" then
		return table.find(c.list :: { any }, ctx.mode) ~= nil
	elseif kind == "cooldown" then
		local seen = ctx.session[id]
		return not seen or ctx.now - seen.lastAt >= (c.seconds :: number)
	elseif kind == "perSession" then
		local seen = ctx.session[id]
		return not seen or seen.count < (c.max :: number)
	elseif kind == "chance" then
		return true
	end
	error(`unknown ARG condition kind {kind}`)
end

-- Whether the phenomenon of egg `id` happens now: its chapter is open (and not ended), the egg that unlocks it was
-- found, and every condition in
-- ArgConfig.EGGS[id] holds (or every one of `conditions`, for tests). Rolling a chance changes state.tries; a yes is
-- remembered in ctx.session.
function Arg.check(state: State, id: string, ctx: Context, conditions: { Condition }?): boolean
	local egg = EGGS[id]
	if not egg or state.chapter >= ENDED or (state.chapter < egg.chapter and not egg.anyChapter) then
		return false
	end
	if egg.needs and not state.found[egg.needs] then
		return false
	end
	local list: { Condition } = conditions or ((ArgConfig.EGGS :: any)[id] or {}).conditions or {}
	local chance: Condition? = nil
	for _, c in list do
		if c.kind == "chance" then
			chance = c
		elseif not holds(state, id, c, ctx) then
			return false
		end
	end
	if chance then
		local tries = (state.tries[id] or 0) + 1
		if tries < (chance.pityAfter or math.huge) and ctx.random() >= (chance.p :: number) then
			state.tries[id] = tries
			return false
		end
		state.tries[id] = 0
	end
	local seen = ctx.session[id]
	ctx.session[id] = { count = if seen then seen.count + 1 else 1, lastAt = ctx.now }
	return true
end

-- A client's ArgReport. `raw` is untrusted: only a client egg's own id counts, and the server's checks for that egg
-- must pass (PHASE10 "Egg do client báo"). Returns the server's id for a believable report (nil otherwise), whether
-- it was found just now, and the chapter that opened (as Arg.discover).
-- `ctx` is needed for eggs with conditions (The Forgotten Move); without it they are refused.
function Arg.report(state: State, raw: unknown, facts: Facts, now: number, ctx: Context?): (string?, boolean, number?)
	if typeof(raw) ~= "string" or #(raw :: string) > MAX_EGG_ID then
		return nil, false
	end
	local egg = EGGS[raw :: string]
	if not egg or egg.by ~= "client" then
		return nil, false
	end
	local id: string = raw :: string
	local ok = false
	if id == "forgotten_move" then
		local idle = facts.idleSince
		ok = idle ~= nil
			and now - idle >= ArgConfig.EGGS.forgotten_move.idleSeconds
			and ctx ~= nil
			and Arg.check(state, id, ctx)
	elseif id == "lobby" then
		ok = state.chapter >= 2 and facts.musicOff
		if ok then
			state.seenChapter = state.chapter
		end
	elseif id == "house_drawing" then
		ok = state.chapter == 3 and facts.visitedLobby
	elseif id == "ending" then
		ok = true -- Arg.canDiscover waits for Pacifist and the least time after it
	end
	if not ok then
		return nil, false
	end
	return id, Arg.discover(state, id, now)
end

-- An ARG code typed on the Enter code screen (cleaned as RedeemCodes.clean does). Returns the Echo's answer in the
-- player's chapter, nil when the code isn't open yet (it must then answer like a code that doesn't exist), and the
-- eggs it found: the first open code ever (giftcode), and RIVER in Chapter 04 (its key). Nothing else is saved, so an
-- ARG code can be typed again and again.
function Arg.enterCode(state: State, code: string, now: number): (string?, { { id: string, opened: number? } })
	local line = Arg.codeAnswer(state, code)
	local found = {}
	if not line then
		return nil, found
	end
	for _, id in { "giftcode", if code == "RIVER" then "river" else nil } :: { string } do
		local isNew, opened = Arg.discover(state, id, now)
		if isNew then
			table.insert(found, { id = id, opened = opened })
		end
	end
	return line, found
end

-- What the client is told about the ARG now. Nothing of a later chapter.
function Arg.stateFor(state: State): ClientState
	local chapter = state.chapter
	local notes = {}
	for _, note in ArgContent.NOTES do
		local needs = (note :: any).needs
		if note.chapter <= chapter and (not needs or state.found[needs]) then
			local drawing = (note :: any).drawing
			table.insert(notes, {
				id = note.id,
				chapter = note.chapter,
				title = (note :: any).title,
				text = note.text,
				image = (note :: any).image,
				drawing = drawing,
				pieces = if drawing then ArgPatterns.PROMISE else nil,
			})
		end
	end
	local eggs = {}
	if chapter < ENDED then
		local move = ArgConfig.EGGS.forgotten_move
		eggs.forgotten_move = { idleSeconds = move.idleSeconds, shows = move.shows }
	end
	local ended = chapter >= ENDED
	return {
		chapter = chapter,
		lobby = chapter >= 2,
		ended = ended,
		seenChapter = state.seenChapter,
		notes = notes,
		eggs = eggs,
		memory = chapter == EGGS.pacifist.chapter,
		lobbyText = if chapter >= 2 then ArgContent.LOBBY else nil,
		keepsake = if ended then ArgConfig.KEEPSAKE_IMAGES else nil,
		musicBox = if ended then ArgConfig.MUSIC_BOX_SFX else nil,
		house = if ended then ArgPatterns.PROMISE else nil,
	}
end

-- Whether `code` (cleaned as RedeemCodes.clean does) is an ARG code, open or not.
function Arg.isCode(code: string): boolean
	return (ArgContent.CODES :: any)[code] ~= nil
end

-- The Echo's answer to an ARG code in the player's chapter, from the latest of its chapters that is open and unlocked
-- (CODE_NEEDS); nil when none is (or it isn't an ARG code).
function Arg.codeAnswer(state: State, code: string): string?
	local answers: { [number]: string }? = (ArgContent.CODES :: any)[code]
	if not answers then
		return nil
	end
	local best, answer = 0, nil
	for chapter, line in answers do
		local needs = CODE_NEEDS[chapter]
		if chapter <= state.chapter and chapter > best and (not needs or state.found[needs]) then
			best, answer = chapter, line
		end
	end
	return answer
end

-- The Rotate Secret line for the player's stage.
function Arg.rotateLine(state: State): string
	return ArgContent.ROTATE[math.clamp(state.rotateStage, 1, #ArgContent.ROTATE)]
end

-- The Board Remembers (ARG_LORE 4.9): one piece of The Forgotten as it flashes on a reset board, sometimes upside
-- down; only a fragment each time, never the whole house (MOCKUP_CH05 A5). Returns its cells and the piece's id
-- (`random() -> [0, 1)`).
function Arg.rememberedCells(random: () -> number): ({ ArgPatterns.Cell }, string)
	local flip = random() < 0.5
	local pieces = ArgPatterns.FORGOTTEN
	local piece = pieces[1 + math.floor(random() * #pieces)]
	local cells = {}
	for _, cell in piece.cells do
		table.insert(cells, { x = cell.x, y = if flip then ArgPatterns.SIZE - 1 - cell.y else cell.y })
	end
	return cells, piece.id
end

-- The Third Player (ARG_LORE 4.5): whether this player is enough for it to happen now. Found by everyone in the run,
-- whatever their chapter, but it only happens because of someone who has reached its chapter and entered the Lobby.
function Arg.thirdMay(state: State, ctx: Context): boolean
	return state.chapter >= EGGS.third_player.chapter and Arg.check(state, "third_player", ctx)
end

-- toast: the line is a notice in the corner (as from a Co-op player) rather than the Echo's line mid-screen.
export type ThirdStep = { at: number, piece: ArgPatterns.PiecePlacement?, text: string?, toast: boolean? }

-- The Third Player's play, seconds after it starts: The Forgotten piece by piece, then the waiting.
function Arg.thirdSteps(): { ThirdStep }
	local steps: { ThirdStep } = {}
	for i, piece in ArgPatterns.FORGOTTEN do
		table.insert(steps, {
			at = (i - 1) * 3,
			piece = piece,
			text = if i == 1 then ArgContent.LINES.thirdPlaced else nil,
			toast = if i == 1 then true else nil,
		})
	end
	local last = steps[#steps].at
	table.insert(steps, { at = last + 4, text = ArgContent.LINES.thirdWaiting, toast = true })
	table.insert(steps, { at = last + 10, text = ArgContent.LINES.thirdNoOne })
	return steps
end

-- The Pacifist game (ARG_LORE 4.7): a memory run that ended without one line cleared, in Chapter 05. Returns
-- whether Block Rain follows: the first time (Pacifist found now) and again later while the ending is still to come
-- (the player left Block Rain without finishing it).
function Arg.pacifist(state: State, linesCleared: number, now: number): (boolean, boolean)
	if linesCleared > 0 or state.chapter ~= EGGS.pacifist.chapter then
		return false, false
	end
	local found = Arg.discover(state, "pacifist", now)
	return true, found
end

-- The ending's cosmetics (ArgConfig.ENDING_REWARDS) given to `cosmetics` (PlayerData cosmetics) and worn at once, so
-- the menu is the Moonlit Keepsake from then on. Returns the ids that were new: nothing the second time, and what the
-- player changed since stays as they chose.
function Arg.endingRewards(cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string } }): { string }
	local new = {}
	for _, item in ArgConfig.ENDING_REWARDS do
		if not cosmetics.owned[item.id] then
			cosmetics.owned[item.id] = true
			cosmetics.equipped[item.slot] = item.id
			table.insert(new, item.id)
		end
	end
	return new
end

-- The Missing Player (ARG_LORE 4.2) -------------------------------------------------------------------------------

export type Invite = { id: number, expiresAt: number }

-- Whether the player may accept ■■■'s invitation `invite` with the id `raw` a client sent, at `now`: the id is the
-- one the server sent this player, it hasn't run out, and the key is still to be found (so Chapter 02 or later).
function Arg.acceptInvite(state: State, invite: Invite?, raw: unknown, now: number): boolean
	return invite ~= nil
		and typeof(raw) == "number"
		and raw == invite.id
		and now <= invite.expiresAt
		and state.chapter >= EGGS.missing_player.chapter
		and Arg.canDiscover(state, "missing_player", now)
end

-- How the player's match against ■■■ is going: how many floors went elsewhere.
export type Memory = { wrong: number }

-- The player put `pieceId` with its box's top-left at (x, y). The floor in its place is "remembered"; the floor
-- elsewhere is "wrong" with ■■■'s line (in turn, the last one repeating); any other piece is nil.
function Arg.floorPlaced(memory: Memory, pieceId: string, x: number, y: number): (("remembered" | "wrong")?, string?)
	local floor = ArgPatterns.FLOOR
	if pieceId ~= floor.id then
		return nil, nil
	elseif x == floor.x and y == floor.y then
		return "remembered", ArgContent.LINES.remembered
	end
	memory.wrong += 1
	local lines = ArgContent.MISSING_WRONG
	return "wrong", lines[math.min(memory.wrong, #lines)]
end

return table.freeze(Arg)
