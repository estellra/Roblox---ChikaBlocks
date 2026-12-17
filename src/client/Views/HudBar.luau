--!strict
-- The bar above the board: pause button, score, best score (in Co-op: both players' avatars instead) and combo. In a PVP
-- match the match clock (TIME) takes the pills' place (setTimer). In landscape it sits on a card in the
-- side column; in portrait it floats on the sky across the top. All sizes are shares of the HUD area, so it
-- keeps its proportions on any screen. The score counts up to each new value instead of jumping.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Clay = require("./Clay")
local Format = require("./Format")
local Theme = require("./Theme")
local create = require("./Create")

export type Mode = "Portrait" | "Landscape"

local SCORE_MIN, SCORE_MAX = 22, 56
local PILL_GAP = 6
local PILL_MIN, PILL_MAX = 22, 48
local PILL_ROW_MAX = 28 -- side by side in a short bar
local PILL_ROW_MIN_WIDTH = 400 -- a short bar narrower than this has no room for two pills beside the score
local SCORE_POP_SCALE = 1.1 -- the score swells to this as it goes up
local AVATAR_MIN, AVATAR_MAX = 24, 44 -- the Co-op avatars, from the pill height
local AVATAR_OVERLAP = 0.3 -- the partner's avatar covers this share of the player's

-- A round avatar with an initial under it, for a player with none (Blocky).
local function avatarCircle(name: string, order: number, color: Color3): Frame
	local colors = Theme.Colors
	return create("Frame", {
		Name = name,
		LayoutOrder = order,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = order,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = 2 }),
		create("TextLabel", {
			Name = "Initial",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextScaled = true,
			TextColor3 = colors.Text,
			ZIndex = order,
			Text = "",
		}, { create("UIPadding", { PaddingTop = UDim.new(0.2, 0), PaddingBottom = UDim.new(0.2, 0) }) }),
		create("ImageLabel", {
			Name = "Avatar",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = order,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
	})
end

local function paintAvatar(circle: Frame, name: string, userId: number?)
	local avatar = circle:FindFirstChild("Avatar") :: ImageLabel
	local initial = circle:FindFirstChild("Initial") :: TextLabel
	avatar.Image = Format.headshot(userId)
	initial.Text = string.upper(string.sub(name, 1, 1))
	initial.Visible = avatar.Image == ""
end
local COMBO_POP_SCALE = 0.7 -- the combo pill grows from this

local HudBar = {}
HudBar.__index = HudBar

export type HudBar = typeof(setmetatable(
	{} :: {
		card: Frame,
		scoreBlock: Frame,
		mode: Mode,
		tutorial: boolean, -- only the pause button shows
		cardStroke: UIStroke,
		pauseButton: TextButton,
		pills: Frame,
		pillLayout: UIListLayout,
		comboFits: boolean, -- false in a short, narrow bar: only the best score shows
		scoreLabel: TextLabel,
		scorePop: UIScale,
		scoreCounter: NumberValue, -- the number on show, tweened toward the score
		scoreTween: Tween?,
		score: number,
		caption: TextLabel,
		partner: string?, -- the Co-op partner's name; nil in a solo run
		team: Frame, -- the two players' avatars, in Co-op
		teamLabel: TextLabel,
		youAvatar: Frame,
		partnerAvatar: Frame,
		faceLayout: UIListLayout,
		bestPill: Frame,
		comboPill: Frame,
		comboPop: UIScale,
		combo: number, -- the combo on show; 0 when the pill is hidden
		timeBlock: Frame,
		timeLabel: TextLabel,
	},
	HudBar
))

function HudBar.new(hudArea: GuiObject, onPause: () -> ()): HudBar
	local colors, fonts = Theme.Colors, Theme.Fonts

	local pauseButton = Clay.iconButton({ name = "Pause", image = Theme.Images.Pause })
	pauseButton.AnchorPoint = Vector2.new(0, 0.5)
	pauseButton.Size = UDim2.fromScale(0.16, 0.56) -- fitted to a square within this
	create("UISizeConstraint", {
		MinSize = Theme.MinTouchTarget,
		MaxSize = Vector2.new(64, 64),
		Parent = pauseButton,
	})

	local scoreLabel = create("TextLabel", {
		Name = "Score",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0.68),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextScaled = true,
		TextColor3 = colors.Text,
		Text = "0",
	}, { create("UITextSizeConstraint", { MinTextSize = SCORE_MIN, MaxTextSize = SCORE_MAX }) })

	local caption = create("TextLabel", {
		Name = "Caption",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0.26),
		BackgroundTransparency = 1,
		FontFace = fonts.Label,
		TextScaled = true,
		TextColor3 = colors.TextMuted,
		Text = "SCORE",
	}, { create("UITextSizeConstraint", { MinTextSize = 15, MaxTextSize = 24 }) })

	local scoreCounter = create("NumberValue", {})
	scoreCounter:GetPropertyChangedSignal("Value"):Connect(function()
		scoreLabel.Text = Format.withCommas(math.round(scoreCounter.Value))
	end)
	local scoreBlock = create("Frame", {
		Name = "ScoreBlock",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.43, 0.5),
		Size = UDim2.fromScale(0.3, 0.86),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		caption,
		scoreLabel,
	})
	local scorePop = create("UIScale", { Parent = scoreBlock })

	local bestPill = Clay.pill({ name = "Best", text = "0", icon = Theme.Images.Crown, order = 1 })
	local comboPill = Clay.pill({ name = "Combo", text = "Combo x2", style = "reward", order = 2 })
	comboPill.Visible = false
	-- Co-op: the two players' avatars, the partner's over the player's, and "You & Mochi" under them.
	local youAvatar = avatarCircle("You", 1, colors.Button)
	local partnerAvatar = avatarCircle("Partner", 2, colors.ButtonSecondary)
	local faceLayout = create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	local teamLabel = create("TextLabel", {
		Name = "Names",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 14),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Label,
		TextSize = 13,
		TextColor3 = colors.Text,
		Text = "",
	})
	local team = create("Frame", {
		Name = "Team",
		LayoutOrder = 0,
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Visible = false,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 2),
		}),
		create("Frame", {
			Name = "Faces",
			LayoutOrder = 1,
			Size = UDim2.new(),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, { faceLayout, youAvatar, partnerAvatar }),
		teamLabel,
	})
	local comboPop = create("UIScale", { Parent = comboPill })
	local pillLayout = create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, PILL_GAP),
	})
	local pills = create("Frame", {
		Name = "Pills",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromScale(0.3, 0.86),
		BackgroundTransparency = 1,
	}, {
		pillLayout,
		team,
		bestPill,
		comboPill,
	})

	-- The match clock: "TIME" over "2:41", where the pills are.
	local timeLabel = create("TextLabel", {
		Name = "Time",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0.68),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextScaled = true,
		TextColor3 = colors.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "3:00",
	}, { create("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = SCORE_MAX }) })
	local timeBlock = create("Frame", {
		Name = "TimeBlock",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromScale(0.3, 0.86),
		BackgroundTransparency = 1,
		Visible = false,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		create("TextLabel", {
			Name = "Caption",
			LayoutOrder = 1,
			Size = UDim2.fromScale(1, 0.26),
			BackgroundTransparency = 1,
			FontFace = fonts.Label,
			TextScaled = true,
			TextColor3 = colors.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "TIME",
		}, { create("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = 16 }) }),
		timeLabel,
	})

	local cardStroke = create("UIStroke", {
		Color = colors.Outline,
		Thickness = Theme.Stroke.Panel,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	local card = create("Frame", {
		Name = "Hud",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		Parent = hudArea,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		cardStroke,
		pauseButton,
		scoreBlock,
		pills,
		timeBlock,
	})
	pauseButton.Activated:Connect(onPause)

	local bar = setmetatable({
		card = card,
		scoreBlock = scoreBlock,
		mode = "Portrait",
		tutorial = false,
		cardStroke = cardStroke,
		pauseButton = pauseButton,
		pills = pills,
		pillLayout = pillLayout,
		comboFits = true,
		scoreLabel = scoreLabel,
		scorePop = scorePop,
		scoreCounter = scoreCounter,
		scoreTween = nil,
		score = 0,
		caption = caption,
		partner = nil,
		team = team,
		teamLabel = teamLabel,
		youAvatar = youAvatar,
		partnerAvatar = partnerAvatar,
		faceLayout = faceLayout,
		bestPill = bestPill,
		comboPill = comboPill,
		comboPop = comboPop,
		combo = 0,
		timeBlock = timeBlock,
		timeLabel = timeLabel,
	}, HudBar)
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		bar:fitPills()
	end)
	bar:setLayout("Portrait")
	return bar
end

-- The two pills stack, shrinking with the bar. A bar too short even for the smallest two (the slim one of the
-- tutorial, once the score is back on it) puts them side by side, or, too narrow for that, shows the best score alone,
-- and has no card, which would squeeze the pause button against its edges.
function HudBar.fitPills(self: HudBar)
	local size = self.card.AbsoluteSize
	local short = size.Y > 0 and size.Y < 2 * PILL_MIN + PILL_GAP
	local row = short and size.X >= PILL_ROW_MIN_WIDTH
	local height = if short
		then math.clamp(math.floor(size.Y * 0.86), PILL_MIN, PILL_ROW_MAX)
		else math.clamp(math.floor((size.Y * 0.86 - PILL_GAP) / 2), PILL_MIN, PILL_MAX)
	self.pillLayout.FillDirection = if row then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	Clay.setPillHeight(self.bestPill, height)
	Clay.setPillHeight(self.comboPill, height)
	-- A short bar has room for the avatars only, at pill height.
	local face = if short then height else math.clamp(math.floor(height * 1.35), AVATAR_MIN, AVATAR_MAX)
	self.youAvatar.Size = UDim2.fromOffset(face, face)
	self.partnerAvatar.Size = UDim2.fromOffset(face, face)
	self.faceLayout.Padding = UDim.new(0, -math.floor(face * AVATAR_OVERLAP))
	self.teamLabel.Visible = not short
	self.comboFits = row or not short
	self.comboPill.Visible = self.combo >= 2 and self.comboFits
	-- Not during the tutorial either: an empty card around one button would look like a panel.
	local drawn = self.mode == "Landscape" and not self.tutorial and not short
	self.card.BackgroundTransparency = if drawn then 0 else 1
	self.cardStroke.Enabled = drawn
end

-- Leaves only the pause button: the tutorial says what matters in its own bubble.
function HudBar.setTutorial(self: HudBar, on: boolean)
	self.tutorial = on
	self.scoreBlock.Visible = not on
	self.pills.Visible = not on and not self.timeBlock.Visible
	self:setLayout(self.mode)
end

-- The screen height of the middle of the pause button.
function HudBar.pauseHeight(self: HudBar): number
	return self.pauseButton.AbsolutePosition.Y + self.pauseButton.AbsoluteSize.Y / 2
end

function HudBar.onPauseMoved(self: HudBar, callback: () -> ())
	self.pauseButton:GetPropertyChangedSignal("AbsolutePosition"):Connect(callback)
	self.pauseButton:GetPropertyChangedSignal("AbsoluteSize"):Connect(callback)
end

-- Landscape puts the bar on a card; portrait lets it float on the sky.
function HudBar.setLayout(self: HudBar, mode: Mode)
	self.mode = mode
	local card = mode == "Landscape"
	self.pauseButton.Position = UDim2.fromScale(if card then 0.07 else 0.04, 0.5)
	self.pills.Position = UDim2.fromScale(if card then 0.93 else 0.965, 0.5)
	self.timeBlock.Position = self.pills.Position
	self:fitPills()
end

-- Shows the match clock (e.g. "2:41") where the pills are, or (nil) goes back to the pills.
function HudBar.setTimer(self: HudBar, text: string?)
	self.timeBlock.Visible = text ~= nil
	self.pills.Visible = text == nil
	if text and self.timeLabel.Text ~= text then
		self.timeLabel.Text = text
	end
end

function HudBar.setScore(self: HudBar, score: number, best: number)
	if score ~= self.score then
		local rising = score > self.score
		self.score = score
		if self.scoreTween then
			self.scoreTween:Cancel()
			self.scoreTween = nil
		end
		if rising then
			local info = TweenInfo.new(Theme.Motion.ScoreCount, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local tween = TweenService:Create(self.scoreCounter, info, { Value = score })
			self.scoreTween = tween
			tween:Play()
			Clay.popIn(self.scorePop, SCORE_POP_SCALE, Theme.Motion.ScorePop)
		else
			self.scoreCounter.Value = score -- a new run starts from where it is, at once
		end
	end
	local bestText = Format.withCommas(best)
	local bestLabel = Clay.pillLabel(self.bestPill)
	if not self.partner and bestLabel.Text ~= bestText then
		bestLabel.Text = bestText
	end
end

-- In Co-op the score is the team's and both players' avatars take the best-score pill's place; nil goes back to solo.
function HudBar.setPartner(self: HudBar, name: string?, userId: number?)
	self.partner = name
	self.caption.Text = if name then "TEAM SCORE" else "SCORE"
	self.bestPill.Visible = name == nil
	self.team.Visible = name ~= nil
	if name then
		local me = Players.LocalPlayer
		paintAvatar(self.youAvatar, me.DisplayName, me.UserId)
		paintAvatar(self.partnerAvatar, name, userId)
		self.teamLabel.Text = `You & {name}`
	end
end

-- The combo pill shows from a combo of 2.
function HudBar.setCombo(self: HudBar, combo: number)
	local show = combo >= 2
	self.comboPill.Visible = show and self.comboFits
	if show then
		Clay.pillLabel(self.comboPill).Text = `Combo x{combo}`
		if combo ~= self.combo then
			Clay.popIn(self.comboPop, COMBO_POP_SCALE, Theme.Motion.ScorePop)
		end
	end
	self.combo = if show then combo else 0
end

return HudBar
