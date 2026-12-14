--!strict
-- What a PVP match adds to the game screen (docs/PHASE6.md, M26; mockups in docs/mockups/phase6):
--   * the VS screen before the countdown (13-vs-practice-bot, 14-vs-ranked)
--   * "3, 2, 1  Get ready!" over the dimmed board (02-match-countdown)
--   * the player's IN column beside the board's bottom left corner: the garbage lines waiting, nearest at the bottom,
--     each with a small arrow for the side it will come in from; and an arrow on that side of the board for the next
--     one (04-match-garbage-arrives)
--   * the board sliding one cell as a garbage line is pushed in
--   * "Stuck! Board cleared" over the board and the tray locked with a countdown ring (12-match-stuck-locked)
--   * the result panel (10-result-friendly-loss, 11-result-ranked-win)
-- The opponent's card is OpponentBoardView; the clock is in the HUD bar. This only draws what PvpRunController tells it.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local EndCard = require("./EndCard")
local Config = require(ReplicatedStorage.Shared.Config)
local Format = require("./Format")
local RankBadge = require("./RankBadge")
local Theme = require("./Theme")
local create = require("./Create")

local QUEUE = Config.PVP.GARBAGE_QUEUE_MAX
local GARBAGE = Config.PVP.GARBAGE_COLOR
local SIZE = Config.GRID_SIZE
local VS_PILL_TOP = 16 -- the VS screen's "Ranked match" pill, from the top of the safe area
local IN_WIDTH = 30 -- the IN column's squares
local IN_GAP = 12 -- between the IN column and the board
local EDGE_ARROW_SIZE = 30
local PUSH_SECONDS = 0.25
local FLASH_SECONDS = 0.15
local LOCK_RING_SIZE = 64
local COUNT_POP_SCALE = 1.4 -- each countdown number shrinks in from this
local SCORE_BOX_HEIGHT = 116
local COMPACT_HEIGHT = 480 -- below this (phones held sideways) the result goes two columns

-- Garbage sides as PvpSession codes them: 1 bottom, 2 left, 3 right. An arrow points the way the line moves in.
local ARROW_ROTATION = { [1] = 0, [2] = 90, [3] = -90 }
-- Where a line from that side sits on the board's edge (as a position within the board) and how the board slides.
local EDGE_POSITION = { [1] = UDim2.fromScale(0.5, 1), [2] = UDim2.fromScale(0, 0.5), [3] = UDim2.fromScale(1, 0.5) }
local PUSH_FROM =
	{ [1] = UDim2.fromScale(0, 1 / SIZE), [2] = UDim2.fromScale(-1 / SIZE, 0), [3] = UDim2.fromScale(1 / SIZE, 0) }

-- One player's card on the VS screen; `tier` adds their rank badge before the subtitle ("Gold · 1,320").
export type Card = {
	name: string,
	initial: string, -- shown when there is no avatar (a bot)
	userId: number?, -- whose avatar fills the circle
	subtitle: string,
	color: Color3,
	subtitleColor: Color3?,
	tier: string?,
}

-- What a ranked match did to the player's points: "Gold 1,320 → 1,338 +18".
export type RatingChange = { tierBefore: string, tier: string, before: number, after: number, rated: boolean }

export type VsInfo = { label: string, you: Card, opponent: Card }

export type Result = {
	title: string, -- "You win!", "Mia wins", "Draw!"
	mood: "win" | "loss" | "draw",
	subtitle: string, -- "Time's up · friendly duel, no rank change"
	youName: string,
	opponentName: string,
	scores: { number }, -- you, opponent
	garbage: string, -- "Garbage sent 2 · blocked 4"
	canPlayAgain: boolean,
	playAgainText: string, -- "Play again", or "Queue again" after a ranked match
	rating: RatingChange?, -- a ranked match
	reward: string?, -- what it earned, under the scores ("Tutorial complete · +50 EXP"), the PVP tutorial's (M33)
	notesTitle: string?, -- a short list under it, with its heading ("Ranked rules")
	notes: { string }?,
}

export type Callbacks = { onPlayAgain: () -> (), onMenu: () -> () }

type VsCardView = {
	root: Frame,
	circle: Frame,
	avatar: ImageLabel,
	initial: TextLabel,
	name: TextLabel,
	subtitle: TextLabel,
	badge: Frame,
}

local PvpView = {}
PvpView.__index = PvpView

