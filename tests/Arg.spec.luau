--!strict
local Arg = require("../src/server/Arg")
local ArgConfig = require("../src/server/ArgConfig")
local ArgContent = require("../src/server/ArgContent")
local ArgPatterns = require("../src/server/ArgPatterns")
local BlockRain = require("../src/client/Util/BlockRain")
local Config = require("../src/shared/Config")
local Cosmetics = require("../src/shared/Cosmetics")
local Pieces = require("../src/shared/Pieces")
local PlayerData = require("../src/server/PlayerData")
local TestKit = require("./TestKit")

local NOW = 1_800_000_000 -- 2027-01-15 08:00 UTC, a Friday

-- The eggs a player has found on reaching a chapter: the keys on the way, and the eggs that unlocked them.
local PATH: { [number]: { string } } = {
	[2] = { "rotate", "forgotten_move", "silence" },
	[3] = { "lobby", "missing_player" },
	[4] = { "third_player", "house_drawing" },
	[5] = { "river" },
}
-- The eggs that unlock the rest of a chapter (apart from its key).
local UNLOCKS: { [number]: { string } } =
	{ [1] = { "rotate", "forgotten_move" }, [2] = { "lobby" }, [3] = { "third_player" } }

-- A player who has just reached `chapter`.
local function at(chapter: number): Arg.State
	local state = Arg.newState(NOW)
	Arg.enterChapter(state, chapter, NOW)
	for c = 2, math.min(chapter, 5) do
		for _, id in PATH[c] do
			state.found[id] = NOW
		end
	end
	return state
end

-- A player in `chapter` who has found what unlocks the rest of it.
local function unlocked(chapter: number): Arg.State
	local state = at(chapter)
	for _, id in UNLOCKS[chapter] or {} do
		state.found[id] = NOW
	end
	return state
end

local function ctx(overrides: { [string]: any }?): Arg.Context
	local c: any = {
		now = NOW,
		offsetMinutes = 0,
		random = function()
			return 0.99
		end,
		session = {},
	}
	for key, value in overrides or {} do
		c[key] = value
	end
	return c
end

local NO_FACTS: Arg.Facts = { musicOff = false, visitedLobby = false, idleSince = nil }

