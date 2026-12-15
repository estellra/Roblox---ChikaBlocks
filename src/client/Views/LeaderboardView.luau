--!strict
-- Leaderboard screen over the menu, after its landscape mockup: folder tabs (Highscore, Level, Co-op, Rank) over a
-- cream card, the trophy and "Leaderboard" beside the All time / This week switch, a pink podium with the top three
-- (their Roblox head shots on gold, silver and bronze blocks, a crown on the first) beside the list from #4 down (head
-- shot, name, a "Lv N" chip, the player's own row picked out in gold), and the player's own value on a ribbon under
-- the list. A screen held upright, or too narrow for two columns, puts the podium over the list.
-- The Co-op board ranks pairs ("A & B", both head shots) and only has an all time version; the Rank board shows its
-- season in place of the switch. It only draws what LeaderboardController hands it.
-- Closing works by the X button, Escape or Backspace, and the gamepad B button.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local RankBadge = require("./RankBadge")
local Format = require("./Format")
local Theme = require("./Theme")
local create = require("./Create")

local MAX_ROWS = 50 - 3 -- the server sends 50 a board; the first three stand on the podium
local ROW_HEIGHT = 64
local ROW_HEIGHT_COMPACT = 46
local TAB_HEIGHT = 48 -- what shows of a tab above the card
local TAB_HEIGHT_COMPACT = 34
local TAB_TUCK = 12 -- how far a tab reaches under the card's top edge
local CLOSE_SIZE = 48
local RIBBON_HEIGHT = 48
local RIBBON_HEIGHT_COMPACT = 34
local WIDE_SCREEN = 640 -- a screen held sideways at least this wide gets the podium beside the list
local COMPACT_HEIGHT = 480 -- below this (phones held sideways) everything gets a little smaller
local OPEN_START_SCALE = 0.94 -- the window grows from this as the screen opens
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
-- The podium's blocks, left to right: which place, its color, its height as a share of the podium, and its left edge.
local PODIUM = {
	{ place = 2, color = Theme.Colors.MedalSilver, height = 0.42, left = 0.08 },
	{ place = 1, color = Theme.Colors.Reward, height = 0.54, left = 0.365 },
	{ place = 3, color = Theme.Colors.MedalBronze, height = 0.34, left = 0.65 },
}
local BLOCK_WIDTH = 0.27
local STAGE_TOP = 0.86 -- where the blocks stand, as a share of the podium's height

export type Period = "all" | "week"
export type Board = "Highscore" | "Level" | "Coop" | "Rank"
export type Entry = {
	rank: number,
	userId: number,
	userIds: { number }?,
	name: string,
	title: string?,
	level: number?,
	value: number,
}
export type Snapshot = {
	boards: { [string]: { Entry } },
	updatedAt: number,
	you: {
		best: number,
		level: number,
		weekBest: number,
		weekExp: number,
		coopBest: number,
		rank: {
			rating: number,
			wins: number,
			losses: number,
			draws: number?,
			seasonGames: number,
			season: string,
			seasonEnds: string,
			minGames: number,
			medals: { string },
		}?,
	},
}

type Avatars = { frame: Frame, first: ImageLabel, second: ImageLabel }

type Row = {
	frame: Frame,
	rank: TextLabel,
	avatars: Avatars,
	name: TextLabel,
	meta: Frame, -- the chip, the rank badge and the title, under the name
	chip: Frame,
	chipText: TextLabel,
	badge: Frame, -- the rank tier's badge, on the Rank board
	sub: TextLabel, -- the player's title, or their tier on the Rank board
	value: TextLabel,
}

type Step = {
	block: Frame,
	avatars: Avatars,
	name: TextLabel,
	value: TextLabel,
}

local LeaderboardView = {}
LeaderboardView.__index = LeaderboardView

export type LeaderboardView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		window: Frame,
		windowLimit: UISizeConstraint,
		tabStrip: Frame,
		card: Frame,
		header: Frame,
		heading: TextLabel,
		tabs: { [string]: TextButton }, -- "Highscore", "Level", "Coop", "Rank"
		periods: { [string]: TextButton }, -- "all", "week"
		periodSwitch: Frame,
		seasonLabel: TextLabel, -- the Rank board's season, in place of the switch
		contentLayout: UIListLayout,
		podium: Frame,
		steps: { Step }, -- by place: 1, 2, 3
		rows: { Row },
		list: ScrollingFrame,
		status: TextLabel,
		ribbon: Frame,
		ribbonText: TextLabel,
		bodyPadding: UIPadding,
		closeButton: TextButton,
		pop: UIScale,
		rankVisible: boolean,
		compact: boolean,
		period: Period,
		board: Board,
		snapshot: Snapshot?,
		onClose: () -> (),
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
	},
	LeaderboardView
))