export type PvpView = typeof(setmetatable(
	{} :: {
		boardFrame: Frame,
		grid: Frame,
		inColumn: Frame,
		inSlots: { Frame }, -- bottom first
		inArrows: { Frame },
		edgeArrow: Frame,
		nextSide: number?, -- where the next garbage line comes in from, which the edge arrow shows
		flashToken: number, -- of the arrow's latest flash
		flashing: boolean, -- the arrow is flashing for a line that just came in
		countdown: Frame,
		countLabel: TextLabel,
		countPop: UIScale,
		countShown: number?,
		stuckCard: Frame,
		trayArea: GuiObject,
		lockLayer: GuiObject,
		lock: Frame,
		lockLabel: TextLabel,
		vsBackdrop: ScreenGui,
		vsGui: ScreenGui,
		vsLabel: TextLabel,
		vsCards: { VsCardView },
		ratingRow: Frame,
		ratingBadge: Frame,
		ratingText: TextLabel,
		ratingDelta: TextLabel,
		resultBackdrop: ScreenGui,
		resultGui: ScreenGui,
		resultPanel: Frame,
		endCard: EndCard.EndCard,
		resultFit: UIScale,
		rewardLabel: TextLabel,
		notesFrame: Frame,
		notesTitle: TextLabel,
		notesText: TextLabel,
		resultTitle: TextLabel,
		resultSubtitle: TextLabel,
		scoreBoxes: { { root: Frame, crown: ImageLabel, caption: TextLabel, value: TextLabel } },
		garbageLabel: TextLabel,
		playAgainRoot: Frame,
		menuRoot: Frame,
		connections: { RBXScriptConnection },
	},
	PvpView
))

local function label(name: string, text: string, font: Font, size: number, color: Color3, order: number?): TextLabel
	return create("TextLabel", {
		Name = name,
		LayoutOrder = order or 0,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		Text = text,
	})
end

-- A "^" made of two bars, pointing up; rotate the returned frame to point elsewhere.
local function chevron(name: string, color: Color3, thickness: number): Frame
	local function bar(x: number, rotation: number): Frame
		return create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.5),
			Size = UDim2.new(0.62, 0, 0, thickness),
			Rotation = rotation,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	return create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.6, 0.6),
		BackgroundTransparency = 1,
	}, { bar(0.3, -45), bar(0.7, 45) })
end

local function circleWith(initial: TextLabel, size: number): Frame
	return create("Frame", {
		Name = "Circle",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.Colors.Button,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = Theme.Colors.Outline, Thickness = Theme.Stroke.Panel }),
		initial,
		create("ImageLabel", {
			Name = "Avatar",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
	})
end

local function vsCard(order: number): (Frame, Frame, TextLabel, TextLabel, TextLabel, Frame)
	local colors, fonts = Theme.Colors, Theme.Fonts
	local initial = create("TextLabel", {
		Name = "Initial",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 44,
		TextColor3 = colors.Text,
		Text = "",
	})
	local circle = circleWith(initial, 104)
	local name = label("Name", "", fonts.Title, 30, colors.Text, 2)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local subtitle = label("Subtitle", "", fonts.Label, 17, colors.TextMuted, 2)
	subtitle.Size = UDim2.fromScale(0, 0)
	subtitle.AutomaticSize = Enum.AutomaticSize.XY
	subtitle.TextWrapped = false
	local badge = RankBadge.new(24, nil, 1)
	badge.Visible = false
	local subtitleRow = create("Frame", {
		Name = "SubtitleRow",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
		badge,
		subtitle,
	})
	local root = create("Frame", {
		Name = `Card{order}`,
		LayoutOrder = order,
		Size = UDim2.fromOffset(300, 220),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UIPadding", { PaddingTop = UDim.new(0, 18), PaddingBottom = UDim.new(0, 18) }),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
		circle,
		name,
		subtitleRow,
	})
	return root, circle, initial, name, subtitle, badge
end

local function scoreBox(order: number, color: Color3, edge: Color3): (Frame, ImageLabel, TextLabel, TextLabel)
	local crown = create("ImageLabel", {
		Name = "Crown",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 1,
		Image = Theme.Images.Crown,
		Visible = false, -- the winner's
	})
	local caption = label("Caption", "", Theme.Fonts.Label, 16, Theme.Colors.Text, 2)
	caption.TextWrapped = false
	caption.TextTruncate = Enum.TextTruncate.AtEnd
	local value = label("Value", "0", Theme.Fonts.Title, 34, Theme.Colors.Text, 3)
	local root = create("Frame", {
		Name = `Score{order}`,
		LayoutOrder = order,
		Size = UDim2.new(0.5, -7, 1, 0),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = edge, Thickness = 3 }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
		EndCard.list(2),
		crown,
		caption,
		value,
	})
	return root, crown, caption, value
