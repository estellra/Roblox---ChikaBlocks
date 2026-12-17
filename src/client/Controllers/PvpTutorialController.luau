--!strict
-- The PVP tutorial on screen (docs/PHASE7.md, M33), on top of its lessons (PvpRunController plays them as matches of
-- kind "tutorial"): the same overlay as the other tutorials (a speech bubble just above the tray, Skip in the top right
-- corner, the hand showing a move), saying what the lesson asks and the rule with its number. Also the popup that
-- offers it ("New to PVP?") before Ranked, Practice, a Duel and accepting a Duel; "How PVP works" on the queue screen;
-- the PVP rules page with its switch for the in-match tips. The server decides every lesson; this only draws.
--
-- The menu, the queue screen and the Co-op screen reach this through PvpTutorialHooks, which this fills in, because
-- this controller requires them.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CoopController = require("./CoopController")
local CoopPromptView = require("../Views/CoopPromptView")
local GameController = require("./GameController")
local GamepadController = require("./GamepadController")
local MenuController = require("./MenuController")
local Net = require(ReplicatedStorage.Shared.Net)
local PvpRulesView = require("../Views/PvpRulesView")
local PvpRunController = require("./PvpRunController")
local PvpTutorial = require(ReplicatedStorage.Shared.PvpTutorial)
local PvpTutorialHooks = require("../Util/PvpTutorialHooks")
local Theme = require("../Views/Theme")
local TutorialView = require("../Views/TutorialView")

local SIZE = Config.GRID_SIZE
local IS_STUDIO = RunService:IsStudio()
local REFRESH_SECONDS = 0.25 -- the bubble follows the tray's lock while a lesson is on
local CARD_OVERLAP = 16 -- past the card's bottom edge, so none of the card shows around a bubble over it
local LESSON_MINUTES = 2 -- about how long lessons 1 to 5 take, for the popup

local PvpTutorialController = {}

local view: TutorialView.TutorialView? = nil
local prompt: CoopPromptView.CoopPromptView? = nil
local rules: PvpRulesView.PvpRulesView? = nil
local owning = false -- the overlay is up: the bubble, Skip and the hand are this controller's
local seen = false -- dismissed, skipped or started here, before the server's Profile says so
local praise: { title: string, subtitle: string }? = nil -- what the bubble says for a moment
local praiseToken = 0
local hintsOn: boolean? = nil -- the tips switch as last pressed here, until the profile says
local shownTitle, shownSubtitle = "", "" -- for the Studio debug bridge
local lastRefusal: string? = nil
local shownHint: string? = nil -- of the hint on screen
local shownKey = "" -- of the words in the bubble
-- What the lesson just passed taught, until the next one's board is here; `intro`: showing the match's words instead.
local passed: { lesson: number, title: string, subtitle: string, intro: boolean }? = nil
local update: () -> () -- defined below; the Next button needs it

local function getViews(): GameController.Views
	return GameController.getViews() :: GameController.Views
end

local function profile(): any
	return GameController.getProfile()
end

-- Whether to offer the tutorial before PVP: the player has done the solo one, hasn't had or dismissed this one, and
-- is in no room and no match.
local function shouldOffer(): boolean
	local current = profile()
	return current ~= nil
		and current.tutorialDone == true
		and current.pvpTutorialDone == false
		and not seen
		and not PvpRunController.isActive()
		and CoopController.getRoom() == nil
end

-- Asks the server for the tutorial; its first lesson takes over the screen when it arrives.
local function startTutorial()
	seen = true
	lastRefusal = nil
	Net.PvpTutorialStart:FireServer()
end

-- "Don't ask again", or Skip inside the tutorial: the server is told. `playing`: the box was ticked and the player is
-- going on to play it, which is no skip to count.
local function dismiss(playing: boolean)
	seen = true
	Net.PvpTutorialSkip:FireServer(playing)
end