local function text(
	name: string,
	value: string,
	font: Font,
	size: number,
	color: Color3,
	props: { [string]: any }?,
	children: { Instance }?
): TextLabel
	local label = create("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = value,
	}, children)
	for key, prop in props or {} do
		(label :: any)[key] = prop
	end
	return label
end

-- Text that shrinks to fit its box, between `min` and `max` pixels.
local function scaled(label: TextLabel, min: number, max: number): TextLabel
	label.TextScaled = true
	create("UITextSizeConstraint", { MinTextSize = min, MaxTextSize = max, Parent = label })
	return label
end

local function outline(thickness: number, color: Color3?): UIStroke
	return create("UIStroke", {
		Color = color or Theme.Colors.Outline,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function headShot(name: string): ImageLabel
	return create("ImageLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.TraySlot,
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Crop,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		outline(Theme.Stroke.Pill),
	})
end

-- One round head shot, or two overlapping for a Co-op pair, in a square frame.
local function newAvatars(): Avatars
	local first, second = headShot("First"), headShot("Second")
	second.ZIndex = 2
	local frame = create("Frame", {
		Name = "Avatars",
		BackgroundTransparency = 1,
	}, { create("UIAspectRatioConstraint", { AspectRatio = 1 }), first, second })
	return { frame = frame, first = first, second = second }
end

local function setAvatars(avatars: Avatars, entry: Entry?)
	local ids = if entry then entry.userIds or { entry.userId } else {}
	avatars.frame.Visible = #ids > 0
	local pair = #ids > 1
	avatars.first.Image = Format.headshot(ids[1])
	avatars.second.Image = Format.headshot(ids[2])
	avatars.second.Visible = pair
	-- A pair shares the square: the first up and to the left, the second over it down and to the right.
	avatars.first.Size = if pair then UDim2.fromScale(0.74, 0.74) else UDim2.fromScale(1, 1)
	avatars.first.Position = if pair then UDim2.fromScale(0.37, 0.4) else UDim2.fromScale(0.5, 0.5)
	avatars.second.Size = UDim2.fromScale(0.74, 0.74)
	avatars.second.Position = UDim2.fromScale(0.63, 0.6)
end

-- A folder tab over the card: its face is pink when picked, blue otherwise (see LeaderboardView.render).
local function newTab(name: string, label: string, order: number, icon: string?): TextButton
	local inner: { Instance } = {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		text("Label", label, Theme.Fonts.Title, 22, Theme.Colors.ButtonSecondaryText, {
			LayoutOrder = 2,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextTruncate = Enum.TextTruncate.None,
		}, {
			-- On a narrow screen the label fills the tab and shrinks to fit it (see layout()).
			create("UIFlexItem", { FlexMode = Enum.UIFlexMode.None }),
			create("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = 24 }),
		}),
		create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
	}
	if icon then
		table.insert(
			inner,
			create("ImageLabel", {
				Name = "Icon",
				LayoutOrder = 1,
				Size = UDim2.fromScale(0.62, 0.62),
				BackgroundTransparency = 1,
				Image = icon,
			}, { create("UIAspectRatioConstraint", { AspectRatio = 1 }) })
		)
	end
	return create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Colors.ButtonSecondary,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 16) }),
		outline(Theme.Stroke.Panel),
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		-- Only the part above the card holds the label.
		create("Frame", {
			Name = "Content",
			Size = UDim2.new(1, 0, 1, -TAB_TUCK),
			BackgroundTransparency = 1,
		}, inner),
	})
end

local function tabLabel(tab: TextButton): TextLabel
	return (tab:FindFirstChild("Content") :: Frame):FindFirstChild("Label") :: TextLabel
end

local function newPeriodButton(name: string, label: string, order: number): TextButton
	return create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = Theme.Colors.Button,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = Theme.Fonts.Title,
		TextColor3 = Theme.Colors.Text,
		TextSize = 20,
		Text = label,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		outline(Theme.Stroke.Pill),
	})
end

