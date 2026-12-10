--!strict
-- The Co-op tutorial: that every lesson still teaches what it says (CoopTutorial), that the server's run walks
-- through them with the practice partner (CoopRuns), and what completing it leaves in the saved data.
local Board = require("../src/shared/Board")
local Config = require("../src/shared/Config")
local CoopRuns = require("../src/server/CoopRuns")
local CoopSession = require("../src/shared/CoopSession")
local CoopTutorial = require("../src/shared/CoopTutorial")
local PlayerData = require("../src/server/PlayerData")
local Rng = require("../src/shared/Rng")
local Telemetry = require("../src/server/Telemetry")
local TestKit = require("./TestKit")

local SIZE = Config.GRID_SIZE
local ME, BLOCKY = "me", "blocky"
local ROOM = { id = 1, players = { ME, BLOCKY }, present = { true, true } }
local LESSONS = CoopTutorial.LESSONS

type Harness = {
	runs: CoopRuns.CoopRuns,
	advance: (seconds: number) -> (),
	moveId: number,
}

local function harness(seed: number?): Harness
	local now = 0
	local nextSeed = seed or 0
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
	return {
		runs = runs,
		advance = function(seconds: number)
			now += seconds
		end,
		moveId = 0,
	}
end

local function started(seed: number?): Harness
	local h = harness(seed)
	assert(h.runs:startTutorial(ROOM), "the tutorial starts")
	return h
end

local function view(h: Harness): any
	return h.runs:peek(ME) :: any
end

local function lessonOf(h: Harness): number
	return (h.runs:summary(ME) :: any).tutorial.lesson
end

local function place(h: Harness, who: string, slot: number, x: number, y: number): any
	h.advance(0.5)
	h.moveId += 1
	return h.runs:place(who, (h.runs:peek(who) :: any).runId, h.moveId, slot, x, y)
end

-- Blocky's next move, once it has waited, made as CoopService would; nil when it waits.
local function blocky(h: Harness): any
	h.advance(10)
	local move = h.runs:partnerMove(BLOCKY)
	if not move then
		return nil
	end
	h.moveId += 1
	local outcome = h.runs:place(BLOCKY, move.runId, h.moveId, move.slot, move.x, move.y)
	assert(outcome.kind == "accepted", `Blocky's move was not accepted: {outcome.kind}`)
	return outcome
end

local function accepted(outcome: any): any
	assert(outcome.kind == "accepted", `the move was not accepted: {outcome.kind}`)
	return outcome
end

-- Plays the player's part and Blocky's until `lesson` begins.
local function reach(h: Harness, lesson: number)
	if lessonOf(h) == 1 and lesson > 1 then
		accepted(place(h, ME, 1, 2, 6))
		accepted(place(h, ME, 2, 4, 7))
	end
	if lessonOf(h) == 2 and lesson > 2 then
		assert(blocky(h))
		assert(blocky(h))
	end
	if lessonOf(h) == 3 and lesson > 3 then
		assert(blocky(h))
		accepted(place(h, ME, 1, 6, 7))
	end
	if lessonOf(h) == 4 and lesson > 4 then
		assert(blocky(h))
		accepted(place(h, ME, 2, 5, 2))
	end
	assert(lessonOf(h) == lesson, `expected lesson {lesson}, at {lessonOf(h)}`)
end

local function anyFit(coop: CoopSession.CoopSession, seat: number): boolean
	return coop:hasMove(seat)
end

-- The first legal move of the player's own pieces.
local function myMove(h: Harness): (number?, number, number)
	local coop = view(h).coop
	for slot = 1, 2 do
		local piece = coop.session.tray[slot]
		if piece then
			for y = SIZE - piece.height, 0, -1 do
				for x = 0, SIZE - piece.width do
					if coop:canPlace(1, slot, x, y) then
						return slot, x, y
					end
				end
			end
		end
	end
	return nil, 0, 0
end