local function offer(onSkip: () -> (), declines: string?, onDecline: (() -> ())?): boolean
	local popup = prompt
	if not popup or not shouldOffer() then
		return false
	end
	local minutes = LESSON_MINUTES + math.ceil(Config.PVP.MATCH_SECONDS / 60)
	popup:open({
		title = "New to PVP?",
		body = `Learn attacks, garbage and blocking first (about {minutes} min)`,
		declines = declines,
		onPlay = function(neverAgain: boolean)
			if neverAgain then
				dismiss(true)
			end
			if onDecline then
				onDecline()
			end
			startTutorial()
		end,
		onSkip = function(neverAgain: boolean)
			seen = true -- not offered again this session; "Don't ask again" makes it for good
			if neverAgain then
				dismiss(false)
			end
			onSkip()
		end,
		onClose = function()
			if onDecline then
				onDecline()
			end
		end,
	})
	return true
end

local function hintsEnabled(): boolean
	if hintsOn ~= nil then
		return hintsOn
	end
	local current = profile()
	return current == nil or current.pvpHints ~= false
end

local rulesClosed: (() -> ())? = nil -- what openRules was asked to run when the page closes

local function closeRules()
	if rules then
		rules:close()
	end
	local callback = rulesClosed
	rulesClosed = nil
	if callback then
		callback()
	end
end

local function openRules(onClose: (() -> ())?)
	local page = rules
	if not page then
		return
	end
	closeRules() -- one page at a time: a caller's onClose from before still runs
	rulesClosed = onClose
	page:setRules(PvpTutorial.rules())
	page:setHints(hintsEnabled())
	page:open()
end

local function targetRects(piece: any, x: number, y: number): { TutorialView.Rect }
	local grid = getViews().board.grid
	local cell = grid.AbsoluteSize.X / SIZE
	local pad = cell * 0.04
	local rects = {}
	for _, offset in piece.cells do
		table.insert(rects, {
			x = grid.AbsolutePosition.X + (x + offset.x) * cell + pad,
			y = grid.AbsolutePosition.Y + (y + offset.y) * cell + pad,
			width = cell - 2 * pad,
			height = cell - 2 * pad,
		})
	end
	return rects
end

local function clearHint(tutorialView: TutorialView.TutorialView)
	tutorialView:hideHint()
	tutorialView:pointAt(nil)
	getViews().tray:setHint(nil)
	shownHint = nil
end

local function updateHint(tutorialView: TutorialView.TutorialView, state: any, session: any)
	local suggestion = if state.swapping then nil else PvpTutorial.suggestion(state.lesson, session.game)
	if not suggestion then
		clearHint(tutorialView)
		return
	end
	local slot, x, y, piece = suggestion.slot, suggestion.x, suggestion.y, suggestion.piece
	-- update() runs several times a second: showing the same hint again would restart the hand and blink the cells.
	local key = `{state.lesson}:{slot}:{x}:{y}:{piece.id}`
	if key == shownHint then
		return
	end
	shownHint = key
	getViews().tray:setHint(slot)
	GamepadController.select(slot) -- so Space or A act on the piece pointed at
	tutorialView:pointAt(function(): Vector2
		return getViews().tray:center(slot)
	end)
	tutorialView:showHint({
		from = function(): Vector2
			return getViews().tray:center(slot)
		end,
		to = function(): Vector2
			local grid = getViews().board.grid
			local cell = grid.AbsoluteSize.X / SIZE
			return grid.AbsolutePosition + Vector2.new((x + piece.width / 2) * cell, (y + piece.height / 2) * cell)
		end,
		targets = function(): { TutorialView.Rect }
			return targetRects(piece, x, y)
		end,
	})
end

-- Next on what a passed lesson taught: before the match lesson, its own words come first, with Start.
local function pressNext()
	local card = passed
	if not card then
		return
	end
	if card.lesson + 1 == PvpTutorial.MATCH_LESSON and not card.intro then
		card.intro = true
		update()
	else
		PvpRunController.nextLesson() -- the card stays until the next lesson's board is here
	end
end