local function newRow(index: number): Row
	local colors, fonts = Theme.Colors, Theme.Fonts
	local rank = text("Rank", "", fonts.Title, 22, colors.Text, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.new(0, 52, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.None,
	})
	local avatars = newAvatars()
	avatars.frame.AnchorPoint = Vector2.new(0, 0.5)
	avatars.frame.Position = UDim2.new(0, 60, 0.5, 0)
	avatars.frame.Size = UDim2.fromScale(0.8, 0.8)
	local name = text("Name", "", fonts.Title, 19, colors.Text, {
		Position = UDim2.fromOffset(120, 0),
		Size = UDim2.new(1, -230, 0.52, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
	})
	local chipText = text("Text", "", fonts.Label, 13, colors.Text, {
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextTruncate = Enum.TextTruncate.None,
	})
	local chip = create("Frame", {
		Name = "Chip",
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = colors.ScoreCard,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 6) }),
		outline(1, colors.ScoreCardEdge),
		create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
		chipText,
	})
	local badge = RankBadge.new(18, nil, 2)
	local sub = text("Sub", "", fonts.Body, 13, colors.Title, {
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextTruncate = Enum.TextTruncate.None,
	})
	local meta = create("Frame", {
		Name = "Meta",
		Position = UDim2.new(0, 120, 0.56, 0),
		Size = UDim2.new(1, -230, 0.32, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		chip,
		badge,
		sub,
	})
	local value = text("Value", "", fonts.Title, 28, colors.Text, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 110, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local frame = create("Frame", {
		Name = `Row{index + 3}`,
		LayoutOrder = index,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		BackgroundColor3 = colors.Reward,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	}, {
		rank,
		avatars.frame,
		name,
		meta,
		value,
		create("Frame", { -- the line between one row and the next
			Name = "Divider",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = colors.RowBorder,
			BorderSizePixel = 0,
		}),
	})
	return {
		frame = frame,
		rank = rank,
		avatars = avatars,
		name = name,
		meta = meta,
		chip = chip,
		chipText = chipText,
		badge = badge,
		sub = sub,
		value = value,
	}
end

-- One block of the podium: the medal with its place, the name and the value, a head shot standing on top.
local function newStep(spec: { place: number, color: Color3, height: number, left: number }): Step
	local colors, fonts = Theme.Colors, Theme.Fonts
	local edge = spec.color:Lerp(colors.Outline, 0.35)
	local medal = create("Frame", {
		Name = "Medal",
		LayoutOrder = 1,
		Size = UDim2.fromScale(0.42, 0.36),
		BackgroundColor3 = spec.color:Lerp(Color3.new(1, 1, 1), 0.35),
		BorderSizePixel = 0,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1 }),
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		outline(3, edge),
		scaled(
			text("Place", tostring(spec.place), fonts.Title, 30, edge, {
				Size = UDim2.fromScale(0.8, 0.8),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				TextTruncate = Enum.TextTruncate.None,
			}),
			10,
			34
		),
	})
	local name = scaled(
		text("Name", "", fonts.Label, 18, colors.Text, {
			LayoutOrder = 2,
			Size = UDim2.fromScale(0.92, 0.15),
		}),
		9,
		20
	)
	local value = scaled(
		text("Value", "", fonts.Title, 26, colors.Text, {
			LayoutOrder = 3,
			Size = UDim2.fromScale(0.92, 0.18),
			TextTruncate = Enum.TextTruncate.None,
		}),
		10,
		30
	)
	local block = create("Frame", {
		Name = `Place{spec.place}`,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(spec.left, STAGE_TOP),
		Size = UDim2.fromScale(BLOCK_WIDTH, spec.height),
		BackgroundColor3 = spec.color,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 10) }),
		outline(Theme.Stroke.Pill),
		create("UIGradient", { -- a soft shine from the top left
			Rotation = 60,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(235, 235, 235)),
		}),
		create("UIPadding", { PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.06, 0) }),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0.03, 0),
		}),
		medal,
		name,
		value,
	})
	-- The head shot sits on the block (outside its layout), a little sunk into its top edge.
	local avatars = newAvatars()
	avatars.frame.AnchorPoint = Vector2.new(0.5, 1)
	avatars.frame.Position = UDim2.fromScale(spec.left + BLOCK_WIDTH / 2, STAGE_TOP - spec.height + 0.03)
	avatars.frame.Size = UDim2.fromScale(BLOCK_WIDTH * 0.62, 0.3)
	avatars.frame.ZIndex = 3
	if spec.place == 1 then
		create("ImageLabel", {
			Name = "Crown",
			AnchorPoint = Vector2.new(0.5, 0.75),
			Position = UDim2.fromScale(0.78, 0.08),
			Size = UDim2.fromScale(0.5, 0.5),
			Rotation = 18,
			BackgroundTransparency = 1,
			Image = Theme.Images.Crown,
			ZIndex = 4,
			Parent = avatars.frame,
		})
	end
	return { block = block, avatars = avatars, name = name, value = value }