return function(t: TestKit.TestKit)
	t.describe("CoopTutorial lessons", function()
		t.it("have 8x8 boards with no full line, and trays of four known pieces", function()
			for index, lesson in LESSONS do
				if lesson.rows then
					t.expect(#lesson.rows).toBe(SIZE)
					for _, row in lesson.rows do
						t.expect(#row).toBe(SIZE)
					end
					local lines = Board.findCompleteLines(CoopTutorial.newBoard(index))
					t.expect(#lines.rows + #lines.cols).toBe(0)
					t.expect(#CoopTutorial.tray(index)).toBe(Config.COOP.SET_SIZE)
				end
			end
		end)

		t.it("suggests moves that fit", function()
			for index, lesson in LESSONS do
				if index == 4 then
					continue -- the hint fits only after Blocky's move (checked below)
				end
				local board = CoopTutorial.newBoard(index)
				local tray = CoopTutorial.tray(index)
				if index == 3 then
					local script = (lesson.script :: any)[1]
					Board.place(board, tray[script.slot], script.x, script.y, 1)
				end
				for _, hint in lesson.hints or {} do
					t.expect(Board.canPlace(board, tray[hint.slot], hint.x, hint.y)).toBe(true)
				end
			end
		end)

		t.it("leaves the player stuck in lesson 4 until Blocky clears a line", function()
			local coop = CoopSession.new(function()
				return CoopTutorial.tray(4)
			end, CoopTutorial.newBoard(4))
			t.expect(anyFit(coop, 1)).toBe(false)
			t.expect(anyFit(coop, 2)).toBe(true)
			t.expect(coop.session.isOver).toBe(false)

			local script = (LESSONS[4].script :: any)[1]
			local cleared = coop:place(2, script.slot, script.x, script.y) :: any
			t.expect(#cleared.clearedRows > 0).toBe(true)
			t.expect(anyFit(coop, 1)).toBe(true)
			local hint = (LESSONS[4].hints :: any)[1]
			t.expect(coop:canPlace(1, hint.slot, hint.x, hint.y)).toBe(true)
		end)
	end)

	t.describe("CoopTutorial run", function()
		t.it("splits the tray: the player cannot take Blocky's pieces, and Blocky waits", function()
			local h = started()
			t.expect(place(h, ME, 3, 0, 0).kind).toBe("rejected")
			h.advance(60)
			t.expect(h.runs:partnerMove(BLOCKY)).toBe(nil)
			t.expect(lessonOf(h)).toBe(1)
		end)

		t.it("passes lesson 1 once both own pieces are down", function()
			local h = started()
			local first = accepted(place(h, ME, 1, 2, 6))
			t.expect(first.step).toBe(nil)
			t.expect(first.tutorialRun).toBe(true)
			local firstRun = view(h).runId
			local second = accepted(place(h, ME, 2, 4, 7))
			t.expect(second.step.event).toBe("next")
			t.expect(second.step.lesson).toBe(2)
			t.expect(second.move.runId).toBe(firstRun) -- the move belongs to the board it was made on
			t.expect(view(h).runId ~= firstRun).toBe(true)
			t.expect(second.step.states[1].tutorial).toEqual({ lesson = 2, done = false, event = "next" })
		end)

		t.it("drops a move made against the board of the lesson before", function()
			local h = started()
			accepted(place(h, ME, 1, 2, 6))
			local stale = view(h).runId
			accepted(place(h, ME, 2, 4, 7))
			t.expect(h.runs:place(ME, stale, 99, 1, 0, 0).kind).toBe("ignored")
		end)

		t.it("deals the next lesson's tray once all four are placed", function()
			local h = started()
			reach(h, 2)
			h.advance(0.1)
			t.expect(h.runs:partnerMove(BLOCKY)).toBe(nil) -- it waits a moment, so the player reads the line
			local third = assert(blocky(h))
			t.expect(third.step).toBe(nil)
			t.expect(third.move.set).toBe(nil)
			local fourth = assert(blocky(h))
			t.expect(fourth.move.set).toEqual(LESSONS[3].tray)
			t.expect(fourth.step.event).toBe("next")
			t.expect(fourth.step.lesson).toBe(3)
			t.expect(view(h).coop.session.board.cells).toEqual(CoopTutorial.newBoard(3).cells)
		end)

		t.it("still moves Blocky when the player has taken its spots", function()
			local h = started()
			local script = LESSONS[2].script :: any
			-- The player's I3 lands where Blocky's first piece would go.
			accepted(place(h, ME, 2, 5, 7))
			accepted(place(h, ME, 1, 0, 0))
			t.expect(view(h).coop:canPlace(2, script[1].slot, script[1].x, script[1].y)).toBe(false)
			assert(blocky(h))
			assert(blocky(h))
			t.expect(lessonOf(h)).toBe(3)
		end)

		t.it("makes the player watch Blocky build the row, then pays the team for finishing it", function()
			local h = started()
			reach(h, 3)
			t.expect(place(h, ME, 1, 6, 7).kind).toBe("rejected")
			local built = assert(blocky(h))
			t.expect(built.step).toBe(nil)
			local before = view(h).coop.session.score
			local mine = view(h).coop.contribution[1]
			local finish = accepted(place(h, ME, 1, 6, 7))
			t.expect(finish.linesCleared).toBe(1)
			t.expect(finish.step.event).toBe("next")
			t.expect(view(h).coop.session.score > before).toBe(true) -- the score carries over to the next board
			t.expect(view(h).coop.contribution[1] > mine).toBe(true)
			t.expect(view(h).coop.contribution[1] + view(h).coop.contribution[2]).toBe(view(h).coop.session.score)
		end)

		t.it("starts lesson 3 over when the row is left unfinished", function()
			local h = started()
			reach(h, 3)
			assert(blocky(h))
			t.expect(accepted(place(h, ME, 1, 0, 0)).step).toBe(nil)
			local wasted = accepted(place(h, ME, 2, 0, 2))
			t.expect(wasted.step.event).toBe("retry")
			t.expect(wasted.step.lesson).toBe(3)
			t.expect(view(h).coop.session.board.cells).toEqual(CoopTutorial.newBoard(3).cells)
			assert(blocky(h)) -- and Blocky builds it again
			t.expect(accepted(place(h, ME, 1, 6, 7)).step.event).toBe("next")
		end)

		t.it("does not end the run while only Blocky can move", function()
			local h = started()
			reach(h, 4)
			t.expect(view(h).coop.session.isOver).toBe(false)
			t.expect(myMove(h)).toBe(nil)
			h.advance(1)
			t.expect(h.runs:partnerMove(BLOCKY)).toBe(nil) -- time to read that this is not game over
			assert(blocky(h))
			local saved = accepted(place(h, ME, 2, 5, 2))
			t.expect(saved.step.event).toBe("next")
			t.expect(saved.step.lesson).toBe(5)
		end)

		t.it("has no turning, take over, revive or Play again, and none of it for sale", function()
			local h = started()
			t.expect(h.runs:rotate(ME, view(h).runId, 1, 2, 99).kind).toBe("rejected")
			t.expect(view(h).coop.freeRotations).toEqual({ 0, 0 })
			h.advance(Config.COOP.AFK_SECONDS + 1)
			t.expect(h.runs:takeOver(ME, view(h).runId).kind).toBe("ignored")
			t.expect(h.runs:revive(ME, view(h).runId)).toBe(nil)
			t.expect(h.runs:rematch(ME).kind).toBe("ignored")
			t.expect((h.runs:state(ME) :: any).takeOverIn).toBe(nil)
		end)

		t.it("is told apart from a Co-op run", function()
			local h = harness()
			assert(h.runs:start(ROOM))
			t.expect((h.runs:summary(ME) :: any).tutorial).toBe(nil)
			t.expect(h.runs:partnerMove(BLOCKY)).toBe(nil)
			assert(h.runs:startTutorial(ROOM))
			t.expect((h.runs:summary(ME) :: any).tutorial).toEqual({ lesson = 1, done = false })
		end)

		t.it("leaves nothing behind once the room closes", function()
			local h = started()
			accepted(place(h, ME, 1, 2, 6))
			h.runs:leave(ME)
			h.runs:leave(BLOCKY)
			h.runs:close(ROOM.id)
			t.expect(h.runs:footprint()).toBe(0)
		end)

		t.it("plays through free play to the target score, whatever the pieces", function()
			local retries, moves = 0, 0
			for seed = 1, 40 do
				local h = started(seed)
				reach(h, 5)
				local done = false
				for _ = 1, 600 do
					local outcome = blocky(h)
					if not outcome then
						local slot, x, y = myMove(h)
						assert(slot, `seed {seed}: nobody moves at score {view(h).coop.session.score}`)
						outcome = accepted(place(h, ME, slot, x, y))
					end
					moves += 1
					local step = outcome.step
					if step and step.event == "retry" then
						retries += 1
						assert(not view(h).coop.session.isOver, `seed {seed}: still stuck after clearing`)
					elseif step then
						t.expect(step.event).toBe("done")
						done = true
						break
					end
				end
				t.expect(done).toBe(true)
				t.expect(view(h).coop.session.score >= CoopTutorial.TARGET_SCORE).toBe(true)
				-- Over: nothing moves any more.
				h.advance(10)
				t.expect(h.runs:partnerMove(BLOCKY)).toBe(nil)
				local slot, x, y = myMove(h)
				if slot then
					t.expect(place(h, ME, slot, x, y).kind).toBe("rejected")
				end
			end
			print(`  [Co-op tutorial] 40 free plays: {moves} moves, {retries} boards cleared for a stuck team`)
		end)

		-- CoopService.practice(): Blocky as the partner of an ordinary run, moved by freePlayMove.
		t.it("partners a player through ordinary Co-op runs to game over", function()
			local total = 0
			for seed = 1, 40 do
				local h = harness(seed)
				assert(h.runs:start(ROOM), "the run starts")
				local over = false
				for _ = 1, 2000 do
					local coop = view(h).coop
					if coop.session.isOver then
						over = true
						break
					end
					local move = CoopTutorial.freePlayMove(coop, 2)
					if move then
						t.expect(move.slot >= 3).toBe(true) -- only its own pieces
						accepted(place(h, BLOCKY, move.slot, move.x, move.y))
					else
						local slot, x, y = myMove(h)
						assert(slot, `seed {seed}: nobody moves at score {coop.session.score}`)
						accepted(place(h, ME, slot, x, y))
					end
					total += 1
				end
				t.expect(over).toBe(true)
			end
			print(`  [Co-op practice] 40 runs with Blocky: {total} moves`)
		end)
	end)

	t.describe("CoopTutorial data and analytics", function()
		local function fresh(): PlayerData.PlayerData
			local data = table.clone(PlayerData.TEMPLATE) :: any
			data.milestonesClaimed = {}
			return data
		end

		t.it("counts a player with a Co-op game as done", function()
			local data = fresh()
			t.expect(PlayerData.coopTutorialDone(data)).toBe(false)
			PlayerData.recordCoopGame(data)
			t.expect(PlayerData.coopTutorialDone(data)).toBe(true)
			t.expect(data.coopTutorialDone).toBe(false)
		end)

		t.it("marks it done once, and rewards a completion once even after a skip", function()
			local data = fresh()
			t.expect(PlayerData.markCoopTutorialDone(data)).toBe(true)
			t.expect(PlayerData.markCoopTutorialDone(data)).toBe(false)
			t.expect(PlayerData.coopTutorialDone(data)).toBe(true)
			t.expect(PlayerData.claimCoopTutorialReward(data)).toBe(true)
			t.expect(PlayerData.claimCoopTutorialReward(data)).toBe(false)
		end)

		t.it("takes its numbers from Config", function()
			t.expect(CoopTutorial.TARGET_SCORE).toBe(600)
			t.expect(Config.COOP.TUTORIAL_REWARD_EXP).toBe(50)
		end)

		t.it("logs its own funnel and skip event", function()
			local logged: { string } = {}
			local telemetry = Telemetry.new({
				onboardingStep = function() end,
				custom = function(_player: any, name: string, _value: number, fields: { string })
					table.insert(logged, `{name} {table.concat(fields, ",")}`)
				end,
				funnel = function(_player: any, funnel: string, session: string, step: number, name: string)
					table.insert(logged, `{funnel} {session} {step} {name}`)
				end,
			})
			telemetry:coopTutorialStep(ME, "7", 1)
			telemetry:coopTutorialStep(ME, "7", #LESSONS + 1)
			telemetry:coopTutorialSkipped(ME, 3)
			telemetry:coopTutorialSkipped(ME, nil)
			t.expect(logged).toEqual({
				"TutorialCoop 7 1 Lesson1",
				"TutorialCoop 7 6 Completed",
				"CoopTutorialSkipped Lesson3",
				"CoopTutorialSkipped Popup",
			})
		end)
	end)
end
