--!strict
-- The Co-op tutorial on screen, on top of its run (CoopRunController plays it): the same overlay as the solo
-- tutorial's (a speech bubble just above the tray, Skip in the top right corner, the hand showing a move), saying
-- what the lesson asks, outlining which pieces are the player's, and answering a touch on Blocky's pieces. The
-- server decides every lesson; this only draws.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CoopTutorial = require(ReplicatedStorage.Shared.CoopTutorial)
local CoopRunController = require("./CoopRunController")
local CoopTutorialSync = require("../Util/CoopTutorialSync")
local Format = require("../Views/Format")
local GameController = require("./GameController")
local GamepadController = require("./GamepadController")
local Theme = require("../Views/Theme")
local TutorialView = require("../Views/TutorialView")

local SIZE = Config.GRID_SIZE
local DEPS: CoopTutorialSync.Deps = { CoopTutorial = CoopTutorial }

local CoopTutorialController = {}

local view: TutorialView.TutorialView? = nil
local owning = false -- the overlay is up: the layout, the bar and the tray's marks are this controller's
local praise: { title: string, subtitle: string }? = nil -- what the bubble says for a moment
local praiseToken = 0
local shownTitle, shownSubtitle = "", "" -- for the Studio debug bridge

local function getViews(): GameController.Views
	return GameController.getViews() :: GameController.Views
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
end

-- The player's slots to outline in this lesson: the ones that still hold a piece.
local function markedSlots(state: CoopRunController.Tutorial): { number }?
	local marked = CoopTutorialSync.markedSlots(DEPS, state.lesson)
	if not marked or state.swapping then
		return nil
	end
	local holding = {}
	for _, slot in marked do
		if state.coop.session.tray[slot] then
			table.insert(holding, slot)
		end
	end
	return holding
end

local function updateHint(tutorialView: TutorialView.TutorialView, state: CoopRunController.Tutorial)
	local views = getViews()
	local suggestion = if state.swapping then nil else CoopTutorialSync.suggestion(DEPS, state.lesson, state.coop)
	local marked = markedSlots(state)
	if not suggestion then
		clearHint(tutorialView)
		views.tray:setMarked(marked)
		return
	end
	local slot, x, y, piece = suggestion.slot, suggestion.x, suggestion.y, suggestion.piece
	-- Where both of the player's pieces are marked as theirs, neither is faded.
	views.tray:setHint(if marked then nil else slot)
	views.tray:setMarked(marked)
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

local function updateBubble(tutorialView: TutorialView.TutorialView, state: CoopRunController.Tutorial)
	local key, title, subtitle, progress
	if praise then
		key, title, subtitle = `praise{praiseToken}`, praise.title, praise.subtitle
	else
		title, subtitle =
			CoopTutorialSync.copy(DEPS, state.lesson, state.coop, GamepadController.textMode(), Format.withCommas)
		-- The key follows what is being asked, not the counting score, so the bubble pops only on news.
		key = `lesson{state.lesson}:{subtitle}`
		if CoopTutorial.LESSONS[state.lesson].goal == "score" then
			progress = state.coop.session.score / CoopTutorial.TARGET_SCORE
		end
	end
	shownTitle, shownSubtitle = title, subtitle
	tutorialView:showBubble(key, title, subtitle, progress)
end

-- Draws the overlay for where the tutorial is, or takes it down once its run has left the screen.
local function update()
	local tutorialView = view
	if not tutorialView then
		return
	end
	local state = CoopRunController.getTutorial()
	if not state then
		if owning then
			owning = false
			praise = nil
			praiseToken += 1
			tutorialView:setSkipVisible(false)
			tutorialView:hideBubble()
			clearHint(tutorialView)
			getViews().tray:setMarked(nil)
			getViews().hud:setTutorialBar(false)
		end
		return
	end
	owning = true
	local views = getViews()
	views.gui.setVariant("tutorial")
	views.hud:setTutorialBar(true)
	tutorialView:setSkipVisible(not state.done)
	if state.done then
		-- The layout stays behind the "Tutorial complete" panel, so nothing moves under it.
		tutorialView:hideBubble()
		clearHint(tutorialView)
		views.tray:setMarked(nil)
		return
	end
	updateBubble(tutorialView, state)
	updateHint(tutorialView, state)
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

-- For the Studio debug bridge.
function CoopTutorialController.describe(): string
	local state = CoopRunController.getTutorial()
	if not state then
		return "no Co-op tutorial"
	end
	local suggestion = CoopTutorialSync.suggestion(DEPS, state.lesson, state.coop)
	return `lesson={state.lesson} done={state.done} swapping={state.swapping} score={state.coop.session.score} bubble="{shownTitle}" / "{shownSubtitle}" hint={if suggestion
		then `slot{suggestion.slot}@{suggestion.x},{suggestion.y}`
		else "none"}`
end

-- For the Studio debug bridge: as if the player had pressed on the piece in `slot`.
function CoopTutorialController.touch(slot: number)
	local state = CoopRunController.getTutorial()
	if
		state
		and not state.done
		and state.coop.session.tray[slot]
		and not state.coop:mayPlace(CoopTutorial.PLAYER_SEAT, slot)
	then
		say(CoopTutorialSync.refusal(DEPS))
	end
end

function CoopTutorialController.start(_self: any)
	local views = GameController.getViews()
	while not views do
		task.wait()
		views = GameController.getViews()
	end
	local tutorialView = TutorialView.new(views.gui.dragLayer, CoopRunController.skipTutorial)
	view = tutorialView
	local bubbleArea = views.gui.bubbleArea
	tutorialView:setPlacement(function(): (Vector2, Vector2)
		return bubbleArea.AbsolutePosition, bubbleArea.AbsoluteSize
	end, function(): number
		return getViews().hud:pauseHeight()
	end)
	local function relayout()
		tutorialView:relayout()
	end
	bubbleArea:GetPropertyChangedSignal("AbsolutePosition"):Connect(relayout)
	bubbleArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	views.hud:onPauseMoved(relayout)

	-- The partner's pieces can't be picked up; pressing on one says so.
	for slot, hitbox in views.tray.hitboxes do
		hitbox.InputBegan:Connect(function(input: InputObject)
			local pressed = input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			if pressed then
				CoopTutorialController.touch(slot)
			end
		end)
	end

	-- Deferred: the solo tutorial's controller hears the same news and takes its own overlay down first.
	GameController.onSessionReplaced(function()
		task.defer(update)
	end)
	CoopRunController.onTutorialChanged(update)
	CoopRunController.onTutorialStarted(function()
		praise = nil
		praiseToken += 1
	end)
	CoopRunController.onTutorialStep(function(step, contribution)
		praise = nil
		praiseToken += 1
		local title, subtitle = CoopTutorialSync.praise(DEPS, step, contribution)
		if title and subtitle then
			say(title, subtitle)
		else
			update()
		end
	end)
	-- The bubble's wording follows the device in use.
	GamepadController.onTextModeChanged(function()
		if owning then
			update()
		end
	end)

	update() -- the run may have started before this controller did
end

return CoopTutorialController
