--!strict
-- The solo tutorial on screen, on top of a tutorial run: a speech bubble above the tray says what the lesson asks
-- (free play: the score toward the target), Skip sits in the top right corner, the score bar keeps only its pause
-- button, and while a lesson's board is untouched a hint shows the move. The server decides when a lesson is passed
-- (GameController applies it); this only draws.
-- Skip ends the tutorial: the server counts it as done and a normal run starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Tutorial = require(ReplicatedStorage.Shared.Tutorial)
local GameController = require("./GameController")
local GamepadController = require("./GamepadController")
local TutorialSync = require("../Util/TutorialSync")
local Format = require("../Views/Format")
local Theme = require("../Views/Theme")
local TutorialView = require("../Views/TutorialView")

local SIZE = Config.GRID_SIZE

local TutorialController = {}

local view: TutorialView.TutorialView? = nil
local deps: TutorialSync.Deps = { Tutorial = Tutorial, Pieces = Pieces }
local praise: { title: string, subtitle: string }? = nil -- what the bubble says for a moment after a lesson
local praiseToken = 0
local closed = false -- the menu was asked for: nothing shows until the next run
local barTaken = false -- the score bar is down to its pause button
-- The overlay, the layout and the tray's hint are this controller's. While they aren't (any other run), it leaves
-- them alone: the Co-op tutorial uses the same ones.
local owning = false

local function getViews(): GameController.Views
	return GameController.getViews() :: GameController.Views
end

-- The tutorial being played on screen, if the tutorial's overlay belongs there.
local function active(): GameController.TutorialState?
	local state = GameController.getTutorial()
	return if state and not state.done and not closed then state else nil
end

-- The layout with room for the bubble, from the tutorial's start until its run leaves the screen (it stays behind
-- the "Tutorial complete" panel, so nothing moves under it).
local function updateLayout()
	local gui = getViews().gui
	if GameController.getTutorial() and not closed then
		gui.setVariant("tutorial")
	elseif gui.getVariant() == "tutorial" then
		gui.setVariant("normal")
	end
end

local function updateBubble(tutorialView: TutorialView.TutorialView)
	local views = getViews()
	updateLayout()
	local state = active()
	local on = state ~= nil
	if barTaken ~= on then
		barTaken = on
		views.hud:setTutorialBar(on)
	end
	tutorialView:setSkipVisible(on)
	if not state then
		tutorialView:hideBubble()
		return
	end
	if praise then
		tutorialView:showBubble(`praise{praiseToken}`, praise.title, praise.subtitle)
		return
	end
	local session = GameController.getSession()
	local key = `lesson{state.lesson}`
	local title, subtitle = TutorialSync.copy(deps, state.lesson, GamepadController.textMode())
	local goal = Tutorial.LESSONS[state.lesson].goal :: any
	if goal.kind == "score" then
		local score = `Score {Format.withCommas(session.score)} / {Format.withCommas(goal.count)}`
		tutorialView:showBubble(key, score, subtitle, session.score / goal.count)
		return
	end
	if goal.kind == "combo" and session.combo.combo > 0 then
		subtitle = `Combo x{session.combo.combo} of x{goal.count}`
	end
	tutorialView:showBubble(key, title, subtitle)
end

-- The screen rectangle of each cell the suggested piece would fill.
local function targetRects(piece: Pieces.Piece, x: number, y: number): { TutorialView.Rect }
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

local function updateHint(tutorialView: TutorialView.TutorialView)
	local views = getViews()
	local state = active()
	local suggestion = if state and not state.swapping
		then TutorialSync.suggestion(deps, state.lesson, GameController.getSession())
		else nil
	if not suggestion then
		tutorialView:hideHint()
		tutorialView:pointAt(nil)
		views.tray:setHint(nil)
		return
	end
	local slot = suggestion.slot
	views.tray:setHint(slot)
	GamepadController.select(slot) -- so R, Space or A act on the piece pointed at
	tutorialView:pointAt(function(): Vector2
		return getViews().tray:center(slot)
	end)
	if suggestion.kind == "turn" then
		tutorialView:showHint({
			from = function(): Vector2
				return getViews().tray:rotateCenter(slot)
			end,
			targets = function(): { TutorialView.Rect }
				return {}
			end,
		})
		return
	end
	local move = suggestion :: any
	local piece: Pieces.Piece, x: number, y: number = move.piece, move.x, move.y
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

local function clearPraise()
	praiseToken += 1
	praise = nil
end

function TutorialController.isHintVisible(): boolean
	return view ~= nil and view:isHintVisible()
end

function TutorialController.start(_self: any)
	local views = GameController.getViews()
	while not views do
		task.wait()
		views = GameController.getViews()
	end
	local tutorialView = TutorialView.new(views.gui.dragLayer, GameController.restart)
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

	-- Draws the overlay, or takes it down once when the tutorial has left the screen.
	local function update()
		local mine = GameController.getTutorial() ~= nil and not closed
		if not mine and not owning then
			return
		end
		owning = mine
		updateBubble(tutorialView)
		updateHint(tutorialView)
	end

	GameController.onSessionReplaced(function()
		closed = false
		if GameController.getSession().moveCount == 0 then
			clearPraise()
		end
		update()
	end)

	GameController.onMovePlayed(update)

	GameController.onPieceTurned(function()
		if owning then
			updateHint(tutorialView)
		end
	end)

	GameController.onTutorialStep(function(step)
		clearPraise()
		local token = praiseToken
		if step.event ~= "done" then
			local title, subtitle = TutorialSync.flash(deps, step)
			praise = { title = title, subtitle = subtitle }
			task.delay(Theme.Motion.Tip, function()
				if token == praiseToken then
					praise = nil
					if owning then
						updateBubble(tutorialView)
					end
				end
			end)
		end
		update()
	end)

	GameController.onMenuRequested(function()
		closed = true
		clearPraise()
		update()
	end)

	-- The bubble's wording follows the device in use.
	GamepadController.onTextModeChanged(function()
		if active() then
			updateBubble(tutorialView)
		end
	end)

	update() -- the run may have started before this controller did
end

return TutorialController
