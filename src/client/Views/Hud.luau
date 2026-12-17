--!strict
-- The top bar (see HudBar), gains floating over the board after line clears, and the two panels over the
-- game: game over, with what the run earned (EXP bar, level up, new titles) once the server's RunRewards
-- arrive, and pause. A Co-op run uses the same panels with the team's score, each player's share and a Play
-- again that waits for the partner, and a Take over button over the board for when the partner has gone idle. Both panels share one overlay; only one is open at a time. A panel slides up as the
-- dimmer fades in; closing drops the panel at once, so the game answers right away, and the dimmer fades out.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameSession = require(ReplicatedStorage.Shared.GameSession)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local ComboPopup = require("./ComboPopup")
local EndCard = require("./EndCard")
local Format = require("./Format")
local HudBar = require("./HudBar")
local Theme = require("./Theme")
local TutorialPanel = require("./TutorialPanel")
local create = require("./Create")

local PANEL_MARGIN = 8 -- pixels kept free above and below a panel when it has to shrink
local COMPACT_HEIGHT = 480 -- below this (phones held sideways) the game over panel goes two columns
local PANEL_REST = UDim2.fromScale(0.5, 0.5)
local PANEL_START = UDim2.fromScale(0.5, 0.57) -- where a panel starts its slide
local GAIN_POP_SCALE = 0.6 -- a gain grows from this

local RESTART_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.KeypadEnter] = true,
	[Enum.KeyCode.Space] = true,
}
local RESUME_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.KeypadEnter] = true,
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

local Hud = {}
Hud.__index = Hud

-- What a finished run earned (sent by the server with RunRewards; see GameService.RunRewards).
export type RunRewards = {
	expGained: number,
	levelBefore: number,
	expBefore: number,
	level: number,
	exp: number,
	titles: { string },
	rotations: number?, -- given for completing the tutorial the first time, with `revives`
	revives: number?,
}

export type Callbacks = {
	onRestart: () -> (),
	onMenu: () -> (),
	onPause: () -> (),
	onResume: () -> (),
	onRevive: (() -> ())?, -- the Revive button (M8); nothing shows until setRevive() is given an offer
	onTakeOver: (() -> ())?, -- the Take over button of a Co-op run
	onSettings: () -> (), -- the pause panel's Settings button
}

-- What the game over panel says about a finished Co-op run.
export type CoopGameOver = {
	score: number, -- the team's
	shares: string, -- e.g. "You 1,234  ·  Alex 980"
	note: string?, -- e.g. "Alex left: only 1,100 counts for Co-op"
	canPlayAgain: boolean, -- the partner is still in the run
	rewards: RunRewards?, -- what the run earned the player, once the server has said (it may come after the panel opens)
}

export type Hud = typeof(setmetatable(
	{} :: {
		bar: HudBar.HudBar,
		combo: ComboPopup.ComboPopup,
		popups: Frame, -- floating gain labels, over the board
		overlay: ScreenGui, -- panels (safe area)
		backdrop: ScreenGui, -- full-screen dimmer under the panels
		dim: Frame,
		dimToken: number, -- bumped when the dimmer changes direction, so a finished fade-out can tell it is stale
		gameOverPanel: Frame,
		pausePanel: Frame,
		endCard: EndCard.EndCard, -- what the game over panel is made of
		titleLabel: TextLabel,
		finalScoreLabel: TextLabel,
		finalCounter: NumberValue, -- the final score on show, counting up
		finalTween: Tween?,
		finalBestPill: Frame,
		sharesPill: Frame, -- Co-op: what each player scored, in place of the Best pill
		reviveRoot: Frame,
		reviveButton: TextButton,
		reviveLabel: TextLabel,
		reviveTag: Frame, -- on the button's right: the items held, or the Robux price
		reviveHint: TextLabel,
		layoutPanels: () -> (), -- one column or two, depending on the screen's height
		rewards: Frame, -- hidden until the run's rewards arrive
		expLabel: TextLabel,
		expFill: Frame,
		levelUpLabel: TextLabel,
		titlesLabel: TextLabel,
		tutorial: TutorialPanel.TutorialPanel, -- what the solo tutorial's panel is made of
		tutorialPanel: Frame,
		rewardsToken: number, -- bumped to stop a running EXP bar animation
		restartButton: TextButton,
		menuButton: TextButton,
		resumeButton: TextButton,
		pauseRestartButton: TextButton,
		pauseMenuButton: TextButton,
		pauseSettingsButton: TextButton,
		pauseKeysHeld: boolean, -- the Settings panel is over the pause panel and takes the keys
		pauseNote: TextLabel, -- Co-op: the run keeps going while the player is in the pause panel
		callbacks: Callbacks,
		keyConnection: RBXScriptConnection?, -- Enter / Space restart while game over is open
		pauseKeyConnection: RBXScriptConnection?, -- Enter / Space / Backspace / B resume while paused
		connections: { RBXScriptConnection },
	},
	Hud
))