end

local function sparkle(x: number, y: number, size: number): ImageLabel
	return create("ImageLabel", {
		Name = "Sparkle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Image = Theme.Images.Sparkle,
	}, { create("UIAspectRatioConstraint", { AspectRatio = 1 }) })
end

local function newPodium(steps: { Step }): Frame
	local colors = Theme.Colors
	local children: { Instance } = {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		outline(Theme.Stroke.Panel),
		create("Frame", { -- the stage the blocks stand on
			Name = "Stage",
			Position = UDim2.fromScale(0, STAGE_TOP),
			Size = UDim2.fromScale(1, 1 - STAGE_TOP),
			BackgroundColor3 = colors.Panel,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, { outline(2, colors.CoopArtEdge) }),
	}
	if Theme.Images.LeaderboardConfetti ~= "" then
		table.insert(
			children,
			create("ImageLabel", {
				Name = "Confetti",
				Size = UDim2.fromScale(1, STAGE_TOP),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Crop,
				Image = Theme.Images.LeaderboardConfetti,
			})
		)
	else
		for _, star in { { 0.08, 0.14, 0.07 }, { 0.93, 0.12, 0.06 }, { 0.22, 0.32, 0.05 }, { 0.88, 0.36, 0.05 } } do
			table.insert(children, sparkle(star[1], star[2], star[3]))
		end
	end
	if Theme.Images.LeaderboardBunting ~= "" then
		table.insert(
			children,
			create("ImageLabel", {
				Name = "Bunting",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, STAGE_TOP + 0.04),
				Size = UDim2.fromScale(0.98, 0.12),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Stretch,
				Image = Theme.Images.LeaderboardBunting,
				ZIndex = 2,
			})
		)
	end
	for _, spec in PODIUM do
		local step = newStep(spec)
		steps[spec.place] = step
		table.insert(children, step.block)
		table.insert(children, step.avatars.frame)
	end
	return create("Frame", {
		Name = "Podium",
		LayoutOrder = 1,
		BackgroundColor3 = colors.CoopArt,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, children)
end

-- The player's own value, on a ribbon over the list's bottom edge (a gold pill until the ribbon is uploaded).
local function newRibbon(): (Frame, TextLabel)
	local colors = Theme.Colors
	local label = scaled(
		text("Text", "", Theme.Fonts.Title, 22, colors.Text, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -72, 0.84, 0),
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			ZIndex = 4,
		}),
		10,
		24
	)
	local children: { Instance } = {
		label,
		create("ImageLabel", {
			Name = "Crown",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromScale(0.6, 0.6),
			BackgroundTransparency = 1,
			Image = Theme.Images.Crown,
			ZIndex = 4,
		}, { create("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }) }),
	}
	local image = Theme.Images.LeaderboardRibbon
	if image ~= "" then
		table.insert(
			children,
			create("ImageLabel", {
				Name = "Ribbon",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1.12, 1.5),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Stretch,
				Image = image,
				ZIndex = 3,
			})
		)
	else
		table.insert(children, create("UICorner", { CornerRadius = UDim.new(0.5, 0) }))
		table.insert(children, outline(Theme.Stroke.Pill, colors.PriceTagEdge))
	end
	local ribbon = create("Frame", {
		Name = "You",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(0.86, 0, 0, RIBBON_HEIGHT), -- see layout()
		BackgroundColor3 = colors.PriceTag,
		BackgroundTransparency = if image ~= "" then 1 else 0,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, children)
	return ribbon, label
end

function LeaderboardView.new(playerGui: PlayerGui, onClose: () -> ()): LeaderboardView
	local colors, fonts = Theme.Colors, Theme.Fonts

	-- Opaque full-screen sky over the menu; the window sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "LeaderboardBackdrop",
		DisplayOrder = 12,
		ResetOnSpawn = false,
		Enabled = false,
	}, { Clay.sky("Fill", true) })
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	local tabs = {
		Highscore = newTab("Highscore", "Highscore", 1, Theme.Images.Trophy),
		Level = newTab("Level", "Level", 2),
		Coop = newTab("Coop", "Co-op", 3),
		Rank = newTab("Rank", "Rank", 4),
	}
	tabs.Rank.Visible = false
	local tabStrip = create("Frame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(24, 0),
		BackgroundTransparency = 1,
		ZIndex = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}),
		tabs.Highscore,
		tabs.Level,
		tabs.Coop,
		tabs.Rank,
	})

	local periods = {
		all = newPeriodButton("AllTime", "All time", 1),
		week = newPeriodButton("ThisWeek", "This week", 2),
	}
	local periodSwitch = create("Frame", {
		Name = "Period",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.new(0.48, 0, 0, 46),
		BackgroundColor3 = colors.RivalCard,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		outline(Theme.Stroke.Pill),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 4),
		}),
		create(
			"UIListLayout",
			{ FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder }
		),
		periods.all,
		periods.week,
	})
	-- The Rank board has one period, its season: this line takes the switch's place.
	local seasonLabel = text("Season", "", fonts.Label, 16, colors.TextMuted, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromScale(0.48, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = false,
	})
	local heading = scaled(
		text("Heading", "Leaderboard", fonts.Title, 40, colors.Text, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 54, 0.5, 0),
			Size = UDim2.new(0.5, -60, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		}),
		18,
		40
	)
	local header = create("Frame", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundTransparency = 1,
	}, {
		create("ImageLabel", {
			Name = "Trophy",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Theme.Images.Trophy,
		}, { create("UIAspectRatioConstraint", { AspectRatio = 1 }) }),
		heading,
		periodSwitch,
		seasonLabel,
	})

	local steps: { Step } = {}
	local podium = newPodium(steps)

	local rows = table.create(MAX_ROWS)
	for i = 1, MAX_ROWS do
		rows[i] = newRow(i)
	end
	local list = create("ScrollingFrame", {
		Name = "List",
		Size = UDim2.fromScale(1, 1), -- layout() leaves room for the ribbon
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = colors.TextMuted,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = true, -- the gamepad's stick scrolls it once selected
	}, {
		create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for _, row in rows do
		row.frame.Parent = list
	end
	local status = text("Status", "", fonts.Body, Theme.TextSize.Label, colors.TextMuted, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.new(1, -32, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 2,
	})
	local ribbon, ribbonText = newRibbon()

	local listPanel = create("Frame", {
		Name = "ListPanel",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		outline(Theme.Stroke.Panel),
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		create("Frame", { -- keeps the rows inside the rounded corners
			Name = "Clip",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
		}, { list }),
		status,
		ribbon,
	})

	local contentLayout = create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 18),
	})
	local content = create("Frame", {
		Name = "Content",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
	}, {
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		contentLayout,
		podium,
		listPanel,
	})

	local bodyPadding = create("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 22) })
	local card = create("Frame", {
		Name = "Card",
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 28) }),
		outline(Theme.Stroke.Panel + 1),
		create("Frame", {
			Name = "Body",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			bodyPadding,
			create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14) }),
			header,
			content,
		}),
	})

	local closeButton = Clay.iconButton({ name = "Close", image = Theme.Images.Close })
	closeButton.AnchorPoint = Vector2.new(0.5, 0.5)
	closeButton.Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE)
	closeButton.ZIndex = 5

	local pop = create("UIScale", { Name = "Pop" })
	local windowLimit = create("UISizeConstraint", { MaxSize = Vector2.new(1000, 680) })
	local window = create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.94, 0, 1, -16),
		BackgroundTransparency = 1,
	}, { pop, windowLimit, tabStrip, card, closeButton })
	local gui = create("ScreenGui", {
		Name = "Leaderboard",
		DisplayOrder = 13,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { window })

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		window = window,
		windowLimit = windowLimit,
		tabStrip = tabStrip,
		card = card,
		header = header,
		heading = heading,
		tabs = tabs,
		periods = periods,
		periodSwitch = periodSwitch,
		seasonLabel = seasonLabel,
		contentLayout = contentLayout,
		podium = podium,
		steps = steps,
		rows = rows,
		list = list,
		status = status,
		ribbon = ribbon,
		ribbonText = ribbonText,
		bodyPadding = bodyPadding,
		closeButton = closeButton,
		pop = pop,
		rankVisible = false,
		compact = false,
		period = "all" :: Period,
		board = "Highscore" :: Board,
		snapshot = nil,
		onClose = onClose,
		keyConnection = nil,
		connections = {},
	}, LeaderboardView)

	local function choose(period: Period?, board: Board?)
		if period == "week" and (self.board == "Coop" or self.board == "Rank") then
			return -- the Co-op and Rank boards have no weekly version
		end
		Audio.play("click")
		self.period = period or self.period
		self.board = board or self.board
		if self.board == "Coop" or self.board == "Rank" then
			self.period = "all"
		end
		self:layout()
		self.list.CanvasPosition = Vector2.zero
		self:render()
	end
	for key, tab in tabs do
		table.insert(
			self.connections,
			tab.Activated:Connect(function()
				choose(nil, key :: Board)
			end)
		)
	end
	for key, button in periods do
		table.insert(
			self.connections,
			button.Activated:Connect(function()
				choose(key :: Period, nil)
			end)
		)
	end
	table.insert(self.connections, closeButton.Activated:Connect(onClose))
	table.insert(
		self.connections,
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:layout()
			self:render()
		end)
	)

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	self:layout()
	self:render()
	return self
