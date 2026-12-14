--!strict
-- The client side of a Co-op run: it listens to the server (CoopState, CoopEvent, CoopReject, CoopRematchVotes),
-- keeps the run in a CoopSync (the confirmed state plus this player's unconfirmed moves) and hands GameController
-- what it needs to draw and play it, as a Source. GameController does the drawing, the drag and drop and the
-- panels exactly as for a solo run; what differs lives here: which pieces are the player's, sending moves and
-- recognising the server's answer, the partner's moves arriving on their own, waiting for the partner, taking
-- over when they have gone idle, and playing again together.
--
-- The Co-op tutorial is such a run too, with Blocky as the partner and lessons the server moves on
-- (CoopEvent "lesson"): the board of a new lesson is loaded a moment after the move that passed the last one, with no
-- input meanwhile, nothing turns, and it ends on "Tutorial complete" instead of game over. CoopTutorialController
-- draws the guidance on top.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CoopController = require("./CoopController")
local CoopIntroView = require("../Views/CoopIntroView")
local CoopSession = require(ReplicatedStorage.Shared.CoopSession)
local CoopSync = require("../Util/CoopSync")
local CoopTutorial = require(ReplicatedStorage.Shared.CoopTutorial)
local CoopTutorialSync = require("../Util/CoopTutorialSync")
local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require("../Util/Audio")
local DragController = require("./DragController")
local Format = require("../Views/Format")
local GameController = require("./GameController")
local MenuController = require("./MenuController")
local Net = require(ReplicatedStorage.Shared.Net)
local PartnerLeftView = require("../Views/PartnerLeftView")
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Theme = require("../Views/Theme")

local IS_STUDIO = RunService:IsStudio()
local CONFIRM_TIMEOUT_SECONDS = 2 -- ask for the full state if a move is still unconfirmed by then
local STATE_GAP_SECONDS = 1 -- the full state is asked for at most this often
local CLOCK_SECONDS = 0.25 -- how often the Take over button is checked
local AIM_GAP_SECONDS = 0.1 -- where the player aims a piece is sent at most this often (10 a second)
local AIM_RENEW_SECONDS = 0.5 -- and sent again this often while it stays put, so the partner's shadow doesn't expire
local INTRO_SECONDS = 1.8 -- how long "Mochi joined!" covers a game started from the menu
local PARTNER_AIM_EXPIRES_SECONDS = 1.2 -- the partner's shadow goes if it isn't renewed by then (a lost message)

local CoopRunController = {}

-- The tutorial run on screen. `swapping`: the next lesson's board isn't loaded yet. `coop` is what is on screen.
export type Tutorial = { lesson: number, done: boolean, swapping: boolean, coop: any }

type TutorialRun = {
	lesson: number,
	done: boolean,
	pending: any?, -- the state of the next lesson, waiting for the last move to be seen
}

local tutorial: TutorialRun? = nil
local lessonToken = 0 -- bumped whenever a lesson waiting to load (or to be praised) is out of date
local tutorialStartedListeners: { () -> () } = {}
local tutorialChangedListeners: { () -> () } = {}
local tutorialStepListeners: { (step: CoopTutorialSync.Step, contribution: { number }) -> () } = {}

local sync: CoopSync.CoopSync? = nil
local userIds: { number } = {} -- by seat
local votes: { boolean } = { false, false } -- by seat: pressed Play again
local stateAskedAt = -math.huge
local clockToken = 0
local rewards: GameController.RunRewards? = nil -- what the run earned the player, once the server has said
local aimWanted: { slot: number, x: number, y: number }? = nil -- where the player is aiming a piece now
local aimSent: { slot: number, x: number, y: number }? = nil -- what the server was last told
local aimSentAt = -math.huge
local aimFlushToken = 0 -- identifies the latest delayed send
local partnerAimToken = 0 -- identifies the latest shadow of the partner's, for its expiry
local intro: CoopIntroView.CoopIntroView? = nil
local introToken = 0 -- identifies the latest intro, so an older one's timer doesn't hide it
local partnerGone: PartnerLeftView.PartnerLeftView? = nil -- the card that asks whether to play on alone

local DEPS: CoopSync.Deps = { CoopSession = CoopSession, Pieces = Pieces }

local function notify<T...>(listeners: { (T...) -> () }, ...: T...)
	for _, listener in listeners do
		task.spawn(listener, ...)
	end
end

local function tutorialChanged()
	if tutorial then
		notify(tutorialChangedListeners)
	end
end

local function partnerName(): string
	if tutorial then
		return CoopTutorial.PARTNER_NAME
	end
	local run = sync
	local userId = if run then userIds[run.seat == 1 and 2 or 1] else nil
	return (if userId then CoopController.nameOf(userId) else nil) or "Partner"
end

local function partnerLeft(): boolean
	local run = sync
	return run ~= nil and run:session().present[run:partnerSeat()] ~= true
end

local function requestState(reason: string)
	local now = os.clock()
	if now - stateAskedAt < STATE_GAP_SECONDS then
		return
	end
	stateAskedAt = now
	if IS_STUDIO then
		warn(`[ChikaBlock] asking for the Co-op state: {reason}`)
	end
	Net.CoopRequestState:FireServer()
end

-- What the Play again button says, given who has pressed it.
local function refreshPlayAgain()
	local views = GameController.getViews()
	local run = sync
	if not views or not run then
		return
	end
	local name = partnerName()
	if votes[run.seat] then
		views.hud:setPlayAgain(false, `Waiting for {name}…`)
	elseif votes[run:partnerSeat()] then
		views.hud:setPlayAgain(true, `{name} wants to play again!`)
	else
		views.hud:setPlayAgain(true, nil)
	end
end

-- The line under the tray.
local function statusText(): string
	local run = sync
	if not run then
		return ""
	end
	local shown = run:session()
	if partnerLeft() then
		return "Partner left · score no longer counts for Co-op"
	elseif shown.session.isOver then
		return ""
	elseif not shown:hasMove(run.seat) and shown:hasMove(run:partnerSeat()) then
		return `Waiting for {partnerName()}…`
	end
	return ""
end

-- Whether the player may take over now, and the button's text, checked on a clock while the run goes on.
local function refreshTakeOver()
	local views = GameController.getViews()
	local run = sync
	if not views or not run then
		return
	end
	local shown = run:session()
	local opensAt = run.takeOverAt
	local open = opensAt ~= nil
		and workspace:GetServerTimeNow() >= opensAt
		and not shown.session.isOver
		and not shown:hasMove(run.seat)
		and shown:hasMove(run:partnerSeat())
	views.hud:setTakeOver(if open then `Take over from {partnerName()}` else nil)
end

local function sameAim(a: { slot: number, x: number, y: number }?, b: { slot: number, x: number, y: number }?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.slot == b.slot and a.x == b.x and a.y == b.y
end

-- Tells the server where the player is aiming a piece (or that they no longer are), for the partner's shadow: only
-- when it changed, at most ten times a second (the newest aim waits for its turn), and again every half second
-- while it stays put when `renew` is set.
local function sendAim(renew: boolean)
	local run = sync
	if not run then
		return
	end
	local wanted = aimWanted
	if not renew and sameAim(wanted, aimSent) then
		return
	end
	local wait = aimSentAt + AIM_GAP_SECONDS - os.clock()
	if wait > 0 then
		aimFlushToken += 1
		local token = aimFlushToken
		task.delay(wait, function()
			if token == aimFlushToken then
				sendAim(renew)
			end
		end)
		return
	end
	aimFlushToken += 1 -- a delayed send that is still waiting is out of date
	aimSent = wanted
	aimSentAt = os.clock()
	if wanted then
		Net.CoopHover:FireServer(wanted.slot, wanted.x, wanted.y)
	else
		Net.CoopHover:FireServer()
	end
end

local function onAim(slot: number?, x: number?, y: number?)
	if not sync then
		return
	end
	aimWanted = if slot and x and y then { slot = slot, x = x, y = y } else nil
	sendAim(false)
end

local function startClock(run: CoopSync.CoopSync)
	clockToken += 1
	local token = clockToken
	task.spawn(function()
		while token == clockToken and sync == run do
			refreshTakeOver()
			if aimWanted and os.clock() - aimSentAt > AIM_RENEW_SECONDS then
				sendAim(true)
			end
			task.wait(CLOCK_SECONDS)
		end
	end)
end

-- The partner is aiming a piece over the board (or has stopped): their shadow is drawn there for a moment.
local function onPartnerAim(slot: unknown, x: unknown, y: unknown)
	local run = sync
	if not run then
		return
	end
	partnerAimToken += 1
	local token = partnerAimToken
	local piece = if typeof(slot) == "number" then run:session().session.tray[slot :: number] else nil
	if not piece or typeof(x) ~= "number" or typeof(y) ~= "number" or CoopSession.seatOf(slot) ~= run:partnerSeat() then
		GameController.showPartnerAim(nil)
		return
	end
	GameController.showPartnerAim(piece :: Pieces.Piece, x :: number, y :: number)
	task.delay(PARTNER_AIM_EXPIRES_SECONDS, function()
		if token == partnerAimToken then
			GameController.showPartnerAim(nil)
		end
	end)
end

local function detach()
	if not sync then
		return
	end
	sync = nil
	tutorial = nil
	lessonToken += 1
	introToken += 1
	if intro then
		intro:hide()
	end
	if partnerGone then
		partnerGone:close()
	end
	clockToken += 1
	aimWanted, aimSent = nil, nil
	partnerAimToken += 1
	GameController.detachSource()
end

-- Watches a move the player sent: if the server hasn't answered by then, the state is asked for.
local function watch(run: CoopSync.CoopSync, moveId: number)
	task.delay(CONFIRM_TIMEOUT_SECONDS, function()
		if sync ~= run then
			return
		end
		for _, pending in run.pending do
			if pending.moveId == moveId then
				requestState("a move was not answered")
				return
			end
		end
	end)
end

-- The pieces that were the player's before the partner left are still theirs: the seat's own two slots.
local source: GameController.Source = {
	session = function()
		local run = sync :: CoopSync.CoopSync
		return run:session().session
	end,
	runId = function()
		return if sync then sync.runId else 0
	end,
	canDrag = function(slot: number): boolean
		return sync ~= nil and sync:canDrag(slot)
	end,
	tryPlace = function(slot: unknown, x: unknown, y: unknown)
		local run = sync
		if not run then
			return nil
		end
		local result, moveId = run:place(slot, x, y)
		if not result or not moveId then
			return nil
		end
		Net.CoopPlace:FireServer(run.runId, moveId, result.slot, result.x, result.y)
		watch(run, moveId)
		GameController.sourceChanged(result, true)
		return result
	end,
	rotate = function(slot: unknown, bought: number)
		local run = sync
		if not run then
			return nil
		end
		local result, moveId = run:rotate(slot, bought)
		if not result or not moveId then
			return nil
		end
		Net.CoopRotate:FireServer(run.runId, moveId, result.slot)
		watch(run, moveId)
		return result
	end,
	freeRotations = function(): number
		return if sync then sync:freeRotations() else 0
	end,
	partnerLeft = partnerLeft,
	statusText = statusText,
	gameOver = function()
		local run = sync :: CoopSync.CoopSync
		local shown = run:session()
		local mine, theirs = shown.contribution[run.seat], shown.contribution[run:partnerSeat()]
		local name = partnerName()
		local left = partnerLeft()
		return {
			score = shown.session.score,
			shares = `You {Format.withCommas(mine)}  ·  {name} {Format.withCommas(theirs)}`,
			note = if left then `{name} left: {Format.withCommas(shown.countedScore)} counts for Co-op` else nil,
			canPlayAgain = not left,
			rewards = rewards,
		}
	end,
	leave = function()
		Net.CoopLeave:FireServer()
		detach()
	end,
	playAgain = function()
		local run = sync
		if not run or votes[run.seat] then
			return
		end
		votes[run.seat] = true
		Net.CoopRematch:FireServer()
		refreshPlayAgain()
	end,
	takeOver = function()
		local run = sync
		if run then
			Net.CoopTakeOver:FireServer(run.runId)
		end
	end,
}

-- Leaves the tutorial's room, and with it the run on this screen.
local function leaveTutorial()
	Net.CoopLeave:FireServer()
	detach()
end

-- The tutorial's run, played like any Co-op run except for what its lessons hold back.
local function tutorialCanDrag(slot: number): boolean
	local run = sync
	local lessons = tutorial
	if not run or not lessons or lessons.done or lessons.pending then
		return false
	end
	return run:canDrag(slot) and CoopTutorial.mayMove(lessons.lesson, run:session().session.tray)
end

local tutorialSource: GameController.Source = table.clone(source)
tutorialSource.isTutorial = true
tutorialSource.canDrag = tutorialCanDrag
tutorialSource.tryPlace = function(slot: unknown, x: unknown, y: unknown)
	if typeof(slot) ~= "number" or not tutorialCanDrag(slot) then
		return nil
	end
	local result = source.tryPlace(slot, x, y)
	if result then
		tutorialChanged() -- the hint must go at once, not when the server answers
	end
	return result
end
tutorialSource.canRotate = function(): boolean
	return false
end
tutorialSource.rotate = function()
	return nil
end
tutorialSource.freeRotations = function(): number
	return 0
end
-- The bubble says what there is to say.
tutorialSource.statusText = function(): string
	return ""
end
tutorialSource.rotationText = function(): string
	return ""
end
tutorialSource.finished = function(): boolean
	return tutorial ~= nil and tutorial.done
end
tutorialSource.leave = leaveTutorial
-- "Play Co-op" on the panel after the last lesson: out of the tutorial, to the screen that invites.
tutorialSource.playAgain = function()
	if tutorial and tutorial.done then
		CoopController.noteTutorialDone()
		leaveTutorial()
		MenuController.openCoop()
	end
end

-- The panel after the last lesson, once the last move's effects have been seen.
local function presentTutorialComplete(delaySeconds: number)
	local token = lessonToken
	task.delay(delaySeconds, function()
		local views = GameController.getViews()
		local run = sync
		if token ~= lessonToken or not views or not run or not (tutorial and tutorial.done) then
			return
		end
		views.hud:hidePause()
		views.hud:showCoopTutorialComplete(
			run:session().session.score,
			CoopTutorialSync.closingNote(Config.COOP.AFK_SECONDS)
		)
		local earned = rewards
		if earned and (earned.expGained > 0 or #earned.titles > 0) then
			views.hud:showRewards(earned)
		end
	end)
end

-- Loads the lesson that is waiting: the board of the new one, under its new run id.
local function loadLesson()
	local run = sync
	local lessons = tutorial
	local state = if lessons then lessons.pending else nil
	if not run or not lessons or not state then
		return
	end
	lessons.pending = nil
	lessonToken += 1
	local before = run:session().session.board.cells
	run:reset(state)
	lessons.lesson = state.tutorial.lesson
	local newBoard = false
	for index, value in run:session().session.board.cells do
		newBoard = newBoard or (value ~= 0) ~= (before[index] ~= 0)
	end
	GameController.sourceReplaced()
	local views = GameController.getViews()
	if newBoard and views then
		views.board:popIn()
	end
	tutorialChanged()
end

-- The server moved the tutorial on: after a move (it comes on the same remote, so it is already applied).
local function onLesson(state: any)
	local run = sync
	local lessons = tutorial
	if not run or not lessons or typeof(state) ~= "table" or typeof(state.tutorial) ~= "table" then
		return
	end
	loadLesson() -- one still waiting (it never should be)
	local event = state.tutorial.event
	local step: CoopTutorialSync.Step = { event = event, lesson = state.tutorial.lesson }
	local contribution = table.clone(run:session().contribution)
	lessonToken += 1
	if event ~= "retry" then
		Audio.play("lessonDone")
	end
	if event == "done" then
		lessons.done = true
		CoopController.noteTutorialDone()
		notify(tutorialStepListeners, step, contribution)
		GameController.sourceChanged(nil, true)
		presentTutorialComplete(Theme.Motion.GameOverDelay)
		return
	end
	lessons.pending = state
	notify(tutorialStepListeners, step, contribution)
	GameController.sourceChanged(nil, true) -- the tray takes no input until the new board is here
	local token = lessonToken
	task.delay(Theme.Motion.LessonSwap, function()
		if token == lessonToken then
			loadLesson()
		end
	end)
end

-- A run starts (or starts again): the screen is the Co-op run's from now on.
local function enter(state: CoopSync.State, players: { number })
	local fromMenu = sync == nil -- not Play again, which starts a new run in the same room
	local run = CoopSync.new(DEPS, state)
	sync = run
	userIds = players
	votes = { false, false }
	rewards = nil
	local lessons = (state :: any).tutorial
	tutorial = if lessons then { lesson = lessons.lesson, done = lessons.done, pending = nil } else nil
	lessonToken += 1
	if tutorial then
		notify(tutorialStartedListeners)
	end
	MenuController.leaveForGame()
	GameController.attachSource(if tutorial then tutorialSource else source, {
		own = CoopSession.slotsOf(run.seat),
		partnerName = partnerName(),
		partnerUserId = players[3 - run.seat],
		fitName = tutorial ~= nil,
	})
	GameController.sourceReplaced()
	refreshPlayAgain()
	startClock(run)
	tutorialChanged()
	if fromMenu and not tutorial then
		if not intro then
			intro = CoopIntroView.new(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
		end
		local view = intro :: CoopIntroView.CoopIntroView
		view:show(
			{ name = "You", userId = Players.LocalPlayer.UserId },
			{ name = partnerName(), userId = players[3 - state.seat] }
		)
		introToken += 1
		local token = introToken
		task.delay(INTRO_SECONDS, function()
			if token == introToken and intro then
				intro:hide()
			end
		end)
	end
end

-- The partner has gone (no rejoin): every piece is the player's already, so Continue solo only closes the card.
local function askToPlayOn(how: PartnerLeftView.How, run: CoopSync.CoopSync)
	if not partnerGone then
		partnerGone = PartnerLeftView.new(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
	end
	local view = partnerGone :: PartnerLeftView.PartnerLeftView
	local me = Players.LocalPlayer
	view:open({
		how = how,
		you = { name = me.DisplayName, userId = me.UserId },
		partner = { name = partnerName(), userId = userIds[3 - run.seat] },
		countedScore = run:session().countedScore,
		onSolo = function() end,
		onMenu = GameController.requestMenu,
	})
end

local function onState(state: any, reason: unknown)
	if
		typeof(state) ~= "table"
		or typeof(state.runId) ~= "number"
		or typeof(state.seq) ~= "number"
		or typeof(state.seat) ~= "number"
		or typeof(state.session) ~= "table"
		or typeof(state.userIds) ~= "table"
	then
		return
	end
	if reason == "start" then
		enter(state, state.userIds)
		return
	end
	local run = sync
	if not run then
		return -- not in a run (any more): a late answer
	end
	if reason == "revive" then
		rewards = nil -- the run goes on; its next game over brings what it has earned by then
		Audio.play("revive")
	end
	userIds = state.userIds
	votes = { false, false }
	local lessons = tutorial
	if lessons and state.tutorial then
		lessons.lesson, lessons.done, lessons.pending = state.tutorial.lesson, state.tutorial.done, nil
		lessonToken += 1
	end
	run:reset(state)
	GameController.sourceReplaced()
	refreshPlayAgain()
	refreshTakeOver()
	if lessons and lessons.done then
		presentTutorialComplete(0)
	end
	tutorialChanged()
	if (reason == "left" or reason == "lost") and not tutorial and not run:session().session.isOver then
		askToPlayOn(reason, run)
	end
end

local function onMove(
	runId: number,
	seq: number,
	seat: number,
	moveId: number,
	slot: number,
	x: number,
	y: number,
	score: number,
	set: { string }?,
	isOver: boolean,
	takeOverAt: number?
)
	local run = sync
	if not run then
		return
	end
	local applied = run:applyMove({
		runId = runId,
		seq = seq,
		seat = seat,
		moveId = moveId,
		slot = slot,
		x = x,
		y = y,
		score = score,
		set = set,
		isOver = isOver,
		takeOverAt = takeOverAt,
	})
	if applied.kind == "resync" then
		requestState(applied.reason)
	elseif applied.kind == "applied" then
		if not applied.mine then
			partnerAimToken += 1 -- the partner has placed the piece they were aiming
			GameController.showPartnerAim(nil)
		end
		GameController.sourceChanged(applied.result, applied.mine)
		refreshTakeOver()
		tutorialChanged()
	end
end

-- A piece was turned, by the player (the server confirms it) or by the partner (their tray shows it from now on).
local function onTurn(
	runId: number,
	seq: number,
	seat: number,
	moveId: number,
	slot: number,
	charged: ("free" | "paid")?
)
	local run = sync
	if not run then
		return
	end
	local applied = run:applyTurn({
		runId = runId,
		seq = seq,
		seat = seat,
		moveId = moveId,
		slot = slot,
		charged = charged,
	})
	if applied.kind == "resync" then
		requestState(applied.reason)
	elseif applied.kind == "applied" then
		GameController.sourceChanged(nil, applied.mine) -- draws the partner's turned piece
		refreshTakeOver()
	end
end

-- Everything that happens in the run, in the order the server took it (one remote, so the order is kept).
local function onEvent(kind: unknown, ...: any)
	if kind == "lesson" then
		onLesson(...)
		return
	end
	loadLesson() -- the partner is already playing the next lesson: it has to be on screen first
	if kind == "move" then
		onMove(...)
	elseif kind == "turn" then
		onTurn(...)
	end
end

local function onReject(runId: number, moveId: number)
	local run = sync
	if run then
		run:reject(runId, moveId)
		GameController.sourceChanged(nil, true) -- the piece goes back to its tray
		tutorialChanged()
	end
end

-- What the finished run earned: shown on the Game Over panel, which may open a moment later.
local function onRewards(runId: number, earned: GameController.RunRewards)
	local run = sync
	if not run or runId ~= run.runId then
		return
	end
	rewards = earned
	local views = GameController.getViews()
	-- A run that earned nothing (the tutorial played again) shows no "+0 EXP" bar, however late this comes.
	if views and views.hud:isGameOverOpen() and (earned.expGained > 0 or #earned.titles > 0) then
		views.hud:showRewards(earned)
	end
end

local function onVotes(newVotes: { boolean })
	if sync and typeof(newVotes) == "table" then
		votes = { newVotes[1] == true, newVotes[2] == true }
		refreshPlayAgain()
	end
end

-- Presses Continue solo or Back to menu on the card that comes when the partner has gone; for the Studio debug bridge.
function CoopRunController.pressPartnerGone(button: "solo" | "menu")
	if partnerGone then
		partnerGone:press(button)
	end
end

-- Presses Take over for the player (the button does the same); for the Studio debug bridge.
function CoopRunController.takeOver()
	source.takeOver()
end

-- Where the Co-op tutorial on this screen is, or nil.
function CoopRunController.getTutorial(): Tutorial?
	local run = sync
	local lessons = tutorial
	if not run or not lessons then
		return nil
	end
	return {
		lesson = lessons.lesson,
		done = lessons.done,
		swapping = lessons.pending ~= nil,
		coop = run:session(),
	}
end

-- Called when a tutorial run begins.
function CoopRunController.onTutorialStarted(callback: () -> ())
	table.insert(tutorialStartedListeners, callback)
end

-- Called after anything in the tutorial changed: a move of either player, a new lesson, a resync.
function CoopRunController.onTutorialChanged(callback: () -> ())
	table.insert(tutorialChangedListeners, callback)
end

-- Called when a lesson is passed, starts over or was the last, before the new board is shown. `contribution` is what
-- each seat's pieces have scored.
function CoopRunController.onTutorialStep(callback: (step: CoopTutorialSync.Step, contribution: { number }) -> ())
	table.insert(tutorialStepListeners, callback)
end

-- The tutorial's Skip: it isn't offered again, and the Co-op screen opens.
function CoopRunController.skipTutorial()
	if not tutorial then
		return
	end
	CoopController.dismissTutorial()
	leaveTutorial()
	MenuController.openCoop()
end

-- Whether a Co-op run is on this player's screen.
function CoopRunController.isActive(): boolean
	return sync ~= nil
end

-- For the Studio debug bridge.
function CoopRunController.describe(): string
	local run = sync
	if not run then
		return "no Co-op run"
	end
	local shown = run:session()
	local gone = if partnerGone then partnerGone:describe() else "closed"
	return `run={run.runId} seat={run.seat} seq={run.seq} pending={run:pendingCount()} partner="{partnerName()}" left={partnerLeft()} score={shown.session.score} counted={shown.countedScore} over={shown.session.isOver} revives={shown.session.revivesUsed} free={table.concat(
		shown.freeRotations,
		"/"
	)} votes={tostring(votes[1])}/{tostring(votes[2])} takeOverAt={run.takeOverAt} status="{statusText()}" partnerGone={gone}`
end

function CoopRunController.start(_self: any)
	Net.CoopState.OnClientEvent:Connect(onState)
	Net.CoopEvent.OnClientEvent:Connect(onEvent)
	Net.CoopReject.OnClientEvent:Connect(onReject)
	Net.CoopRematchVotes.OnClientEvent:Connect(onVotes)
	Net.CoopRewards.OnClientEvent:Connect(onRewards)
	Net.CoopPartnerHover.OnClientEvent:Connect(onPartnerAim)
	DragController.onAim(onAim)
	-- Leaving the room (or being put out of it) ends the run on this screen; the menu comes back.
	CoopController.onRoomChanged(function(room)
		if room == nil and sync then
			detach()
			MenuController.show()
		end
	end)
end

return CoopRunController