local function label(name: string, text: string, font: Font, textSize: number, color: Color3, order: number): TextLabel
	return create("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = textSize,
		TextColor3 = color,
		Text = text,
	})
end

-- A panel in the overlay that grows with its content; on short screens (phones held sideways) it shrinks to
-- fit. Returns the panel and the function that re-fits it.
local function newPanel(name: string, overlay: ScreenGui, children: { Instance }, bare: boolean?): (Frame, () -> ())
	local scale = create("UIScale", { Scale = 1 })
	local panel = create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		Visible = false,
		Parent = overlay,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = Theme.Colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UISizeConstraint", { MaxSize = Vector2.new(420, math.huge) }),
		scale,
		create("UIPadding", {
			PaddingTop = UDim.new(0, 24),
			PaddingBottom = UDim.new(0, 24),
			PaddingLeft = UDim.new(0, 20),
			PaddingRight = UDim.new(0, 20),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),
	})
	if bare then
		panel.BackgroundTransparency = 1
		for _, class in { "UICorner", "UIStroke", "UIPadding", "UISizeConstraint" } do
			(panel:FindFirstChildOfClass(class) :: Instance):Destroy()
		end
	end
	for _, child in children do
		child.Parent = panel
	end

	-- Size the panel would have unscaled, against the room the overlay has. Setting the same scale again
	-- changes nothing, so this settles after one adjustment.
	local function apply()
		local current = scale.Scale
		local height = panel.AbsoluteSize.Y / current
		local available = overlay.AbsoluteSize.Y - 2 * PANEL_MARGIN
		local fitted = if height > 0 and available > 0 then math.min(1, available / height) else 1
		local width = panel.AbsoluteSize.X / current
		if bare and width > 0 then -- its width is fixed, not a share of the screen's
			fitted = math.min(fitted, (overlay.AbsoluteSize.X - 2 * PANEL_MARGIN) / width)
		end
		if math.abs(fitted - current) > 0.001 then
			scale.Scale = fitted
		end
	end

	-- Called from size signals, which the scale change fires again: run once per burst, outside the handlers, or
	-- the nested calls pile up past the engine's re-entrancy limit.
	local pending = false
	local function fit()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			apply()
		end)
	end
	return panel, fit
end