end

--- `boardArea` and `board` are the game screen's (Gui.boardArea, BoardView.frame and .grid); `trayArea` the tray's;
--- `lockLayer` a full-screen frame of the game screen above the tray (Gui.dragLayer).
function PvpView.new(
	playerGui: PlayerGui,
	boardArea: GuiObject,
	boardFrame: Frame,
	grid: Frame,
	trayArea: GuiObject,
	lockLayer: GuiObject,
	callbacks: Callbacks
): PvpView
	local colors, fonts = Theme.Colors, Theme.Fonts

	-- IN column: beside the board's bottom left corner, outside it.
	local inSlots: { Frame } = {}
	local inArrows: { Frame } = {}
	local inColumn = create("Frame", {
		Name = "PvpIn",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(0, -IN_GAP, 1, 0),
		Size = UDim2.new(0, IN_WIDTH, 0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = boardArea,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			Padding = UDim.new(0, 6),
		}),
		create("TextLabel", {
			Name = "Caption",
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			FontFace = fonts.Label,
			TextSize = 11,
			TextColor3 = colors.TextMuted,
			Text = "IN",
		}),
	})
	for i = 1, QUEUE do
		local arrow = chevron("Arrow", colors.Outline, 3)
		arrow.Visible = false
		local slot = create("Frame", {
			Name = `In{i}`,
			LayoutOrder = QUEUE - i + 1, -- the nearest line is at the bottom
			Size = UDim2.fromOffset(IN_WIDTH, IN_WIDTH),
			BackgroundColor3 = colors.Pieces[GARBAGE],
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = inColumn,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
			create("UIStroke", { Color = colors.TextMuted, Thickness = 1.5 }),
			arrow,
		})
		inSlots[i], inArrows[i] = slot, arrow
	end

	-- The arrow on the board's edge for the next garbage line: a cream disc on the board's outline.
	local edgeChevron = chevron("Chevron", colors.Outline, 4)
	local edgeArrow = create("Frame", {
		Name = "PvpEdgeArrow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(EDGE_ARROW_SIZE, EDGE_ARROW_SIZE),
		BackgroundColor3 = colors.Reward,
		BorderSizePixel = 0,
		ZIndex = 7,
		Visible = false,
		Parent = boardFrame,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = 2 }),
		edgeChevron,
	})

	-- Countdown over the dimmed board.
	local countPop = create("UIScale", {})
	local countStroke = create("UIStroke", { Color = colors.Outline, Thickness = 6 })
	local countLabel = create("TextLabel", {
		Name = "Number",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.5, 0.36),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextScaled = true,
		TextColor3 = colors.Reward,
		Text = "3",
	}, { countStroke, countPop })
	local readyStroke = create("UIStroke", { Color = colors.Outline, Thickness = 3 })
	local countdown = create("Frame", {
		Name = "PvpCountdown",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Overlay,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 8,
		Visible = false,
		Parent = boardFrame,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Board }),
		countLabel,
		create("TextLabel", {
			Name = "Ready",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.64),
			Size = UDim2.fromScale(0.8, 0.07),
			BackgroundTransparency = 1,
			FontFace = fonts.Title,
			TextScaled = true,
			TextColor3 = colors.Panel,
			Text = "Get ready!",
		}, { readyStroke }),
	})

	-- "Stuck! Board cleared" in the middle of the board.
	local stuckCard = create("Frame", {
		Name = "PvpStuck",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 8,
		Visible = false,
		Parent = boardFrame,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 20),
			PaddingRight = UDim.new(0, 20),
		}),
		create("TextLabel", {
			Name = "Text",
			Size = UDim2.fromScale(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			FontFace = fonts.Title,
			TextSize = 24,
			TextColor3 = colors.Text,
			Text = "Stuck! Board cleared",
		}),
	})

	-- The tray while it is locked: pale over the slots, and a ring counting down in the middle.
	local lockLabel = create("TextLabel", {
		Name = "Seconds",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 30,
		TextColor3 = colors.Text,
		Text = "5",
	})
	local lock = create("Frame", {
		Name = "PvpTrayLock",
		BackgroundColor3 = colors.Background,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Active = true, -- presses on the locked tray go nowhere
		ZIndex = 50,
		Visible = false,
		Parent = lockLayer,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.TraySlot }),
		create("Frame", {
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(LOCK_RING_SIZE, LOCK_RING_SIZE),
			BackgroundColor3 = colors.Panel,
			BorderSizePixel = 0,
			ZIndex = 51,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = colors.Reward, Thickness = 5 }),
			lockLabel,
		}),
	})

	-- VS screen.
	local vsLabelText = create("TextLabel", {
		Name = "Text",
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Label,
		TextSize = 16,
		TextColor3 = colors.Text,
		Text = "",
	})
	local vsPill = create("Frame", {
		Name = "Kind",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, VS_PILL_TOP),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Pill }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }),
		vsLabelText,
	})
	local youCard, youCircle, youInitial, youName, youSubtitle, youBadge = vsCard(1)
	local oppCard, oppCircle, oppInitial, oppName, oppSubtitle, oppBadge = vsCard(3)
	local vsText = create("TextLabel", {
		Name = "Vs",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(160, 120),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 96,
		TextColor3 = colors.Reward,
		Text = "VS",
	}, { create("UIStroke", { Color = colors.Outline, Thickness = 6 }) })
	-- Shrinks the cards and the VS between them to the screen: they are 856 px wide, more than a phone has.
	local vsFit = create("UIScale", { Name = "Fit" })
	local vsLayout = create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 48),
	})
	-- The sky covers the whole screen, a notch too; the pill, cards and VS stay clear of it and of Roblox's buttons.
	local vsBackdrop = create("ScreenGui", {
		Name = "PvpVsBackdrop",
		DisplayOrder = 5,
		ResetOnSpawn = false,
		Enabled = false,
	}, { Clay.sky("Sky", true) })
	vsBackdrop.IgnoreGuiInset = true
	vsBackdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it
	local vsGui = create("ScreenGui", {
		Name = "PvpVs",
		DisplayOrder = 6,
		ResetOnSpawn = false,
		Enabled = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	}, {
		vsPill,
		create("Frame", {
			Name = "Row",
			AnchorPoint = Vector2.new(0.5, 0.5),
			-- Centred between the pill above and "Starting…" below (the room fitVs leaves it), so neither is covered.
			Position = UDim2.new(0.5, 0, 0.5, math.floor((VS_PILL_TOP + 34 - 84) / 2)),
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, {
			vsFit,
			vsLayout,
			youCard,
			vsText,
			oppCard,
		}),
		create("TextLabel", {
			Name = "Starting",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -60),
			Size = UDim2.fromOffset(300, 24),
			BackgroundTransparency = 1,
			FontFace = fonts.Label,
			TextSize = 18,
			TextColor3 = colors.TextMuted,
			Text = "Starting…",
		}),
	})
	local vsFitQueued = false
	local function fitVs()
		vsFitQueued = false
		local scale = vsFit.Scale
		local content = vsLayout.AbsoluteContentSize / math.max(scale, 0.01)
		-- Clear of the pill above and "Starting…" below (from 84 px up), with a margin each side.
		local room = vsGui.AbsoluteSize - Vector2.new(32, VS_PILL_TOP + 34 + 84 + 16)
		local wanted = 1
		if content.X > 0 and content.Y > 0 and room.X > 0 and room.Y > 0 then
			wanted = math.min(1, room.X / content.X, room.Y / content.Y)
		end
		if math.abs(wanted - scale) > 0.01 then
			vsFit.Scale = wanted
		end
	end
	-- Rescaling changes the content size: deferred and once per frame at most, so it settles instead of recursing.
	local function queueVsFit()
		if not vsFitQueued then
			vsFitQueued = true
			task.defer(fitVs)
		end
	end

	-- Result panel.
	local resultTitle = label("Title", "", fonts.Title, 32, colors.Text, 1)
	local resultSubtitle = label("Subtitle", "", fonts.Label, 14, colors.TextMuted, 2)
	local youBox, youCrown, youCaption, youValue = scoreBox(1, colors.YouCard, colors.YouCardEdge)
	local oppBox, oppCrown, oppCaption, oppValue = scoreBox(2, colors.RivalCard, colors.RivalCardEdge)
	local scores = create("Frame", {
		Name = "Scores",
		LayoutOrder = 3,
		Size = UDim2.new(1, -6, 0, SCORE_BOX_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		EndCard.list(14, Enum.FillDirection.Horizontal),
		youBox,
		oppBox,
	})
	local garbagePill = Clay.pill({ name = "Garbage", text = "", order = 4 });
	(garbagePill:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = colors.ScoreCardEdge
	-- "Gold 1,320 → 1,338 +18" on a pill, after a ranked match.
	local ratingBadge = RankBadge.new(22, nil, 1)
	ratingBadge.Visible = Config.PVP.RANK_ICONS_ENABLED
	local ratingText = create("TextLabel", {
		Name = "Text",
		LayoutOrder = 2,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 17,
		TextColor3 = colors.Text,
		Text = "",
	})
	local ratingDelta = create("TextLabel", {
		Name = "Delta",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 17,
		TextColor3 = colors.RankUp,
		Text = "",
	})
	local ratingRow = create("Frame", {
		Name = "Rating",
		LayoutOrder = 6,
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		Visible = false,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Pill }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14) }),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
		ratingBadge,
		ratingText,
		ratingDelta,
	})
	local rewardLabel = label("Reward", "", fonts.Title, 17, colors.Title, 5)
	rewardLabel.Visible = false
	local notesTitle = label("Heading", "", fonts.Title, 17, colors.Text, 1)
	local notesText = label("Lines", "", fonts.Body, 15, colors.TextMuted, 2)
	notesText.TextWrapped = true
	notesText.TextXAlignment = Enum.TextXAlignment.Left
	notesText.Size = UDim2.fromScale(1, 0)
	notesText.AutomaticSize = Enum.AutomaticSize.Y
	local notesFrame = create("Frame", {
		Name = "Notes",
		LayoutOrder = 7,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		notesTitle,
		notesText,
	})
	local playAgainRoot = Clay.button({ name = "PlayAgain", text = "Play again", style = "primary" })
	local menuRoot = Clay.button({ name = "Menu", text = "Menu", style = "secondary" })
	local endCard = EndCard.new(
		{ resultTitle, resultSubtitle, scores, garbagePill, rewardLabel, ratingRow, notesFrame },
		{},
		playAgainRoot,
		menuRoot
	)
	-- Keeps the buttons about as low as on the game over panel, as in the mockup.
	local infoHeight = create("UISizeConstraint", { Parent = endCard.info })
	local infoLayout = endCard.info:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	-- Shrinks the panel to fit short or narrow screens (a phone), never grows it.
	local resultFit = create("UIScale", { Name = "Fit" })
	local panelLayout = EndCard.list(0)
	local resultPanel = create("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		resultFit,
		panelLayout,
		endCard.header,
		endCard.card,
	})
	-- The dim covers the whole screen, a notch too; the panel stays clear of it and of Roblox's buttons.
	local resultBackdrop = create("ScreenGui", {
		Name = "PvpResultBackdrop",
		DisplayOrder = 7,
		ResetOnSpawn = false,
		Enabled = false,
	}, {
		create("Frame", {
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = colors.Overlay,
			BackgroundTransparency = Theme.Transparency.Overlay,
			BorderSizePixel = 0,
			Active = true,
		}),
	})
	resultBackdrop.IgnoreGuiInset = true
	resultBackdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it
	local resultGui = create("ScreenGui", {
		Name = "PvpResult",
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		Enabled = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	}, { resultPanel })

	vsBackdrop.Parent = playerGui
	vsGui.Parent = playerGui
	resultBackdrop.Parent = playerGui
	resultGui.Parent = playerGui

	local self = setmetatable({
		boardFrame = boardFrame,
		grid = grid,
		inColumn = inColumn,
		inSlots = inSlots,
		inArrows = inArrows,
		edgeArrow = edgeArrow,
		nextSide = nil,
		flashToken = 0,
		flashing = false,
		countdown = countdown,
		countLabel = countLabel,
		countPop = countPop,
		countShown = nil,
		stuckCard = stuckCard,
		trayArea = trayArea,
		lockLayer = lockLayer,
		lock = lock,
		lockLabel = lockLabel,
		vsBackdrop = vsBackdrop,
		vsGui = vsGui,
		vsLabel = vsLabelText,
		vsCards = {
			{
				root = youCard,
				circle = youCircle,
				avatar = youCircle:FindFirstChild("Avatar") :: ImageLabel,
				initial = youInitial,
				name = youName,
				subtitle = youSubtitle,
				badge = youBadge,
			},
			{
				root = oppCard,
				circle = oppCircle,
				avatar = oppCircle:FindFirstChild("Avatar") :: ImageLabel,
				initial = oppInitial,
				name = oppName,
				subtitle = oppSubtitle,
				badge = oppBadge,
			},
		},
		ratingRow = ratingRow,
		ratingBadge = ratingBadge,
		ratingText = ratingText,
		ratingDelta = ratingDelta,
		resultBackdrop = resultBackdrop,
		resultGui = resultGui,
		resultPanel = resultPanel,
		endCard = endCard,
		resultFit = resultFit,
		rewardLabel = rewardLabel,
		notesFrame = notesFrame,
		notesTitle = notesTitle,
		notesText = notesText,
		resultTitle = resultTitle,
		resultSubtitle = resultSubtitle,
		scoreBoxes = {
			{ root = youBox, crown = youCrown, caption = youCaption, value = youValue },
			{ root = oppBox, crown = oppCrown, caption = oppCaption, value = oppValue },
		},
		garbageLabel = Clay.pillLabel(garbagePill),
		playAgainRoot = playAgainRoot,
		menuRoot = menuRoot,
		connections = {},
	}, PvpView)
	-- Shrinks the panel to the screen. Rescaling changes its size, which would call this again at once (and its
	-- wrapped text may settle a pixel differently at each scale), so it runs deferred, once per frame at most, and
	-- only for a real change.
	-- One column as in the mockup; two side by side on phones held sideways.
	local function layoutResult()
		local size = resultGui.AbsoluteSize
		local compact = size.Y > 0 and size.X > size.Y and size.Y < COMPACT_HEIGHT
		panelLayout.Padding = UDim.new(0, -endCard.arrange(compact))
		resultPanel.Size = UDim2.fromOffset(if compact then EndCard.WIDE_WIDTH else EndCard.WIDTH, 0)
		infoHeight.MinSize = Vector2.new(0, if compact then 0 else 300)
		infoLayout.VerticalAlignment = if compact then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top
		-- On its side the height is what runs out: shorter score cards, and the rules go over the buttons.
		scores.Size = UDim2.new(1, -6, 0, if compact then 88 else SCORE_BOX_HEIGHT)
		notesFrame.Parent = if compact then endCard.choices else endCard.info
	end
	layoutResult()
	table.insert(self.connections, resultGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutResult))
	local fitQueued = false
	local function fit()
		fitQueued = false
		local scale = resultFit.Scale
		local size = resultPanel.AbsoluteSize / scale
		local room = resultGui.AbsoluteSize - Vector2.new(16, 24)
		local wanted = 1
		if size.X > 0 and size.Y > 0 and room.X > 0 and room.Y > 0 then
			wanted = math.min(1, room.X / size.X, room.Y / size.Y)
		end
		if math.abs(wanted - scale) > 0.01 then
			resultFit.Scale = wanted
		end
	end
	local function queueFit()
		if not fitQueued then
			fitQueued = true
			task.defer(fit)
		end
	end
	table.insert(self.connections, vsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(queueVsFit))
	table.insert(self.connections, vsGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueVsFit))
	table.insert(self.connections, resultPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueFit))
	table.insert(self.connections, resultGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueFit))
	table.insert(self.connections, Clay.face(playAgainRoot).Activated:Connect(callbacks.onPlayAgain))
	table.insert(self.connections, Clay.face(menuRoot).Activated:Connect(callbacks.onMenu))
	return self