return function(t: TestKit.TestKit)
	t.describe("Arg chapters", function()
		t.it("starts like the saved default", function()
			local fresh = Arg.newState(0)
			t.expect(fresh).toEqual(PlayerData.TEMPLATE.arg)
		end)

		t.it("doesn't find an egg of a chapter not reached, an unknown one, or one found already", function()
			local state = at(1)
			t.expect((Arg.discover(state, "missing_player", NOW))).toBe(false)
			t.expect((Arg.discover(state, "river", NOW))).toBe(false)
			t.expect((Arg.discover(state, "nope", NOW))).toBe(false)
			t.expect((Arg.discover(state, "rotate", NOW))).toBe(true)
			t.expect((Arg.discover(state, "rotate", NOW))).toBe(false)
			t.expect(state.chapter).toBe(1)
		end)

		t.it("unlocks Chapter 01 as a chain and opens each chapter with its key", function()
			local state = at(1)
			t.expect((Arg.discover(state, "forgotten_move", NOW))).toBe(false) -- before Rotate Secret
			t.expect((Arg.discover(state, "silence", NOW))).toBe(false)
			local _, opened = Arg.discover(state, "rotate", NOW)
			t.expect(opened).toBe(nil) -- no longer a key
			t.expect((Arg.discover(state, "silence", NOW))).toBe(false) -- before The Forgotten Move
			Arg.discover(state, "forgotten_move", NOW)
			local ok, next = Arg.discover(state, "silence", NOW + 5)
			t.expect(ok).toBe(true)
			t.expect(next).toBe(2)
			t.expect(state.chapter).toBe(2)
			t.expect(state.chapterAt).toBe(NOW + 5)
			for _, id in { "missing_player", "giftcode", "wrong_piece" } do
				t.expect((Arg.discover(state, id, NOW))).toBe(false) -- before the Lobby
			end
			Arg.discover(state, "lobby", NOW)
			Arg.discover(state, "missing_player", NOW)
			t.expect(state.chapter).toBe(3)
			t.expect((Arg.discover(state, "house_drawing", NOW))).toBe(false) -- before The Third Player
			t.expect((Arg.discover(state, "board_remembers", NOW))).toBe(false) -- before the house drawing
			for _, id in { "third_player", "house_drawing", "river" } do
				Arg.discover(state, id, NOW)
			end
			t.expect(state.chapter).toBe(5)
			t.expect(state.rotateStage).toBe(3)
		end)

		t.it("lets the Silence Secret happen only after The Forgotten Move", function()
			local state = at(1)
			t.expect(Arg.check(state, "silence", ctx())).toBe(false)
			state.found.rotate = NOW
			t.expect(Arg.check(state, "silence", ctx())).toBe(false)
			state.found.forgotten_move = NOW
			t.expect(Arg.check(state, "silence", ctx())).toBe(true)
		end)

		t.it("turns at 22 for Rotate Secret", function()
			t.expect(ArgConfig.EGGS.rotate.turns).toBe(22)
		end)

		t.it("records The Third Player in Chapter 01", function()
			local state = at(1)
			t.expect((Arg.discover(state, "third_player", NOW))).toBe(true)
			t.expect(state.chapter).toBe(1)
		end)

		t.it("refuses the ending without Pacifist, and too soon after it", function()
			local state = at(5)
			t.expect((Arg.discover(state, "ending", NOW))).toBe(false)
			Arg.discover(state, "pacifist", NOW)
			t.expect(state.chapter).toBe(5)
			t.expect((Arg.discover(state, "ending", NOW + ArgConfig.ENDING_MIN_SECONDS - 1))).toBe(false)
			local ok, opened = Arg.discover(state, "ending", NOW + ArgConfig.ENDING_MIN_SECONDS)
			t.expect(ok).toBe(true)
			t.expect(opened).toBe(Arg.ENDED)
		end)

		t.it("finds Pacifist only for a memory run with no line cleared, in Chapter 05", function()
			local early = at(4)
			t.expect({ Arg.pacifist(early, 0, NOW) }).toEqual({ false, false })
			t.expect(early.found.pacifist).toBe(nil)
			local state = at(5)
			t.expect({ Arg.pacifist(state, 1, NOW) }).toEqual({ false, false })
			t.expect(state.found.pacifist).toBe(nil)
			t.expect({ Arg.pacifist(state, 0, NOW) }).toEqual({ true, true })
			t.expect(state.chapter).toBe(5)
			-- Again before the ending: Block Rain once more, nothing new found.
			t.expect({ Arg.pacifist(state, 0, NOW + 60) }).toEqual({ true, false })
			Arg.discover(state, "ending", NOW + 60)
			t.expect({ Arg.pacifist(state, 0, NOW + 120) }).toEqual({ false, false })
		end)

		t.it("gives and puts on the ending's five secret items once, one per slot", function()
			local cosmetics = { owned = { gem = true } :: { [string]: boolean }, equipped = { BlockSkin = "gem" } }
			local ids = { "memory", "moonlit", "sketchbook", "paperstars", "musicbox" }
			t.expect(Arg.endingRewards(cosmetics)).toEqual(ids)
			t.expect(cosmetics.equipped).toEqual({
				BlockSkin = "memory",
				Wallpaper = "moonlit",
				BoardTheme = "sketchbook",
				ComboFx = "paperstars",
				Sfx = "musicbox",
			})
			cosmetics.equipped.BlockSkin = "gem" -- the player's own choice afterwards stays
			t.expect(Arg.endingRewards(cosmetics)).toEqual({})
			t.expect(cosmetics.equipped.BlockSkin).toBe("gem")
			local slots: { [string]: boolean } = {}
			for _, item in ArgConfig.ENDING_REWARDS do
				local catalog = Cosmetics.BY_ID[item.id]
				t.expect(catalog.source).toBe("secret")
				t.expect(catalog.slot).toBe(item.slot)
				t.expect(slots[item.slot]).toBe(nil)
				slots[item.slot] = true
				t.expect(Cosmetics.canEquip(cosmetics.owned, item.slot, item.id)).toBe(true)
				t.expect(Cosmetics.canEquip({}, item.slot, item.id)).toBe(false)
			end
			-- The ending is found once, so it is granted once.
			local state = at(5)
			Arg.discover(state, "pacifist", NOW)
			t.expect((Arg.discover(state, "ending", NOW + ArgConfig.ENDING_MIN_SECONDS))).toBe(true)
			t.expect((Arg.discover(state, "ending", NOW + ArgConfig.ENDING_MIN_SECONDS + 1))).toBe(false)
		end)

		t.it("offers the Lobby's last game in Chapter 05 only, and sends the picture after the ending", function()
			t.expect(Arg.stateFor(at(4)).memory).toBe(false)
			t.expect(Arg.stateFor(at(5)).memory).toBe(true)
			t.expect(Arg.stateFor(at(5)).keepsake).toBe(nil)
			local ended = Arg.stateFor(at(Arg.ENDED))
			t.expect(ended.memory).toBe(false)
			t.expect(ended.keepsake).toBe(ArgConfig.KEEPSAKE_IMAGES)
			t.expect(ended.house).toBe(ArgPatterns.PROMISE)
		end)

		t.it("sends the Music Box set only after the ending, one id per cue it replaces", function()
			t.expect(Arg.stateFor(at(5)).musicBox).toBe(nil)
			t.expect(Arg.stateFor(at(Arg.ENDED)).musicBox).toBe(ArgConfig.MUSIC_BOX_SFX)
			local cues = {}
			for cue, id in ArgConfig.MUSIC_BOX_SFX :: { [string]: string } do
				table.insert(cues, cue)
				t.expect(id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil).toBe(true)
			end
			table.sort(cues)
			t.expect(table.concat(cues, " ")).toBe("boardClear clear combo invalid pick place rotate")
			local music = ArgConfig.ENDING_MUSIC
			t.expect(music == "" or string.match(music, "^rbxassetid://%d+$") ~= nil).toBe(true)
		end)

		t.it("ends on seven lines, the last thanking the player by name, with no dedication screen", function()
			local ending = ArgContent.ENDING :: any
			t.expect(#ending.lines).toBe(7)
			t.expect(string.find(ending.lines[7], "[player_name]", 1, true) ~= nil).toBe(true)
			t.expect(ending.last).toBe(nil)
		end)

		t.it("finds nothing more after the ending", function()
			local state = at(Arg.ENDED)
			t.expect((Arg.discover(state, "third_player", NOW))).toBe(false)
			t.expect(Arg.check(state, "rotate", ctx())).toBe(false)
		end)

		t.it("moves the Rotate Secret line on with the chapters", function()
			t.expect(Arg.rotateLine(at(1))).toBe(ArgContent.ROTATE[1])
			t.expect(Arg.rotateLine(at(3))).toBe(ArgContent.ROTATE[2])
			t.expect(Arg.rotateLine(at(5))).toBe(ArgContent.ROTATE[3])
		end)
	end)

	t.describe("Arg.stateFor", function()
		t.it("tells nothing of a later chapter", function()
			local counts = { 0, 5, 11, 17, 20, 21 } -- Chapter 03 has #10 but not yet #11
			for chapter = 1, Arg.ENDED do
				local sent = Arg.stateFor(at(chapter))
				t.expect(#sent.notes).toBe(counts[chapter])
				local allowed = {}
				for _, note in ArgContent.NOTES do
					if note.chapter <= chapter then
						allowed[note.text] = true
					end
				end
				for _, note in sent.notes do
					t.expect(allowed[note.text]).toBe(true)
				end
				t.expect(sent.lobby).toBe(chapter >= 2)
				t.expect(sent.lobbyText ~= nil).toBe(sent.lobby)
				t.expect(sent.ended).toBe(chapter == Arg.ENDED)
				t.expect(sent.eggs.forgotten_move ~= nil).toBe(chapter < Arg.ENDED)
			end
		end)

		t.it("names River only from Chapter 04", function()
			for chapter = 1, 3 do
				for _, note in Arg.stateFor(at(chapter)).notes do
					t.expect(string.find(note.text, "River") == nil).toBe(true)
				end
			end
		end)

		t.it("sends the house drawing's pieces only with the drawing", function()
			for _, note in Arg.stateFor(at(Arg.ENDED)).notes do
				t.expect(note.pieces ~= nil).toBe(note.drawing == true)
			end
			t.expect(#Arg.stateFor(at(2)).notes > 0).toBe(true)
			for _, note in Arg.stateFor(at(2)).notes do
				t.expect(note.pieces).toBe(nil)
			end
		end)

		t.it("marks notes new until the Lobby is entered in their chapter", function()
			local state = at(3)
			t.expect(Arg.stateFor(state).seenChapter).toBe(1)
			Arg.report(state, "lobby", NO_FACTS, NOW) -- refused: the music is on
			t.expect(state.seenChapter).toBe(1)
			Arg.report(state, "lobby", { musicOff = true, visitedLobby = false }, NOW)
			t.expect(Arg.stateFor(state).seenChapter).toBe(3)
		end)

		t.it("sends a copy, never the content's own tables", function()
			local note = Arg.stateFor(at(2)).notes[1]
			t.expect(note == (ArgContent.NOTES[1] :: any)).toBe(false)
		end)
	end)

	t.describe("Arg.report", function()
		t.it("ignores wrong types, long strings, unknown ids and server eggs", function()
			local state = at(5)
			local before = table.clone(state.found)
			local facts: Arg.Facts = { musicOff = true, visitedLobby = true, idleSince = 0 }
			for _, raw in { 42, {}, nil, 0 / 0, string.rep("a", 1000), "nope", "rotate", "pacifist" } do
				local id, found = Arg.report(state, raw, facts, NOW)
				t.expect(id).toBe(nil)
				t.expect(found).toBe(false)
			end
			t.expect(state.found).toEqual(before)
		end)

		t.it("answers an egg found already without finding it again", function()
			local state = at(2)
			local facts: Arg.Facts = { musicOff = true, visitedLobby = false, idleSince = nil }
			t.expect(select(2, Arg.report(state, "lobby", facts, NOW))).toBe(true)
			local id, found = Arg.report(state, "lobby", facts, NOW + 1)
			t.expect(id).toBe("lobby") -- still a believable visit, so the Lobby counts as entered
			t.expect(found).toBe(false)
		end)

		t.it("checks each client egg against what the server knows", function()
			t.expect((Arg.report(at(1), "lobby", { musicOff = true, visitedLobby = false }, NOW))).toBe(nil)
			t.expect((Arg.report(at(2), "lobby", NO_FACTS, NOW))).toBe(nil)
			t.expect((Arg.report(unlocked(3), "house_drawing", NO_FACTS, NOW))).toBe(nil)
			local early, foundEarly = Arg.report(at(3), "house_drawing", { musicOff = false, visitedLobby = true }, NOW)
			t.expect(early).toBe("house_drawing") -- a believable report...
			t.expect(foundEarly).toBe(false) -- ...that finds nothing before The Third Player
			t.expect((Arg.report(unlocked(3), "house_drawing", { musicOff = false, visitedLobby = true }, NOW)))
				.toBe("house_drawing")
			local idle = ArgConfig.EGGS.forgotten_move.idleSeconds
			local function idleFor(seconds: number): Arg.Facts
				return { musicOff = false, visitedLobby = false, idleSince = NOW - seconds }
			end
			local solo = ctx({ mode = "normal" })
			local function afterRotate(): Arg.State
				local state = at(1)
				state.found.rotate = NOW
				return state
			end
			t.expect((Arg.report(afterRotate(), "forgotten_move", NO_FACTS, NOW, solo))).toBe(nil) -- no solo run
			t.expect((Arg.report(afterRotate(), "forgotten_move", idleFor(idle - 1), NOW, solo))).toBe(nil)
			t.expect((Arg.report(afterRotate(), "forgotten_move", idleFor(idle), NOW))).toBe(nil) -- no context
			t.expect((Arg.report(afterRotate(), "forgotten_move", idleFor(idle), NOW, ctx({ mode = "coop" }))))
				.toBe(nil)
			t.expect((Arg.report(at(1), "forgotten_move", idleFor(idle), NOW, solo))).toBe(nil) -- before Rotate Secret
			t.expect((Arg.report(afterRotate(), "forgotten_move", idleFor(idle), NOW, solo))).toBe("forgotten_move")
		end)
	end)

	t.describe("Arg.turned", function()
		t.it("counts the turns of one piece and fires once at the threshold", function()
			local turns: Arg.Turns = { slot = nil, count = 0 }
			for i = 1, 4 do
				t.expect(Arg.turned(turns, 2, 5)).toBe(false)
				t.expect(turns.count).toBe(i)
			end
			t.expect(Arg.turned(turns, 2, 5)).toBe(true)
			t.expect(Arg.turned(turns, 2, 5)).toBe(false) -- turning on past it
		end)

		t.it("starts again for another piece, and after a piece is placed", function()
			local turns: Arg.Turns = { slot = nil, count = 0 }
			for _ = 1, 4 do
				Arg.turned(turns, 1, 5)
			end
			t.expect(Arg.turned(turns, 3, 5)).toBe(false)
			t.expect(turns.count).toBe(1)
			Arg.resetTurns(turns)
			t.expect(turns.count).toBe(0)
			for _ = 1, 4 do
				t.expect(Arg.turned(turns, 3, 5)).toBe(false)
			end
			t.expect(Arg.turned(turns, 3, 5)).toBe(true)
		end)
	end)

	t.describe("Arg time", function()
		t.it("cleans a time zone: clamped, rounded to 15 minutes, numbers only", function()
			t.expect(Arg.cleanOffset(420)).toBe(420)
			t.expect(Arg.cleanOffset(-307)).toBe(-300)
			t.expect(Arg.cleanOffset(10000)).toBe(840)
			t.expect(Arg.cleanOffset(-10000)).toBe(-720)
			t.expect(Arg.cleanOffset(0 / 0)).toBe(nil)
			t.expect(Arg.cleanOffset(math.huge)).toBe(nil)
			t.expect(Arg.cleanOffset(-math.huge)).toBe(nil)
			t.expect(Arg.cleanOffset("60")).toBe(nil)
			t.expect(Arg.cleanOffset(nil)).toBe(nil)
		end)

		t.it("reads hours in the player's zone, across midnight", function()
			local night: { Arg.Condition } = { { kind = "hours", from = 22, to = 3 } }
			local state = at(1)
			-- 08:00 UTC: UTC+0 is 08:00 (outside), UTC+14 22:00, UTC-6 02:00, UTC-5 03:00 (outside).
			t.expect(Arg.check(state, "rotate", ctx(), night)).toBe(false)
			t.expect(Arg.check(state, "rotate", ctx({ offsetMinutes = 840 }), night)).toBe(true)
			t.expect(Arg.check(state, "rotate", ctx({ offsetMinutes = 780 }), night)).toBe(false)
			t.expect(Arg.check(state, "rotate", ctx({ offsetMinutes = -360 }), night)).toBe(true)
			t.expect(Arg.check(state, "rotate", ctx({ offsetMinutes = -300 }), night)).toBe(false)
		end)

		t.it("reads dates and weekdays in the player's zone", function()
			local state = at(1)
			t.expect(Arg.check(state, "rotate", ctx(), { { kind = "dates", list = { "01-15" } } })).toBe(true)
			t.expect(
				Arg.check(state, "rotate", ctx({ offsetMinutes = -600 }), { { kind = "dates", list = { "01-15" } } })
			)
				.toBe(false)
			t.expect(Arg.check(state, "rotate", ctx(), { { kind = "weekdays", list = { 6 } } })).toBe(true)
		end)
	end)

	t.describe("Arg.check", function()
		t.it("needs the egg's chapter and the egg that unlocks it", function()
			t.expect(Arg.check(at(1), "wrong_piece", ctx(), {})).toBe(false)
			t.expect(Arg.check(at(2), "wrong_piece", ctx(), {})).toBe(false) -- before the Lobby
			t.expect(Arg.check(unlocked(2), "wrong_piece", ctx(), {})).toBe(true)
		end)

		t.it("hits for sure on the pity try, and counts only rolled tries", function()
			local state = unlocked(2)
			local rule: { Arg.Condition } =
				{ { kind = "mode", list = { "normal" } }, { kind = "chance", p = 0.02, pityAfter = 3 } }
			t.expect(Arg.check(state, "wrong_piece", ctx({ mode = "coop" }), rule)).toBe(false)
			t.expect(state.tries.wrong_piece).toBe(nil)
			t.expect(Arg.check(state, "wrong_piece", ctx({ mode = "normal" }), rule)).toBe(false)
			t.expect(Arg.check(state, "wrong_piece", ctx({ mode = "normal" }), rule)).toBe(false)
			t.expect(Arg.check(state, "wrong_piece", ctx({ mode = "normal" }), rule)).toBe(true)
			t.expect(state.tries.wrong_piece).toBe(0)
		end)

		t.it("keeps cooldown and per-session limits", function()
			local state = unlocked(3)
			local session = {}
			local rule: { Arg.Condition } = { { kind = "cooldown", seconds = 600 }, { kind = "perSession", max = 2 } }
			t.expect(Arg.check(state, "board_remembers", ctx({ session = session }), rule)).toBe(false) -- no drawing yet
			state = at(4)
			t.expect(Arg.check(state, "board_remembers", ctx({ session = session }), rule)).toBe(true)
			t.expect(Arg.check(state, "board_remembers", ctx({ session = session, now = NOW + 599 }), rule)).toBe(false)
			t.expect(Arg.check(state, "board_remembers", ctx({ session = session, now = NOW + 600 }), rule)).toBe(true)
			t.expect(Arg.check(state, "board_remembers", ctx({ session = session, now = NOW + 9999 }), rule))
				.toBe(false)
		end)

		t.it("waits after the chapter opens and counts runs in it", function()
			local state = unlocked(2)
			local rule: { Arg.Condition } =
				{ { kind = "waitAfterChapter", seconds = 86400 }, { kind = "runs", min = 1 } }
			t.expect(Arg.check(state, "giftcode", ctx({ now = NOW + 86400 }), rule)).toBe(false)
			Arg.countRun(state)
			t.expect(Arg.check(state, "giftcode", ctx({ now = NOW + 86399 }), rule)).toBe(false)
			t.expect(Arg.check(state, "giftcode", ctx({ now = NOW + 86400 }), rule)).toBe(true)
		end)

		t.it("knows every condition kind in the config", function()
			for id, egg in ArgConfig.EGGS :: any do
				for _, c in egg.conditions or {} do
					Arg.check(at(5), if Arg.EGGS[id] then id else "pacifist", ctx(), { c })
				end
			end
		end)
	end)

	t.describe("Arg codes", function()
		t.it("answers by chapter, and not before a code opens", function()
			t.expect(Arg.codeAnswer(at(1), "HELLO")).toBe(nil)
			t.expect(Arg.codeAnswer(at(2), "HELLO")).toBe(nil) -- before the Lobby
			t.expect(Arg.codeAnswer(unlocked(2), "HELLO")).toBe("Is anyone out there?")
			t.expect(Arg.codeAnswer(at(6), "HELLO")).toBe("Hi. Thank you for remembering.")
			t.expect(Arg.codeAnswer(unlocked(2), "WHO")).toBe("I don't know.")
			t.expect(Arg.codeAnswer(unlocked(3), "WHO")).toBe("I don't know.") -- Chapter 03's waits for the drawing
			t.expect(Arg.codeAnswer(unlocked(3), "FRIEND")).toBe(nil)
			t.expect(Arg.codeAnswer(at(4), "WHO")).toBe("I used to play with you.")
			t.expect(Arg.codeAnswer(at(3), "RIVER")).toBe(nil)
			t.expect(Arg.codeAnswer(at(4), "RIVER")).toBe("You know her name.")
			t.expect(Arg.codeAnswer(at(4), "GOODBYE")).toBe(nil)
			t.expect(Arg.codeAnswer(at(5), "NOPE")).toBe(nil)
			t.expect(Arg.isCode("RIVER")).toBe(true)
			t.expect(Arg.isCode("CHIKA2026")).toBe(false)
		end)

		t.it("answers an open code every time, and finds giftcode only the first time", function()
			local state = unlocked(2)
			local line, found = Arg.enterCode(state, "HELLO", NOW)
			t.expect(line).toBe("Is anyone out there?")
			t.expect(#found).toBe(1)
			t.expect(found[1].id).toBe("giftcode")
			t.expect(state.found.giftcode).toBe(NOW)
			local again, foundAgain = Arg.enterCode(state, "HELLO", NOW + 5)
			t.expect(again).toBe(line)
			t.expect(#foundAgain).toBe(0)
			t.expect(state.found.giftcode).toBe(NOW) -- not moved by typing it again
			t.expect(state.chapter).toBe(2)
		end)

		t.it("answers nothing and finds nothing for a code not open yet", function()
			for chapter, code in { [1] = "HELLO", [2] = "FRIEND", [3] = "RIVER", [4] = "GOODBYE" } do
				local state = at(chapter)
				local line, found = Arg.enterCode(state, code, NOW)
				t.expect(line).toBe(nil)
				t.expect(#found).toBe(0)
				t.expect(state.found.giftcode).toBe(nil)
			end
			local line = Arg.enterCode(at(5), "NOPE", NOW)
			t.expect(line).toBe(nil)
		end)

		t.it("opens Chapter 05 with RIVER in Chapter 04", function()
			local state = at(4)
			local line, found = Arg.enterCode(state, "RIVER", NOW)
			t.expect(line).toBe("You know her name.")
			t.expect(#found).toBe(2) -- giftcode (no code typed before) and river
			t.expect(found[2].id).toBe("river")
			t.expect(found[2].opened).toBe(5)
			t.expect(state.chapter).toBe(5)
			t.expect(Arg.codeAnswer(state, "GOODBYE")).toBe("Wait. Don't go yet.")
		end)

		t.it("keeps code keys to upper-case letters, apart from the catalog's codes", function()
			local catalog = require("../src/server/RedeemCatalog") :: any
			for code in ArgContent.CODES :: any do
				t.expect(string.match(code, "^%u+$") ~= nil).toBe(true)
				t.expect(catalog[code]).toBe(nil)
			end
		end)
	end)

	t.describe("ArgPatterns", function()
		t.it("matches the board size", function()
			t.expect(ArgPatterns.SIZE).toBe(Config.GRID_SIZE)
		end)

		t.it("builds The Promise from 5 real pieces in 20 cells with no full row or column", function()
			t.expect(#ArgPatterns.PROMISE).toBe(5)
			t.expect(#ArgPatterns.PROMISE_CELLS).toBe(20)
			for _, placed in ArgPatterns.PROMISE do
				local piece = Pieces.BY_ID[placed.id]
				t.expect(piece ~= nil).toBe(true)
				local minX, minY = math.huge, math.huge
				for _, cell in placed.cells do
					minX, minY = math.min(minX, cell.x), math.min(minY, cell.y)
				end
				local offsets = {}
				for _, cell in placed.cells do
					table.insert(offsets, `{cell.x - minX},{cell.y - minY}`)
				end
				local expected = {}
				for _, cell in piece.cells do
					table.insert(expected, `{cell.x},{cell.y}`)
				end
				table.sort(offsets)
				table.sort(expected)
				t.expect(offsets).toEqual(expected)
			end
			local rows, cols = {}, {}
			for _, cell in ArgPatterns.PROMISE_CELLS do
				rows[cell.y] = (rows[cell.y] or 0) + 1
				cols[cell.x] = (cols[cell.x] or 0) + 1
			end
			for i = 0, ArgPatterns.SIZE - 1 do
				t.expect((rows[i] or 0) < ArgPatterns.SIZE).toBe(true)
				t.expect((cols[i] or 0) < ArgPatterns.SIZE).toBe(true)
			end
		end)

		t.it("leaves the floor out of The Forgotten", function()
			t.expect(#ArgPatterns.FORGOTTEN_CELLS).toBe(16)
			for _, placed in ArgPatterns.FORGOTTEN do
				t.expect(placed.id ~= "I4_H").toBe(true)
			end
		end)

		t.it("knows when The Promise is complete", function()
			local cells = table.create(64, 0)
			t.expect(ArgPatterns.isPromiseComplete(cells)).toBe(false)
			for _, cell in ArgPatterns.PROMISE_CELLS do
				cells[cell.y * 8 + cell.x + 1] = 1
			end
			t.expect(ArgPatterns.isPromiseComplete(cells)).toBe(true)
			cells[6 * 8 + 3] = 0 -- one cell of the floor
			t.expect(ArgPatterns.isPromiseComplete(cells)).toBe(false)
		end)

		t.it("paints every cell of the picture", function()
			t.expect(#ArgPatterns.PICTURE).toBe(64)
			for _, color in ArgPatterns.PICTURE do
				t.expect(string.match(color, "^#%x%x%x%x%x%x$") ~= nil).toBe(true)
			end
		end)

		t.describe("Chapter 02-03 eggs", function()
			t.it("knows where the floor goes", function()
				t.expect(ArgPatterns.FLOOR.id).toBe("I4_H")
				t.expect(ArgPatterns.FLOOR.x).toBe(2)
				t.expect(ArgPatterns.FLOOR.y).toBe(6)
				t.expect(#ArgPatterns.FLOOR.cells).toBe(4)
			end)

			t.it("flashes one piece of The Forgotten at a time, sometimes upside down", function()
				local first = ArgPatterns.FORGOTTEN[1]
				local flipped, id = Arg.rememberedCells(function()
					return 0.1 -- upside down, and the first piece
				end)
				t.expect(id).toBe(first.id)
				t.expect(#flipped).toBe(#first.cells)
				t.expect(flipped[1].y).toBe(ArgPatterns.SIZE - 1 - first.cells[1].y)
				local last = ArgPatterns.FORGOTTEN[#ArgPatterns.FORGOTTEN]
				local upright, lastId = Arg.rememberedCells(function()
					return 0.99 -- as it was, and the last piece
				end)
				t.expect(lastId).toBe(last.id)
				t.expect(#upright < #ArgPatterns.FORGOTTEN_CELLS).toBe(true) -- never the whole house
				for _, cell in upright do
					t.expect(cell.y <= 5).toBe(true) -- never below the house
				end
			end)

			t.it("lets the Third Player happen only because of someone in Chapter 02 or later", function()
				t.expect(Arg.thirdMay(at(1), ctx())).toBe(false)
				t.expect(Arg.thirdMay(at(2), ctx())).toBe(false) -- before the Lobby
				t.expect(Arg.thirdMay(unlocked(2), ctx())).toBe(true)
				t.expect(Arg.thirdMay(at(Arg.ENDED), ctx())).toBe(false)
				local found = at(1)
				t.expect(Arg.discover(found, "third_player", NOW)).toBe(true) -- but found in Chapter 01
			end)

			t.it("looks for ■■■ only from 7 to 10 in the morning, at 15 %, for sure on the 15th try", function()
				-- NOW is 08:00 UTC: in the window at UTC+0, 06:00 at UTC-2, 10:00 at UTC+2.
				local state = unlocked(2)
				t.expect(Arg.check(at(2), "missing_player", ctx())).toBe(false) -- before the Lobby
				t.expect(Arg.check(state, "missing_player", ctx({ offsetMinutes = -120 }))).toBe(false)
				t.expect(Arg.check(state, "missing_player", ctx({ offsetMinutes = 120 }))).toBe(false)
				t.expect(state.tries.missing_player).toBe(nil) -- outside the window nothing is rolled
				t.expect(Arg.check(
					state,
					"missing_player",
					ctx({
						random = function()
							return 0.14
						end,
					})
				)).toBe(true)
				for _ = 1, 14 do
					t.expect(Arg.check(state, "missing_player", ctx())).toBe(false)
				end
				t.expect(Arg.check(state, "missing_player", ctx())).toBe(true)
			end)

			t.it("shows note #11 only after The Third Player, and #10 hints at it", function()
				local function ids(state: Arg.State): { [number]: boolean }
					local set = {}
					for _, note in Arg.stateFor(state).notes do
						set[note.id] = true
					end
					return set
				end
				t.expect(ids(at(3))[10]).toBe(true)
				t.expect(ids(at(3))[11]).toBe(nil)
				t.expect(ids(unlocked(3))[11]).toBe(true)
				t.expect(ids(unlocked(2))[10]).toBe(nil) -- a Chapter 03 note
			end)

			t.it("plays The Forgotten piece by piece, then waits", function()
				local steps = Arg.thirdSteps()
				local pieces = {}
				for i, step in steps do
					if i > 1 then
						t.expect(step.at > steps[i - 1].at).toBe(true)
					end
					if step.piece then
						table.insert(pieces, step.piece)
					end
				end
				t.expect(pieces).toEqual(ArgPatterns.FORGOTTEN)
				t.expect(steps[1].text).toBe(ArgContent.LINES.thirdPlaced)
				t.expect(steps[#steps - 1].text).toBe(ArgContent.LINES.thirdWaiting)
				t.expect(steps[#steps].text).toBe(ArgContent.LINES.thirdNoOne)
			end)

			t.it("takes ■■■'s invitation only with its id, in time, while the key is still to find", function()
				local invite = { id = 7, expiresAt = NOW + 30 }
				t.expect(Arg.acceptInvite(at(2), invite, 7, NOW)).toBe(false) -- before the Lobby
				local state = unlocked(2)
				t.expect(Arg.acceptInvite(state, invite, 8, NOW)).toBe(false) -- another id
				t.expect(Arg.acceptInvite(state, invite, "7", NOW)).toBe(false)
				t.expect(Arg.acceptInvite(state, nil, 7, NOW)).toBe(false) -- none sent
				t.expect(Arg.acceptInvite(state, invite, 7, NOW + 31)).toBe(false) -- ran out
				t.expect(Arg.acceptInvite(at(1), invite, 7, NOW)).toBe(false)
				t.expect(Arg.acceptInvite(state, invite, 7, NOW + 30)).toBe(true)
				Arg.discover(state, "missing_player", NOW)
				t.expect(Arg.acceptInvite(state, invite, 7, NOW)).toBe(false) -- found already
			end)

			t.it("answers a floor elsewhere with ■■■'s lines in turn, and the floor in place ends it", function()
				local memory = { wrong = 0 }
				t.expect(Arg.floorPlaced(memory, "T4_4", 2, 6)).toBe(nil) -- not the floor
				local said = {}
				for _ = 1, 4 do
					local verdict, line = Arg.floorPlaced(memory, "I4_H", 0, 7)
					t.expect(verdict).toBe("wrong")
					table.insert(said, line)
				end
				local lines = ArgContent.MISSING_WRONG
				t.expect(said).toEqual({ lines[1], lines[2], lines[3], lines[3] })
				local verdict, line = Arg.floorPlaced(memory, "I4_H", 2, 6)
				t.expect(verdict).toBe("remembered")
				t.expect(line).toBe(ArgContent.LINES.remembered)
			end)
		end)
	end)
end