end

-- Fits the screen: the podium beside the list on a screen held sideways, over it otherwise; tabs, rows and text a
-- little smaller on short screens (phones held sideways).
function LeaderboardView.layout(self: LeaderboardView)
	local size = self.gui.AbsoluteSize
	local wide = size.X == 0 or (size.X >= WIDE_SCREEN and size.X > size.Y)
	local compact = size.Y > 0 and size.Y < COMPACT_HEIGHT
	self.compact = compact

	local tabHeight = if compact then TAB_HEIGHT_COMPACT else TAB_HEIGHT
	local close = if compact then 40 else CLOSE_SIZE
	self.windowLimit.MaxSize = Vector2.new(if wide then 1000 else 560, 680)
	self.tabStrip.Size = UDim2.new(1, -(24 + close + 16), 0, tabHeight + TAB_TUCK + 6)
	self.card.Position = UDim2.fromOffset(0, tabHeight + 6)
	self.card.Size = UDim2.new(1, 0, 1, -(tabHeight + 6))
	self.closeButton.Position = UDim2.new(1, -close / 2 + 6, 0, tabHeight + 6 + close / 2 - 6)
	self.closeButton.Size = UDim2.fromOffset(close, close)
	for _, tab in self.tabs do
		local label = tabLabel(tab)
		label.TextSize = if compact then 17 else 24
		label.TextScaled = not wide
		label.AutomaticSize = if wide then Enum.AutomaticSize.X else Enum.AutomaticSize.None
		label.Size = if wide then UDim2.fromScale(0, 1) else UDim2.fromScale(0, 0.6)
		local flex = label:FindFirstChildOfClass("UIFlexItem") :: UIFlexItem
		flex.FlexMode = if wide then Enum.UIFlexMode.None else Enum.UIFlexMode.Fill
		local icon = (tab:FindFirstChild("Content") :: Frame):FindFirstChild("Icon") :: ImageLabel?
		if icon then
			icon.Visible = wide
		end
	end
	self.header.Size = UDim2.new(1, -(close / 2 - 4), 0, if compact then 32 else 52)
	local ribbon = if compact then RIBBON_HEIGHT_COMPACT else RIBBON_HEIGHT
	self.ribbon.Size = UDim2.new(0.86, 0, 0, ribbon)
	self.list.Size = UDim2.new(1, 0, 1, -(ribbon / 2 + 4))
	self.bodyPadding.PaddingTop = UDim.new(0, if compact then 8 else 16)
	self.bodyPadding.PaddingBottom = UDim.new(0, ribbon / 2 + (if compact then 6 else 14))
	local bodyLayout = (self.bodyPadding.Parent :: Instance):FindFirstChildOfClass("UIListLayout") :: UIListLayout
	bodyLayout.Padding = UDim.new(0, if compact then 8 else 14)
	local textLimit = self.ribbonText:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	textLimit.MaxTextSize = if compact then 16 else 24
	local headingLimit = self.heading:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	headingLimit.MaxTextSize = if compact then 26 else 40
	-- A narrow card keeps the trophy but not the heading, so the switch has room.
	self.heading.Visible = wide
	self.periodSwitch.Size = if wide then UDim2.fromScale(0.48, 1) else UDim2.new(1, -56, 1, 0)
	self.seasonLabel.Size = self.periodSwitch.Size
	local strip = self.tabStrip:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	strip.Padding = UDim.new(0, if wide then 12 else 6)
	for _, button in self.periods do
		button.TextSize = if compact then 16 elseif wide then 22 else 17
	end

	-- The Rank board shows its season in place of the switch (mockup 05-leaderboard-rank-tab).
	local rank = self.board == "Rank"
	self.periodSwitch.Visible = not rank
	self.seasonLabel.Visible = rank

	self.contentLayout.FillDirection = if wide then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	self.contentLayout.Padding = UDim.new(0, if compact then 12 else 18)
	self.podium.Size = if wide then UDim2.new(0.48, -9, 1, 0) else UDim2.fromScale(1, 0.42)
	local rowHeight = if compact then ROW_HEIGHT_COMPACT else ROW_HEIGHT
	for _, row in self.rows do
		row.frame.Size = UDim2.new(1, 0, 0, rowHeight)
		row.name.TextSize = if compact then 16 else 19
		row.value.TextSize = if compact then 22 else 28
	end