end

-- Points the arrow on the board's edge from `side`, or hides it (nil).
local function aimEdgeArrow(self: PvpView, side: number?)
	self.edgeArrow.Visible = side ~= nil
	if side then
		self.edgeArrow.Position = EDGE_POSITION[side] or EDGE_POSITION[1]
		local chevronFrame = self.edgeArrow:FindFirstChild("Chevron") :: Frame
		chevronFrame.Rotation = ARROW_ROTATION[side] or 0
	end
end

--- Shows or hides what belongs on the game screen during a match (the IN column; the rest shows when it has
--- something to say).
function PvpView.setActive(self: PvpView, active: boolean)
	self.inColumn.Visible = active
	if not active then
		self:setPending({})
		self:setCountdown(nil)
		self:setStuck(false)
		self:setTrayLock(nil)
		self:hideVs()
		self:hideResult()
		self.grid.Position = UDim2.new()
		self.flashToken += 1 -- a flash still running doesn't bring the arrow back when it ends
		self.flashing = false
		self.edgeArrow.BackgroundColor3 = Theme.Colors.Reward
		aimEdgeArrow(self, nil)
	end
end

--- The VS screen.
function PvpView.showVs(self: PvpView, info: VsInfo)
	self.vsLabel.Text = info.label
	for index, card in { info.you, info.opponent } do
		local view = self.vsCards[index]
		view.avatar.Image = Format.headshot(card.userId)
		view.initial.Text = card.initial
		view.initial.Visible = view.avatar.Image == ""
		view.circle.BackgroundColor3 = card.color
		view.name.Text = card.name
		view.subtitle.Text = card.subtitle
		view.subtitle.TextColor3 = card.subtitleColor or Theme.Colors.TextMuted
		view.badge.Visible = Config.PVP.RANK_ICONS_ENABLED and card.tier ~= nil
		if card.tier then
			RankBadge.paint(view.badge, card.tier)
		end
	end
	self.vsBackdrop.Enabled = true
	self.vsGui.Enabled = true