function Hud.new(
	hudArea: GuiObject,
	popupArea: GuiObject,
	cheerLayer: GuiObject,
	overlay: ScreenGui,
	backdrop: ScreenGui,
	callbacks: Callbacks
): Hud
	local colors, fonts, sizes = Theme.Colors, Theme.Fonts, Theme.TextSize

	local bar = HudBar.new(hudArea, callbacks.onPause)
	local combo = ComboPopup.new(popupArea, cheerLayer)
	local popups = create("Frame", {
		Name = "Popups",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = popupArea,
	})

	-- The dimmer covers the whole screen; the panels live in the safe-area overlay above it.
	local dim = create("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Overlay,
		BackgroundTransparency = 1, -- faded in with each panel
		BorderSizePixel = 0,
		Active = true, -- swallow clicks so nothing under the panels reacts
		Parent = backdrop,
	})

	-- Game over
	local titleLabel = EndCard.text("Title", "No more moves!", fonts.Title, 32, colors.Text, 1)
	local scoreCaption = EndCard.text("Caption", "SCORE", fonts.Label, 14, colors.TextMuted, 1)
	local finalScoreLabel = EndCard.text("FinalScore", "0", fonts.Title, 52, colors.Text, 2)
	local finalCounter = create("NumberValue", {})
	finalCounter:GetPropertyChangedSignal("Value"):Connect(function()
		finalScoreLabel.Text = Format.withCommas(math.round(finalCounter.Value))
	end)
	local scoreCard = EndCard.column("ScoreCard", 0, 0, { scoreCaption, finalScoreLabel })
	scoreCard.AutomaticSize = Enum.AutomaticSize.None
	scoreCard.BackgroundTransparency = 0
	scoreCard.BackgroundColor3 = colors.ScoreCard
	EndCard.corner(Theme.Radius.Button).Parent = scoreCard
	create("UIStroke", { Color = colors.ScoreCardEdge, Thickness = 2, Parent = scoreCard })
	-- Best, or each Co-op player's share, straddles the score card's bottom edge.
	local finalBestPill = Clay.pill({ name = "Best", text = "Best 0", icon = Theme.Images.Crown })
	local sharesPill = Clay.pill({ name = "Shares", text = "" })
	sharesPill.Visible = false
	for _, pill in { finalBestPill, sharesPill } do
		pill.AnchorPoint = Vector2.new(0.5, 0.5)
		pill.ZIndex = 2
		(pill:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = colors.ScoreCardEdge
	end
	local scoreBox = create("Frame", {
		Name = "ScoreBox",
		LayoutOrder = 2,
		BackgroundTransparency = 1,
	}, { scoreCard, finalBestPill, sharesPill })

	local expLabel = EndCard.text("Exp", "", fonts.Body, 16, colors.Text, 1)
	local expBar, expFill = EndCard.expBar(2)
	local levelUpLabel = EndCard.text("LevelUp", "", fonts.Title, sizes.Label, colors.Combo, 3)
	local titlesLabel = EndCard.text("Titles", "", fonts.Title, 16, colors.Title, 4)
	local rewards = EndCard.column("Rewards", 3, 6, { expLabel, expBar, levelUpLabel, titlesLabel })
	rewards.Visible = false
	local coopNote = EndCard.text("CoopNote", "", fonts.Body, 14, colors.TextMuted, 4)
	coopNote.Visible = false

	local lip = Theme.Spacing.ButtonLip
	local buttonSize = UDim2.new(0.8, 0, 0, 52 + lip) -- the pause panel's buttons
	local reviveRoot = Clay.button({
		name = "Revive",
		text = "", -- the icon, the word and the tag below
		style = "reward",
		order = 1,
		size = UDim2.new(1, 0, 0, 54 + lip),
	})
	reviveRoot.Visible = false -- until M8 offers a revive (see setRevive)
	local reviveLabel = create("TextLabel", {
		Name = "Label",
		LayoutOrder = 2,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = sizes.Button,
		TextColor3 = colors.RewardText,
		Text = "Revive",
	})
	local reviveWords = create("Frame", {
		Name = "Words",
		Size = UDim2.new(1, -36, 1, 0), -- off center, leaving the tag its side
		BackgroundTransparency = 1,
	}, {
		EndCard.list(8, Enum.FillDirection.Horizontal),
		create("ImageLabel", {
			Name = "Icon",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(46, 30),
			BackgroundTransparency = 1,
			Image = Theme.Images.Revive,
			ImageRectOffset = Vector2.new(0, 92), -- without the image's empty bands
			ImageRectSize = Vector2.new(512, 328),
		}),
		reviveLabel,
	})
	local reviveTag = create("Frame", {
		Name = "Tag",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BorderSizePixel = 0,
	}, {
		EndCard.corner(UDim.new(0.5, 0)),
		create("UIStroke", { Thickness = 2 }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
		create("TextLabel", {
			Name = "Text",
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = fonts.Title,
			TextSize = 16,
			TextColor3 = colors.Text,
		}),
	})
	reviveWords.Parent = Clay.face(reviveRoot)
	reviveTag.Parent = Clay.face(reviveRoot)
	local reviveHint = EndCard.text("ReviveHint", "", fonts.Body, 14, colors.TextMuted, 2)
	reviveHint.Visible = false
	local restartRoot = Clay.button({ name = "PlayAgain", text = "Play again", style = "primary" })
	local menuRoot = Clay.button({ name = "Menu", text = "Menu", style = "secondary" })
	local endCard = EndCard.new(
		{ titleLabel, scoreBox, rewards, coopNote },
		{ reviveRoot, reviveHint },
		restartRoot,
		menuRoot
	)
	local gameOverPanel, fitGameOver = newPanel("GameOverPanel", overlay, { endCard.header, endCard.card }, true)

	-- The solo tutorial's own panel: the header overlaps the card under it, so the column's padding is negative.
	local tutorial = TutorialPanel.new(overlay)
	finalCounter:GetPropertyChangedSignal("Value"):Connect(function()
		tutorial.score.Text = finalScoreLabel.Text
	end)
	local tutorialPanel, fitTutorial = newPanel("TutorialPanel", overlay, { tutorial.header, tutorial.card }, true)
	local tutorialLayout = tutorialPanel:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	tutorialLayout.Padding = UDim.new(0, -60)

	-- What happened beside what to do next on short screens (phones held sideways); stacked otherwise.
	local panelLayout = gameOverPanel:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	local function layoutGameOver()
		local size = overlay.AbsoluteSize
		local compact = size.Y > 0 and size.X > size.Y and size.Y < COMPACT_HEIGHT
		panelLayout.Padding = UDim.new(0, -endCard.arrange(compact))
		gameOverPanel.Size = UDim2.fromOffset(if compact then EndCard.WIDE_WIDTH else EndCard.WIDTH, 0)
		local cardHeight = if compact then 84 else 104
		scoreCard.Size = UDim2.new(1, 0, 0, cardHeight)
		scoreBox.Size = UDim2.new(1, 0, 0, cardHeight + 16) -- the pill's lower half
		finalBestPill.Position = UDim2.new(0.5, 0, 0, cardHeight)
		sharesPill.Position = finalBestPill.Position
		finalScoreLabel.TextSize = if compact then 40 else 52
		tutorial.arrange(compact)
		tutorialPanel.Size = UDim2.fromOffset(if compact then 600 else 340, 0)
	end
	layoutGameOver()

	-- Pause
	local resumeRoot =
		Clay.button({ name = "Resume", text = "Resume", style = "primary", order = 3, size = buttonSize })
	local pauseRestartRoot =
		Clay.button({ name = "PlayAgain", text = "Play again", style = "secondary", order = 4, size = buttonSize })
	local pauseMenuRoot =
		Clay.button({ name = "Menu", text = "Menu", style = "secondary", order = 5, size = buttonSize })
	local pauseSettingsRoot =
		Clay.button({ name = "Settings", text = "Settings", style = "secondary", order = 6, size = buttonSize })
	local pauseNote =
		label("PauseNote", "The board keeps going while you are here.", fonts.Body, 15, colors.TextMuted, 2)
	pauseNote.TextWrapped = true
	pauseNote.Visible = false
	-- One column, or two on short screens so the buttons keep their height instead of being scaled under 44 px.
	local pauseGrid = create("UIGridLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		CellPadding = UDim2.fromOffset(12, 12),
		CellSize = buttonSize,
	})
	local pauseChoices = create("Frame", {
		Name = "Choices",
		LayoutOrder = 3,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, { pauseGrid })
	for _, root in { resumeRoot, pauseRestartRoot, pauseMenuRoot, pauseSettingsRoot } do
		root.Parent = pauseChoices
	end
	local pausePanel, fitPause = newPanel("PausePanel", overlay, {
		label("Title", "Paused", fonts.Title, sizes.Title, colors.Text, 1),
		pauseNote,
		pauseChoices,
	})
	local pauseLimit = pausePanel:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	local function layoutPause()
		local size = overlay.AbsoluteSize
		local compact = size.Y > 0 and size.X > size.Y and size.Y < COMPACT_HEIGHT
		pauseGrid.CellSize = if compact then UDim2.new(0.5, -6, 0, 52 + lip) else buttonSize
		pauseLimit.MaxSize = Vector2.new(if compact then 560 else 420, math.huge)
	end
	layoutPause()

	-- Over the board, for a Co-op player who is stuck while the partner is away.
	local takeOverRoot = Clay.button({
		name = "TakeOver",
		text = "Take over",
		style = "reward",
		size = UDim2.new(0.8, 0, 0, 52 + lip),
	})
	takeOverRoot.AnchorPoint = Vector2.new(0.5, 1)
	takeOverRoot.Position = UDim2.fromScale(0.5, 0.97)
	takeOverRoot.ZIndex = 20
	takeOverRoot.Visible = false
	takeOverRoot.Parent = popupArea

	local restartButton, menuButton = Clay.face(restartRoot), Clay.face(menuRoot)
	local resumeButton = Clay.face(resumeRoot)
	local pauseRestartButton, pauseMenuButton = Clay.face(pauseRestartRoot), Clay.face(pauseMenuRoot)
	local pauseSettingsButton = Clay.face(pauseSettingsRoot)

	return setmetatable({
		bar = bar,
		combo = combo,
		popups = popups,
		overlay = overlay,
		backdrop = backdrop,
		dim = dim,
		dimToken = 0,
		gameOverPanel = gameOverPanel,
		pausePanel = pausePanel,
		endCard = endCard,
		titleLabel = titleLabel,
		finalScoreLabel = finalScoreLabel,
		finalCounter = finalCounter,
		finalTween = nil,
		finalBestPill = finalBestPill,
		sharesPill = sharesPill,
		scoreCaption = scoreCaption,
		coopNote = coopNote,
		restartRoot = restartRoot,
		pauseRestartRoot = pauseRestartRoot,
		takeOverRoot = takeOverRoot,
		takeOverButton = Clay.face(takeOverRoot),
		reviveRoot = reviveRoot,
		reviveButton = Clay.face(reviveRoot),
		reviveLabel = reviveLabel,
		reviveTag = reviveTag,
		reviveHint = reviveHint,
		layoutPanels = function()
			layoutGameOver()
			layoutPause()
		end,
		rewards = rewards,
		expLabel = expLabel,
		expFill = expFill,
		levelUpLabel = levelUpLabel,
		titlesLabel = titlesLabel,
		tutorial = tutorial,
		tutorialPanel = tutorialPanel,
		rewardsToken = 0,
		restartButton = restartButton,
		menuButton = menuButton,
		resumeButton = resumeButton,
		pauseRestartButton = pauseRestartButton,
		pauseMenuButton = pauseMenuButton,
		pauseSettingsButton = pauseSettingsButton,
		pauseKeysHeld = false,
		pauseNote = pauseNote,
		callbacks = callbacks,
		keyConnection = nil,
		pauseKeyConnection = nil,
		connections = {
			restartButton.Activated:Connect(callbacks.onRestart),
			menuButton.Activated:Connect(callbacks.onMenu),
			Clay.face(reviveRoot).Activated:Connect(function()
				local onRevive = callbacks.onRevive
				if onRevive then
					onRevive()
				end
			end),
			Clay.face(takeOverRoot).Activated:Connect(function()
				local onTakeOver = callbacks.onTakeOver
				if onTakeOver then
					onTakeOver()
				end
			end),
			resumeButton.Activated:Connect(callbacks.onResume),
			pauseRestartButton.Activated:Connect(callbacks.onRestart),
			pauseMenuButton.Activated:Connect(callbacks.onMenu),
			pauseSettingsButton.Activated:Connect(callbacks.onSettings),
			gameOverPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGameOver),
			pausePanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPause),
			tutorial.menuButton.Activated:Connect(callbacks.onMenu),
			tutorialPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTutorial),
			overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				layoutGameOver()
				layoutPause()
				fitGameOver()
				fitPause()
				fitTutorial()
			end),
		},
	}, Hud)