-- What the bubble says: what a passed lesson taught (with its button), "Try again!" for a moment, or the lesson's
-- words. The words only change when the player does something.
local function updateBubble(tutorialView: TutorialView.TutorialView, state: any)
	local key, title, subtitle
	local action: TutorialView.Action? = nil
	local card = passed
	if card then
		if card.intro then
			local copy = PvpTutorial.copy(card.lesson + 1)
			key, title, subtitle = "intro", copy.title, copy.body
			action = { text = "Start", press = pressNext }
		else
			key, title, subtitle = `passed{card.lesson}`, card.title, card.subtitle
			action = { text = "Next", press = pressNext }
		end
	elseif praise then
		key, title, subtitle = `praise{praiseToken}`, praise.title, praise.subtitle
	elseif PvpTutorial.isMatch(state.lesson) then
		tutorialView:hideBubble() -- the match is played without it
		shownTitle, shownSubtitle = "", ""
		return
	else
		local copy = PvpTutorial.copy(state.lesson)
		key, title, subtitle = `lesson{state.lesson}`, copy.title, copy.body
	end
	local isNew = key ~= shownKey
	shownKey, shownTitle, shownSubtitle = key, title, subtitle
	tutorialView:showBubble(key, title, subtitle, nil, action)
	if isNew and action and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = tutorialView:actionButton()
	end
end

-- Draws the overlay for where the tutorial is, or takes it down once its lessons have left the screen.
function update()
	local tutorialView = view
	if not tutorialView then
		return
	end
	local state = PvpRunController.getTutorial()
	local session = PvpRunController.getTutorialSession()
	if not state or not session then
		if owning then
			owning = false
			passed, shownKey = nil, ""
			praise = nil
			praiseToken += 1
			tutorialView:setSkipVisible(false)
			tutorialView:hideBubble()
			clearHint(tutorialView)
		end
		return
	end
	owning = true
	if not state.swapping then
		passed = nil
	end
	tutorialView:setSkipVisible(not state.done)
	if state.done then
		tutorialView:hideBubble() -- the result panel is up
		clearHint(tutorialView)
		return
	end
	updateBubble(tutorialView, state)
	updateHint(tutorialView, state, session)
end

local function say(title: string, subtitle: string)
	praiseToken += 1
	local token = praiseToken
	praise = { title = title, subtitle = subtitle }
	task.delay(Theme.Motion.Tip, function()
		if token == praiseToken then
			praise = nil
			update()
		end
	end)
	update()
end

-- Skip inside the tutorial: it isn't offered again, and the screen goes back to the menu.
local function skip()
	if not PvpRunController.getTutorial() then
		return
	end
	dismiss(false)
	PvpRunController.leaveTutorial()
	MenuController.show()
end

-- For the Studio debug bridge.
function PvpTutorialController.describe(): string
	local state = PvpRunController.getTutorial()
	local popup = if prompt then prompt:describe() else "no popup"
	local page = if rules then rules:describe() else "no rules page"
	if not state then
		return `no PVP tutorial (offer={shouldOffer()} refused={lastRefusal}) | {popup} | {page}`
	end
	local session = PvpRunController.getTutorialSession()
	local suggestion = if session then PvpTutorial.suggestion(state.lesson, session.game) else nil
	return `lesson={state.lesson}/{state.total} swapping={state.swapping} done={state.done} bubble="{shownTitle}" / "{string.gsub(
		shownSubtitle,
		"\n",
		" | "
	)}" hint={if suggestion then `slot{suggestion.slot}@{suggestion.x},{suggestion.y}` else "none"} | {popup} | {page}`
end

-- For the Studio debug bridge: the bubble's Next or Start ("next"), the popup's buttons ("play", "skip", "again",
-- "close"), the overlay's Skip ("quit"),
-- the rules page ("rules", "rulesclose", "hints").
function PvpTutorialController.press(button: string)
	if button == "next" then
		pressNext()
	elseif button == "quit" then
		skip()
	elseif button == "rules" then
		openRules()
	elseif button == "rulesclose" then
		closeRules()
	elseif button == "hints" then
		local on = not hintsEnabled()
		hintsOn = on
		Net.PvpHints:FireServer(on)
		if rules then
			rules:setHints(on)
		end
	elseif prompt then
		prompt:press(button :: any)
	end