end

function PvpView.hideVs(self: PvpView)
	self.vsBackdrop.Enabled = false
	self.vsGui.Enabled = false
end

function PvpView.isVsOpen(self: PvpView): boolean
	return self.vsGui.Enabled
end

--- "3", "2", "1" over the dimmed board, each popping in; nil hides it, with "go" when `ranOut` (the match is on,
--- rather than over or left during the count).
function PvpView.setCountdown(self: PvpView, number: number?, ranOut: boolean?)
	self.countdown.Visible = number ~= nil
	if number and number ~= self.countShown then
		Audio.play("countdown")
		self.countLabel.Text = tostring(number)
		Clay.popIn(self.countPop, COUNT_POP_SCALE, Theme.Motion.ScorePop)
	end
	if number == nil and self.countShown == 1 and ranOut then
		Audio.play("go")
	end
	self.countShown = number
end

--- The player's garbage queue (sides, nearest first): the IN column and the arrow on the board's edge.
function PvpView.setPending(self: PvpView, pending: { number })
	for i, slot in self.inSlots do
		local side = pending[i]
		slot.BackgroundTransparency = if side then 0 else 1
		local arrow = self.inArrows[i]
		arrow.Visible = side ~= nil
		if side then
			arrow.Rotation = ARROW_ROTATION[side] or 0
		end
	end
	self.nextSide = pending[1]
	if not self.flashing then -- a flash puts the arrow back on the next side when it ends
		aimEdgeArrow(self, self.nextSide)
	end