end

function Hud.setScore(self: Hud, score: number, best: number)
	self.bar:setScore(score, best)
end

-- During the tutorial the bar keeps only its pause button.
function Hud.setTutorialBar(self: Hud, on: boolean)
	self.bar:setTutorial(on)
end

-- The screen height of the middle of the pause button, which the tutorial's Skip lines up with.
function Hud.pauseHeight(self: Hud): number
	return self.bar:pauseHeight()
end

-- Calls `callback` whenever pauseHeight() may have changed.
function Hud.onPauseMoved(self: Hud, callback: () -> ())
	self.bar:onPauseMoved(callback)
end

-- The pause panel of a tutorial run offers to skip it, where a solo run offers to play again.
function Hud.setTutorialPause(self: Hud, on: boolean)
	self.pauseRestartButton.Text = if on then "Skip tutorial" else "Play again"
end

function Hud.setCombo(self: Hud, combo: number)
	self.bar:setCombo(combo)
end

function Hud.setLayout(self: Hud, mode: HudBar.Mode)
	self.bar:setLayout(mode)
end

-- Floats "+points" up over the board in gold after a line clear. A combo or a board clear also brings the
-- mascot with a speech bubble, and bigger moves add sparkles.
function Hud.showGain(self: Hud, result: GameSession.PlaceResult)
	local linesCleared = #result.clearedRows + #result.clearedCols
	if linesCleared == 0 then
		return
	end
	local stroke = create("UIStroke", { Color = Theme.Colors.Outline, Thickness = 3 })
	local gain = create("TextLabel", {
		Name = "Gain",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.12),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Title,
		TextScaled = true,
		TextColor3 = Theme.Colors.Reward,
		Text = `+{result.points}`,
		Parent = self.popups,
	}, {
		stroke,
		create("UITextSizeConstraint", {
			MinTextSize = Theme.TextSize.GainMin,
			MaxTextSize = Theme.TextSize.GainMax,
		}),
	})
	Clay.popIn(create("UIScale", { Parent = gain }), GAIN_POP_SCALE, Theme.Motion.ScorePop)
	local info = TweenInfo.new(Theme.Motion.Gain, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	local float = TweenService:Create(gain, info, { Position = UDim2.fromScale(0.5, 0.36), TextTransparency = 1 })
	float.Completed:Once(function()
		gain:Destroy()
	end)
	float:Play()

	if result.boardCleared then
		self.combo:show("Board clear!")
	elseif result.combo >= 2 then
		self.combo:show(`Combo x{result.combo}!`)
	end
	if linesCleared >= 2 or result.combo >= 2 or result.boardCleared then
		self.combo:sparkle()
	end
end

-- Shows `panel` (and hides the other) over the dimmer.
local function openOverlay(self: Hud, panel: Frame)
	Audio.setDucked(true)
	local wasOpen = self.overlay.Enabled
	self.gameOverPanel.Visible = panel == self.gameOverPanel
	self.pausePanel.Visible = panel == self.pausePanel
	self.tutorialPanel.Visible = panel == self.tutorialPanel
	self.tutorial.hideTip() -- it may have been up when the panel last closed
	self.dimToken += 1
	self.dim.Active = true
	self.backdrop.Enabled = true
	self.overlay.Enabled = true
	if wasOpen then
		return
	end
	local fade = TweenInfo.new(Theme.Motion.Dim, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(self.dim, fade, { BackgroundTransparency = Theme.Transparency.Overlay }):Play()
	if GuiService.ReducedMotionEnabled then -- the player's Reduce Motion setting: the panel is just there
		panel.Position = PANEL_REST
		return
	end
	panel.Position = PANEL_START
	local slide = TweenInfo.new(Theme.Motion.Panel, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(panel, slide, { Position = PANEL_REST }):Play()
end

local function countScore(self: Hud, score: number)
	if self.finalTween then
		self.finalTween:Cancel()
	end
	self.finalCounter.Value = 0
	self.finalScoreLabel.Text = "0"
	self.tutorial.score.Text = "0"
	local count = TweenInfo.new(Theme.Motion.FinalScoreCount, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local tween = TweenService:Create(self.finalCounter, count, { Value = score })
	self.finalTween = tween
	tween:Play()
end

local function listenForRestart(self: Hud)
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and RESTART_KEYS[input.KeyCode] then
				self.callbacks.onRestart()
			end
		end)
	end
end

-- Opens the game over panel. "Play again" works by click/tap, Enter or Space, and the gamepad A button
-- (the button is selected when a gamepad is in use); "Menu" goes back to the main menu.
function Hud.showGameOver(self: Hud, score: number, best: number, isNewBest: boolean)
	countScore(self, score)
	Clay.pillLabel(self.finalBestPill).Text = `Best {Format.withCommas(best)}`
	self.scoreCaption.Text = "SCORE"
	self.coopNote.Visible = false
	self.finalBestPill.Visible = true
	self.sharesPill.Visible = false
	self.endCard.setNote(nil)
	self.restartRoot.Visible = true
	self.restartButton.Text = "Play again"
	Clay.setEnabled(self.restartRoot, true)
	self.titleLabel.Text = if isNewBest then "New best!" else "No more moves!"
	self.endCard.setCheer(isNewBest)
	self.layoutPanels()
	openOverlay(self, self.gameOverPanel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.restartButton
	end
	listenForRestart(self)
end

-- Opens the game over panel for a finished Co-op run: the team's score, each player's share, and Play again (only
-- while the partner is still in the run).
function Hud.showCoopGameOver(self: Hud, info: CoopGameOver)
	if self.finalTween then
		self.finalTween:Cancel()
	end
	self.finalCounter.Value = 0
	self.finalScoreLabel.Text = "0"
	local count = TweenInfo.new(Theme.Motion.FinalScoreCount, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local tween = TweenService:Create(self.finalCounter, count, { Value = info.score })
	self.finalTween = tween
	tween:Play()
	self.scoreCaption.Text = "TEAM SCORE"
	self.finalBestPill.Visible = false
	Clay.pillLabel(self.sharesPill).Text = info.shares
	self.sharesPill.Visible = true
	self.endCard.setNote(nil)
	self.coopNote.Text = info.note or ""
	self.coopNote.Visible = info.note ~= nil
	self.titleLabel.Text = "No more moves!"
	self.endCard.setCheer(false)
	self.restartRoot.Visible = info.canPlayAgain
	self.restartButton.Text = "Play again"
	Clay.setEnabled(self.restartRoot, true)
	if info.rewards then
		self:showRewards(info.rewards)
	end
	self.layoutPanels()
	openOverlay(self, self.gameOverPanel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if info.canPlayAgain then self.restartButton else self.menuButton
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and RESTART_KEYS[input.KeyCode] and self.restartRoot.Visible then
				self.callbacks.onRestart()
			end
		end)
	end
end

-- The solo tutorial's "Tutorial complete!" panel (see TutorialPanel): "Menu" is the only choice, and Enter, Space
-- or A take it too. The reward is shown by showRewards(). A tutorial's score is no record, so there is no Best.
function Hud.showTutorialComplete(self: Hud, score: number)
	countScore(self, score)
	openOverlay(self, self.tutorialPanel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.tutorial.menuButton
	end
	listenForRestart(self) -- restart() leaves a completed tutorial for the menu
end

-- The game over panel after the Co-op tutorial: the team's score, the rules it only tells (`note`), "Play Co-op"
-- and "Menu". The reward is shown by showRewards().
function Hud.showCoopTutorialComplete(self: Hud, score: number, note: string)
	self:showGameOver(score, 0, false)
	self.titleLabel.Text = "Tutorial complete!"
	self.endCard.setCheer(true)
	self.finalBestPill.Visible = false
	self.scoreCaption.Text = "TEAM SCORE"
	self.coopNote.Text = note
	self.coopNote.Visible = true
	self.restartButton.Text = "Play Co-op"
	self.layoutPanels()
end

-- Says what pressing Play again did: the button waits (pale) once the player has pressed it, and the bubble over it
-- says "Waiting for Alex…" or "Alex wants to play again"; nil leaves the bubble out.
function Hud.setPlayAgain(self: Hud, enabled: boolean, note: string?)
	self.restartButton.Text = "Play again"
	Clay.setEnabled(self.restartRoot, enabled)
	self.endCard.setNote(note)
end

-- The match clock in the bar (see HudBar.setTimer); nil outside a PVP match.
function Hud.setTimer(self: Hud, text: string?)
	self.bar:setTimer(text)
end

-- The pause panel of a PVP match: the clock keeps running, the middle choice opens the PVP rules (M33: the restart
-- button, which a match has no use for, renamed) and the last is to forfeit (a loss); `false` goes back to the panel of
-- a solo run.
function Hud.setMatchPause(self: Hud, on: boolean)
	self.pauseRestartRoot.Visible = true
	if on then
		self.pauseRestartButton.Text = "Rules"
	elseif self.pauseRestartButton.Text == "Rules" then
		self.pauseRestartButton.Text = "Play again"
	end
	self.pauseNote.Text = if on
		then "The clock keeps running. Forfeiting counts as a loss."
		else "The board keeps going while you are here."
	self.pauseNote.Visible = on
	self.pauseMenuButton.Text = if on then "Forfeit" else "Menu"
end

-- The match pause panel's Forfeit asks for a second press: armed it says so, then goes back to "Forfeit".
function Hud.setForfeitArmed(self: Hud, armed: boolean)
	self.pauseMenuButton.Text = if armed then "Sure? Tap again" else "Forfeit"
end

-- The partner's name (and avatar) in the bar and the Co-op pause panel (nil for a solo run).
function Hud.setPartner(self: Hud, name: string?, userId: number?)
	self.bar:setPartner(name, userId)
	self.pauseRestartRoot.Visible = name == nil -- a Co-op run has no restart: leaving is the other choice
	self.pauseNote.Visible = name ~= nil
	self.pauseMenuButton.Text = if name then "Leave run" else "Menu"
	if not name then
		self:setTakeOver(nil)
	end
end

-- The pause panel of the Co-op tutorial, after setPartner(): nothing goes on without the player, so no note. The PVP
-- tutorial (`keepRules`, after setMatchPause(true)) keeps the middle button, which opens the PVP rules.
function Hud.setCoopTutorialPause(self: Hud, keepRules: boolean?)
	self.pauseRestartRoot.Visible = keepRules == true -- the tutorial's Skip is on screen; there is nothing to play again
	self.pauseNote.Visible = false
	self.pauseMenuButton.Text = "Leave tutorial"
end

-- Shows the Take over button with `text` over the board, or hides it (nil).
function Hud.setTakeOver(self: Hud, text: string?)
	self.takeOverRoot.Visible = text ~= nil
	if text then
		self.takeOverButton.Text = text
	end
end

-- Opens the pause panel. Resume works by click/tap, Enter, Space, Backspace and the gamepad B button.
function Hud.showPause(self: Hud)
	Audio.play("open")
	openOverlay(self, self.pausePanel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.resumeButton
	end
	if not self.pauseKeyConnection then
		self.pauseKeyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and RESUME_KEYS[input.KeyCode] and not self.pauseKeysHeld then
				self.callbacks.onResume()
			end
		end)
	end
end

-- Fills in what the run earned on the open panel: the EXP bar fills from where the run started (up to full
-- and over again on a level up), then level up and new titles.
function Hud.showRewards(self: Hud, rewards: RunRewards)
	self.rewardsToken += 1
	local token = self.rewardsToken
	local leveledUp = rewards.level > rewards.levelBefore
	local tutorial = self.tutorial
	local onTutorial = self.tutorialPanel.Visible
	local expLabel = if onTutorial then tutorial.expLabel else self.expLabel
	local levelUpLabel = if onTutorial then tutorial.levelUpLabel else self.levelUpLabel
	local titlesLabel = if onTutorial then tutorial.titlesLabel else self.titlesLabel
	local expFill = if onTutorial then tutorial.expFill else self.expFill
	expLabel.Text = `Level {rewards.level}  ·  +{rewards.expGained} EXP`
	levelUpLabel.Text = `Level up! You're level {rewards.level}`
	levelUpLabel.Visible = leveledUp
	tutorial.levelUp.Visible = leveledUp
	titlesLabel.Text = (if #rewards.titles == 1 then "New title: " else "New titles: ")
		.. table.concat(rewards.titles, ", ")
	titlesLabel.Visible = #rewards.titles > 0
	local rotations, revives = rewards.rotations, rewards.revives
	tutorial.items.Visible = rotations ~= nil and revives ~= nil
	if rotations and revives then
		local function fill(tile: TutorialPanel.Tile, count: number, one: string)
			tile.amount.Text = `+{count}`
			tile.caption.Text = if count == 1 then one else `{one}s`
			Clay.popIn(tile.scale, 0.3, Theme.Motion.Panel)
		end
		fill(tutorial.rotationTile, rotations, "Rotation")
		fill(tutorial.reviveTile, revives, "Revive")
	end
	local shown = if onTutorial then tutorial.rewards else self.rewards
	shown.Visible = true

	local before = rewards.expBefore / Progression.expToNext(rewards.levelBefore)
	local after = rewards.exp / Progression.expToNext(rewards.level)
	local info = TweenInfo.new(Theme.Motion.ExpFill, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	expFill.Size = UDim2.fromScale(before, 1)
	if not leveledUp then
		TweenService:Create(expFill, info, { Size = UDim2.fromScale(after, 1) }):Play()
		return
	end
	local toFull = TweenService:Create(expFill, info, { Size = UDim2.fromScale(1, 1) })
	toFull.Completed:Once(function()
		if token == self.rewardsToken then
			Audio.play("levelUp") -- as the bar fills up
			expFill.Size = UDim2.fromScale(0, 1)
			TweenService:Create(expFill, info, { Size = UDim2.fromScale(after, 1) }):Play()
		end
	end)
	toFull:Play()
end

function Hud.isGameOverOpen(self: Hud): boolean
	return self.overlay.Enabled and (self.gameOverPanel.Visible or self.tutorialPanel.Visible)
end

function Hud.isPauseOpen(self: Hud): boolean
	return self.overlay.Enabled and self.pausePanel.Visible
end

-- Offers a revive on the game over panel, or takes the offer away (nil). The button's tag shows the revive items the
-- player holds (`count`), or the Robux `price` once they have none.
function Hud.setRevive(self: Hud, offer: { count: number, price: number?, hint: string }?)
	self.reviveRoot.Visible = offer ~= nil
	self.reviveHint.Visible = offer ~= nil
	self.reviveButton.Active = true
	self.reviveLabel.Text = "Revive"
	if not offer then
		return
	end
	self.reviveHint.Text = offer.hint
	local tag, held = self.reviveTag, offer.count > 0
	tag.Visible = held or offer.price ~= nil
	tag.BackgroundColor3 = if held then Theme.Colors.CountTag else Theme.Colors.PriceTag
	local edge = tag:FindFirstChildOfClass("UIStroke") :: UIStroke
	edge.Color = if held then Theme.Colors.CountTagEdge else Theme.Colors.PriceTagEdge
	local text = tag:FindFirstChild("Text") :: TextLabel
	text.Text = if held then `x{offer.count}` elseif offer.price then `R$ {offer.price}` else ""
end

-- While the purchase prompt is open (or the revive is being worked out) the button waits; setRevive() brings it
-- back.
function Hud.setReviveBusy(self: Hud, busy: boolean)
	self.reviveButton.Active = not busy
	if busy then
		self.reviveLabel.Text = "Please wait…"
		self.reviveTag.Visible = false
	end
end

-- Closes whichever panel is open.
function Hud.hideGameOver(self: Hud)
	Audio.setDucked(false)
	self.rewardsToken += 1
	self.rewards.Visible = false
	self.tutorial.rewards.Visible = false
	self.tutorial.items.Visible = false
	self.overlay.Enabled = false
	if self.backdrop.Enabled then
		-- The game is back already: the fading dimmer lets input through to it.
		self.dimToken += 1
		local token = self.dimToken
		self.dim.Active = false
		local info = TweenInfo.new(Theme.Motion.Dim, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local fade = TweenService:Create(self.dim, info, { BackgroundTransparency = 1 })
		fade.Completed:Once(function()
			if token == self.dimToken then
				self.backdrop.Enabled = false
			end
		end)
		fade:Play()
	end
	self.gameOverPanel.Visible = false
	self.pausePanel.Visible = false
	self.tutorialPanel.Visible = false
	local selected = GuiService.SelectedObject
	if
		selected == self.restartButton
		or selected == self.menuButton
		or selected == self.resumeButton
		or selected == self.pauseRestartButton
		or selected == self.pauseMenuButton
		or selected == self.pauseSettingsButton
		or selected == self.reviveButton
		or (selected ~= nil and selected:IsDescendantOf(self.tutorialPanel))
	then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
	if self.pauseKeyConnection then
		self.pauseKeyConnection:Disconnect()
		self.pauseKeyConnection = nil
	end
end

function Hud.hidePause(self: Hud)
	self:hideGameOver()
end

-- While the Settings panel is over the pause panel, its keys (Backspace, B) close Settings and mustn't resume too.
-- Letting go waits a moment: the key that closed Settings is still being handled.
function Hud.holdPauseKeys(self: Hud, held: boolean)
	if held then
		self.pauseKeysHeld = true
		return
	end
	task.defer(function()
		self.pauseKeysHeld = false
		if
			self.pausePanel.Visible
			and self.overlay.Enabled
			and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		then
			GuiService.SelectedObject = self.pauseSettingsButton
		end
	end)
end

-- Whether Enter / Space currently restart; for the Studio debug bridge.
function Hud.isListeningForRestartKeys(self: Hud): boolean
	return self.keyConnection ~= nil
end

function Hud.destroy(self: Hud)
	self:hideGameOver()
	for _, connection in self.connections do
		connection:Disconnect()
	end
	table.clear(self.connections)
end

return Hud