end

-- Shows the Rank tab (ranked is open in this server), or hides it.
function LeaderboardView.setRankVisible(self: LeaderboardView, visible: boolean)
	self.rankVisible = visible
	self.tabs.Rank.Visible = visible
	if not visible and self.board == "Rank" then
		self.board = "Highscore"
	end
	self:layout()
	self:render()
end

-- The tier of a number of rank points (Config.PVP.TIERS).
local function tierOf(points: number): string
	local id = Config.PVP.TIERS[1].id
	for _, tier in Config.PVP.TIERS do
		if points >= tier.from then
			id = tier.id
		end
	end
	return id
end

local function formatValue(board: Board, period: Period, value: number): string
	if board == "Level" then
		return if period == "week" then `{Format.withCommas(value)} EXP` else `Lv {value}`
	end
	return Format.withCommas(value)
end

local function isMine(entry: Entry): boolean
	local me = Players.LocalPlayer.UserId
	return entry.userId == me or (entry.userIds ~= nil and table.find(entry.userIds, me) ~= nil)
end

-- Draws the chosen board from the last snapshot (or "Loading…" before one arrives).
function LeaderboardView.render(self: LeaderboardView)
	local colors = Theme.Colors
	local coop = self.board == "Coop" -- ranked by pair, all time only
	local ranked = self.board == "Rank" -- this season only
	for key, tab in self.tabs do
		local picked = key == self.board
		tab.BackgroundColor3 = if picked then colors.Button else colors.ButtonSecondary
		tabLabel(tab).TextColor3 = if picked then colors.ButtonText else colors.ButtonSecondaryText
		tab.Size = UDim2.fromScale(0, if picked then 1 else 0.88) -- the picked tab stands a little taller
	end
	-- The Co-op board has one period: "All time" stays picked and "This week" goes pale.
	for key, button in self.periods do
		local picked = key == self.period
		button.BackgroundTransparency = if picked then 0 else 1
		local stroke = button:FindFirstChildOfClass("UIStroke") :: UIStroke
		stroke.Enabled = picked
		local usable = not (coop and key == "week")
		button.Active = usable
		button.TextColor3 = if usable then colors.Text else colors.ButtonDisabledText
	end

	local snapshot = self.snapshot
	local key = if coop then "Coop_all" elseif ranked then "Rank_season" else `{self.board}_{self.period}`
	local entries = if snapshot then snapshot.boards[key] else nil

	-- The podium: the first three, or empty blocks.
	for place, step in self.steps do
		local entry = entries and entries[place]
		setAvatars(step.avatars, entry)
		step.name.Text = if entry then entry.name else "—"
		step.value.Text = if entry then formatValue(self.board, self.period, entry.value) else ""
		step.value.Visible = entry ~= nil
	end

	for i, row in self.rows do
		local entry = entries and entries[i + 3]
		row.frame.Visible = entry ~= nil
		if entry then
			row.rank.Text = `#{entry.rank}`
			setAvatars(row.avatars, entry)
			row.name.Text = entry.name
			-- The chip shows the level, except where the value already is the level; on the Rank board the tier
			-- follows it, elsewhere the player's title.
			local level = if entry.level and not (self.board == "Level" and self.period == "all")
				then `Lv {entry.level}`
				else ""
			local sub = if ranked then tierOf(entry.value) else entry.title or ""
			row.chipText.Text = level
			row.chip.Visible = level ~= ""
			local icon = ranked and Config.PVP.RANK_ICONS_ENABLED
			row.badge.Visible = icon
			if icon then
				RankBadge.paint(row.badge, sub)
			end
			row.sub.Text = sub
			row.sub.Visible = sub ~= ""
			-- Without a chip or a line under it (a pair) the name sits in the middle of the row.
			local hasMeta = row.chip.Visible or row.sub.Visible
			row.meta.Visible = hasMeta
			row.name.Size = UDim2.new(1, -230, if hasMeta then 0.52 else 1, 0)
			row.name.TextYAlignment = if hasMeta then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Center
			row.value.Text = formatValue(self.board, self.period, entry.value)
			-- The player's own row stands out in gold.
			row.frame.BackgroundTransparency = if isMine(entry) then 0.45 else 1
		end
	end

	if not snapshot then
		self.status.Text = "Loading…"
		self.status.Visible = true
		self.ribbonText.Text = "—"
		return
	end
	-- The status line only shows when the list has nothing below the podium.
	local count = if entries then #entries else 0
	self.status.Text = if count > 3
		then ""
		elseif count > 0 then "Nobody else here yet. Play to join them!"
		elseif coop then "No co-op scores yet. Play a run with a friend to get on the board!"
		elseif ranked then if Config.PVP.SEASONS_ENABLED
			then "No ranked players yet this season. Play ranked to get on the board!"
			else "No ranked players yet. Play ranked to get on the board!"
		else "No scores yet. Play a run to get on the board!"
	self.status.Visible = count <= 3

	-- "#N" after the player's own value when they are on this board.
	local place = ""
	for _, entry in entries or {} do
		if isMine(entry) then
			place = ` · #{entry.rank}`
			break
		end
	end
	local you = snapshot.you
	local rank = you.rank
	local line: string
	if ranked and rank then
		self.seasonLabel.Text = if Config.PVP.SEASONS_ENABLED
			then `Season {rank.season} · ends {rank.seasonEnds}`
			else "All-time rank points"
		local tier = tierOf(rank.rating)
		local more = rank.minGames - rank.seasonGames
		line = if more > 0
			then `You: {tier} · {Format.withCommas(rank.rating)} · {more} more ranked {if more == 1
				then "game"
				else "games"} to show here`
			else `You: {tier} · {Format.withCommas(rank.rating)}{place} · {rank.wins}W {rank.losses}L{if (
					rank.draws or 0
				) > 0
				then ` {rank.draws}D`
				else ""}`
		if #rank.medals > 0 then
			line ..= `\nMedals: {table.concat(rank.medals, "  ·  ")}`
		end
	elseif coop then
		line = `Your co-op best: {Format.withCommas(you.coopBest)}{place}`
	elseif self.board == "Highscore" then
		line = if self.period == "week"
			then `Your best this week: {Format.withCommas(you.weekBest)}{place}`
			else `Your best: {Format.withCommas(you.best)}{place}`
	else
		line = if self.period == "week"
			then `Your EXP this week: {Format.withCommas(you.weekExp)}{place}`
			else `Your level: {you.level}{place}`
	end
	self.ribbonText.Text = line
end

function LeaderboardView.setSnapshot(self: LeaderboardView, snapshot: Snapshot)
	self.snapshot = snapshot
	self:render()
end

function LeaderboardView.open(self: LeaderboardView)
	Audio.play("open")
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	self:render()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.tabs[self.board]
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self.onClose()
			end
		end)
	end
end

function LeaderboardView.close(self: LeaderboardView)
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

function LeaderboardView.isOpen(self: LeaderboardView): boolean
	return self.gui.Enabled
end

-- For the Studio debug bridge: the podium and the visible rows as "rank name [chip sub] value" lines.
function LeaderboardView.describe(self: LeaderboardView): string
	local lines = { `{self.board}_{self.period} status="{self.status.Text}" you="{self.ribbonText.Text}"` }
	for place, step in self.steps do
		table.insert(lines, `podium {place}: {step.name.Text} {step.value.Text}`)
	end
	for _, row in self.rows do
		if row.frame.Visible then
			table.insert(lines, `{row.rank.Text} {row.name.Text} [{row.chipText.Text} {row.sub.Text}] {row.value.Text}`)
		end
	end
	return table.concat(lines, "\n")
end

return LeaderboardView