end

-- For the Studio debug bridge: offers the tutorial as the menu's Ranked button would (true when the popup came up).
function PvpTutorialController.offer(): boolean
	return offer(function() end)
end

function PvpTutorialController.start(_self: any)
	local views = GameController.getViews()
	while not views do
		task.wait()
		views = GameController.getViews()
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	prompt = CoopPromptView.new(playerGui)
	rules = PvpRulesView.new(playerGui, {
		onClose = function()
			PvpTutorialController.press("rulesclose")
		end,
		onToggleHints = function()
			PvpTutorialController.press("hints")
		end,
	})

	local tutorialView = TutorialView.new(views.gui.dragLayer, skip)
	tutorialView.grows = true
	view = tutorialView
	local bubbleArea = views.gui.bubbleArea
	local opponentArea = views.gui.opponentArea
	tutorialView:setPlacement(function(): (Vector2, Vector2)
		if bubbleArea.Parent then
			return bubbleArea.AbsolutePosition, bubbleArea.AbsoluteSize
		end
		-- A short screen has no bubble row: the bubble covers the opponent's board (their name stays in sight), its
		-- tail reaching below it.
		local card = opponentArea:FindFirstChild("Body", true) :: GuiObject? or opponentArea
		-- 2 px more each side: the card's outline would show past the bubble's.
		return card.AbsolutePosition - Vector2.new(2, 0), card.AbsoluteSize + Vector2.new(4, CARD_OVERLAP)
	end, function(): number
		return getViews().hud:pauseHeight()
	end)
	local function relayout()
		tutorialView:relayout()
	end
	bubbleArea:GetPropertyChangedSignal("AbsolutePosition"):Connect(relayout)
	bubbleArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	opponentArea:GetPropertyChangedSignal("AbsolutePosition"):Connect(relayout)
	opponentArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	views.hud:onPauseMoved(relayout)

	PvpTutorialHooks.offer = offer
	PvpTutorialHooks.start = startTutorial
	PvpTutorialHooks.openRules = openRules
	PvpTutorialHooks.dismissOffer = function()
		if prompt then
			prompt:close()
		end
	end
	PvpTutorialHooks.closeAll = function()
		closeRules()
		PvpTutorialHooks.dismissOffer()
	end
	PvpTutorialHooks.isPrompting = function(): boolean
		return prompt ~= nil and prompt:isOpen()
	end
	PvpTutorialHooks.isRulesOpen = function(): boolean
		return rules ~= nil and rules:isOpen()
	end

	-- Deferred: the other tutorials' controllers hear the same news and take their own overlays down first.
	GameController.onSessionReplaced(function()
		task.defer(update)
	end)
	PvpRunController.onTutorialChanged(update)
	PvpRunController.onTutorialStep(function(step)
		if step.event == "refused" then
			lastRefusal = step.reason
			if IS_STUDIO then
				warn(`[ChikaBlock] the PVP tutorial was refused: {step.reason}`)
			end
			return
		end
		praise = nil
		praiseToken += 1
		local title, subtitle = PvpTutorial.praise(step.event :: any, step.lesson or 1)
		if step.event == "next" and title and subtitle then
			passed = { lesson = step.lesson or 1, title = title, subtitle = subtitle, intro = false }
			update()
		elseif title and subtitle then
			say(title, subtitle)
		else
			update()
		end
	end)
	GameController.onProfileChanged(function()
		hintsOn = nil -- the server's word from now on
		if rules then
			rules:setHints(hintsEnabled())
		end
	end)
	-- Enter presses Next / Start (a gamepad has the button selected).
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.Return and owning and passed then
			pressNext()
		end
	end)
	-- The overlay follows what the game does without telling it (a hint's piece moved, a screen resized).
	task.spawn(function()
		while true do
			task.wait(REFRESH_SECONDS)
			if owning and not praise then
				update()
			end
		end
	end)

	update() -- a lesson may have started before this controller did
end

return PvpTutorialController