end

--- A garbage line came in from `side`: the board slides one cell away from that edge into place, and the arrow there
--- flashes.
function PvpView.pushBoard(self: PvpView, side: number)
	local from = PUSH_FROM[side]
	if not from then
		return
	end
	if not GuiService.ReducedMotionEnabled then -- the player's Reduce Motion setting: only the arrow flashes
		self.grid.Position = from
		local info = TweenInfo.new(PUSH_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(self.grid, info, { Position = UDim2.new() }):Play()
	end

	aimEdgeArrow(self, side)
	self.flashToken += 1
	local token = self.flashToken
	self.flashing = true
	local flash = TweenInfo.new(FLASH_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true)
	local tween = TweenService:Create(self.edgeArrow, flash, { BackgroundColor3 = Theme.Colors.Panel })
	tween.Completed:Once(function()
		if token == self.flashToken then -- a later flash took over the arrow otherwise
			self.flashing = false
			self.edgeArrow.BackgroundColor3 = Theme.Colors.Reward
			aimEdgeArrow(self, self.nextSide) -- garbage may have come or gone during the flash
		end
	end)
	tween:Play()
end

--- "Stuck! Board cleared" over the board, while the tray is locked.
function PvpView.setStuck(self: PvpView, visible: boolean)
	self.stuckCard.Visible = visible
end

--- Locks the tray with `seconds` left on the ring, or (nil) unlocks it. Follows the tray area on screen.
function PvpView.setTrayLock(self: PvpView, seconds: number?)
	self.lock.Visible = seconds ~= nil
	if not seconds then
		return
	end
	local origin = self.lockLayer.AbsolutePosition
	local position, size = self.trayArea.AbsolutePosition, self.trayArea.AbsoluteSize
	self.lock.Position = UDim2.fromOffset(position.X - origin.X, position.Y - origin.Y)
	self.lock.Size = UDim2.fromOffset(size.X, size.Y)
	self.lockLabel.Text = tostring(seconds)
end

--- The result panel.
function PvpView.showResult(self: PvpView, result: Result)
	if result.mood == "win" then
		Audio.play("win")
	elseif result.mood == "loss" then
		Audio.play("lose")
	end
	self.endCard.setCheer(result.mood ~= "loss")
	self.resultTitle.Text = result.title
	self.resultSubtitle.Text = result.subtitle
	local boxes = self.scoreBoxes
	boxes[1].caption.Text = result.youName
	boxes[1].value.Text = Format.withCommas(result.scores[1])
	boxes[2].caption.Text = result.opponentName
	boxes[2].value.Text = Format.withCommas(result.scores[2])
	boxes[1].crown.Visible = result.mood == "win"
	boxes[2].crown.Visible = result.mood == "loss"
	self.garbageLabel.Text = result.garbage
	local change = result.rating
	self.ratingRow.Visible = change ~= nil
	if change then
		RankBadge.paint(self.ratingBadge, change.tier)
		local delta = change.after - change.before
		if change.rated then
			local before, after = Format.withCommas(change.before), Format.withCommas(change.after)
			self.ratingText.Text = if change.tierBefore == change.tier
				then `{change.tier} {before} → {after}`
				else `{change.tierBefore} {before} → {change.tier} {after}`
			self.ratingDelta.Text = if delta >= 0 then `+{delta}` else `{delta}`
			self.ratingDelta.TextColor3 = if delta >= 0 then Theme.Colors.RankUp else Theme.Colors.RankDown
		else
			self.ratingText.Text = `{change.tier} {Format.withCommas(change.after)}`
			self.ratingDelta.Text = "Unrated"
			self.ratingDelta.TextColor3 = Theme.Colors.TextMuted
		end
	end
	self.rewardLabel.Text = result.reward or ""
	self.rewardLabel.Visible = result.reward ~= nil
	local notes = result.notes
	self.notesFrame.Visible = notes ~= nil and #notes > 0
	self.notesTitle.Text = result.notesTitle or ""
	self.notesTitle.Visible = result.notesTitle ~= nil
	self.notesText.Text = if notes then "• " .. table.concat(notes, "\n• ") else ""
	Clay.face(self.playAgainRoot).Text = result.playAgainText
	self.playAgainRoot.Visible = result.canPlayAgain
	Clay.setEnabled(self.playAgainRoot, true)
	self.endCard.setNote(nil)
	self.resultBackdrop.Enabled = true
	self.resultGui.Enabled = true
	if GuiService.ReducedMotionEnabled then
		self.resultPanel.Position = UDim2.fromScale(0.5, 0.5)
	else
		self.resultPanel.Position = UDim2.fromScale(0.5, 0.56)
		local slide = TweenInfo.new(Theme.Motion.Panel, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(self.resultPanel, slide, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = Clay.face(if result.canPlayAgain then self.playAgainRoot else self.menuRoot)
	end
end

--- What Play again does now: enabled or waiting, the bubble over it ("Mia wants a rematch"), or gone (the opponent left).
function PvpView.setRematch(self: PvpView, available: boolean, enabled: boolean, note: string?)
	self.playAgainRoot.Visible = available
	Clay.setEnabled(self.playAgainRoot, enabled)
	self.endCard.setNote(note)
	-- A gamepad's selection on a Play again that just went away or off moves to Menu, so it isn't lost.
	if not (available and enabled) and GuiService.SelectedObject == Clay.face(self.playAgainRoot) then
		GuiService.SelectedObject = Clay.face(self.menuRoot)
	end
end

function PvpView.hideResult(self: PvpView)
	self.resultBackdrop.Enabled = false
	self.resultGui.Enabled = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.resultGui) then
		GuiService.SelectedObject = nil
	end
end

function PvpView.isResultOpen(self: PvpView): boolean
	return self.resultGui.Enabled
end

--- For the Studio debug bridge.
function PvpView.describe(self: PvpView): string
	local pending = 0
	for _, slot in self.inSlots do
		if slot.BackgroundTransparency == 0 then
			pending += 1
		end
	end
	return `vs={self.vsGui.Enabled} countdown={if self.countdown.Visible then self.countLabel.Text else "off"} in={pending} edge={self.edgeArrow.Visible} stuck={self.stuckCard.Visible} lock={if self.lock.Visible
		then self.lockLabel.Text
		else "off"} result={if self.resultGui.Enabled then `"{self.resultTitle.Text}"` else "off"}`
end

return PvpView
