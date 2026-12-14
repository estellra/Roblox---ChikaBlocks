--!strict
-- What the solo tutorial's "Tutorial complete!" panel is made of (see Hud.showTutorialComplete): the mascot over
-- the top edge, and a cream card with the score, what was earned (level, EXP, the items) and Menu. Built from the
-- mockup; Hud puts `header` and `card` in an overlay column, which shrinks to fit the screen.
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

export type Tile = { root: TextButton, amount: TextLabel, caption: TextLabel, scale: UIScale }

export type TutorialPanel = {
	header: ImageLabel,
	card: Frame,
	score: TextLabel,
	rewards: Frame, -- hidden until the run's rewards arrive
	levelUp: Frame,
	levelUpLabel: TextLabel,
	expLabel: TextLabel,
	expFill: Frame,
	titlesLabel: TextLabel,
	items: Frame, -- only when the items were given (the first completion)
	rotationTile: Tile,
	reviveTile: Tile,
	menuButton: TextButton,
	arrange: (compact: boolean) -> (), -- two columns on short screens
	hideTip: () -> (), -- the items' tooltip, which lives outside the panel
}

local colors, fonts = Theme.Colors, Theme.Fonts

local function text(name: string, value: string, font: Font, size: number, color: Color3, order: number): TextLabel
	return create("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		Text = value,
	})
end

local function corner(radius: UDim): UICorner
	return create("UICorner", { CornerRadius = radius })
end

local function list(padding: number, direction: Enum.FillDirection?): UIListLayout
	return create("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, padding),
	})
end

local function column(name: string, order: number, padding: number, children: { Instance }): Frame
	local frame = create("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, { list(padding) })
	for _, child in children do
		child.Parent = frame
	end
	return frame
end

-- A line of text with a sparkle either side; only as wide as it needs.
local function sparkled(name: string, value: string, size: number, color: Color3, order: number): Frame
	local function side(layoutOrder: number): ImageLabel
		return create("ImageLabel", {
			Name = "Sparkle",
			LayoutOrder = layoutOrder,
			Size = UDim2.fromOffset(size - 8, size - 8),
			BackgroundTransparency = 1,
			Image = Theme.Images.SparkleWhite,
			ImageColor3 = color,
		})
	end
	local label = text("Text", value, fonts.Title, size, color, 2)
	label.TextWrapped = false
	-- Measured, not AutomaticSize: that keeps a stale width when the panel's UIScale changes, under the sparkles.
	label.AutomaticSize = Enum.AutomaticSize.None
	label.Size = UDim2.fromOffset(size * #value // 2, size)
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Text, params.Font, params.Size = value, fonts.Title, size
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		if ok then
			label.Size = UDim2.fromOffset(bounds.X, size)
		end
	end)
	return create("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, size + 6),
		BackgroundTransparency = 1,
	}, { list(8, Enum.FillDirection.Horizontal), side(1), label, side(3) })
end

-- One item the tutorial pays out: its icon, how many, and what it is. `show` and `hide` work its tooltip: hover with a
-- mouse, hold with a finger, select with a gamepad.
local function tile(
	name: string,
	icon: string,
	fill: Color3,
	order: number,
	show: (item: GuiObject) -> (),
	hide: () -> ()
): Tile
	local amount = text("Amount", "", fonts.Title, 20, colors.Text, 2)
	local caption = text("Caption", "", fonts.Label, 14, colors.TextMuted, 3)
	local scale = create("UIScale", { Scale = 1 })
	local wide = icon == Theme.Images.Revive -- the wings are wider than tall: leave out the image's empty bands
	local root = create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(104, 104),
		BackgroundColor3 = fill,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
	}, {
		corner(Theme.Radius.TraySlot),
		create("UIStroke", {
			Color = colors.Outline,
			Thickness = Theme.Stroke.Pill,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border, -- a button's stroke would outline its (empty) text
		}),
		list(0),
		create("ImageLabel", {
			Name = "Icon",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(90, 58),
			BackgroundTransparency = 1,
			Image = icon,
			ScaleType = Enum.ScaleType.Fit,
			ImageRectOffset = if wide then Vector2.new(0, 92) else Vector2.zero,
			ImageRectSize = if wide then Vector2.new(512, 328) else Vector2.zero,
		}),
		amount,
		caption,
		scale,
	})
	-- A finger also fires the mouse events, in no useful order: touch goes by the press itself.
	root.MouseEnter:Connect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			show(root)
		end
	end)
	root.MouseLeave:Connect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			hide()
		end
	end)
	root.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		show(root)
		local held: RBXScriptConnection
		held = input.Changed:Connect(function()
			local state = input.UserInputState
			if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				held:Disconnect()
				hide()
			end
		end)
	end)
	root.SelectionGained:Connect(function()
		show(root)
	end)
	root.SelectionLost:Connect(hide)
	return { root = root, amount = amount, caption = caption, scale = scale }
end

local TutorialPanel = {}

-- `tipParent` holds the items' tooltip, so it is over everything and its text keeps its size when the panel shrinks.
function TutorialPanel.new(tipParent: ScreenGui): TutorialPanel
	local tip = create("TextLabel", {
		Name = "ItemTip",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(250, 64), -- three lines, four at most
		BackgroundColor3 = colors.Outline,
		BorderSizePixel = 0,
		FontFace = fonts.Body,
		TextSize = 14,
		TextColor3 = colors.Panel,
		TextWrapped = true,
		Visible = false,
		ZIndex = 10,
		Parent = tipParent,
	}, {
		corner(Theme.Radius.TraySlot),
		create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
	})
	local function hideTip()
		tip.Visible = false
	end
	local function tipAbove(words: string): (item: GuiObject) -> ()
		return function(item: GuiObject)
			local at = item.AbsolutePosition - tipParent.AbsolutePosition
			local margin = tip.Size.X.Offset / 2 + 8
			local x = math.min(at.X + item.AbsoluteSize.X / 2, tipParent.AbsoluteSize.X - margin)
			tip.Position = UDim2.fromOffset(math.max(x, margin), at.Y - 8)
			tip.Text = words
			tip.Visible = true
		end
	end

	local header = create("ImageLabel", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(176, 110),
		BackgroundTransparency = 1,
		Image = Theme.Images.TutorialMascot,
		ZIndex = 2, -- over the card's top edge
	})

	local score = text("Score", "0", fonts.Title, 46, colors.Text, 2)
	local scoreCard =
		column("ScoreCard", 2, 0, { text("Caption", "SCORE", fonts.Label, 14, colors.TextMuted, 1), score })
	scoreCard.BackgroundTransparency = 0
	scoreCard.BackgroundColor3 = colors.ScoreCard
	corner(Theme.Radius.Button).Parent = scoreCard
	create("UIStroke", { Color = colors.ScoreCardEdge, Thickness = 2 }).Parent = scoreCard
	create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }).Parent = scoreCard

	local levelUpLabel = text("LevelUp", "", fonts.Title, 16, colors.Combo, 1)
	levelUpLabel.Size = UDim2.fromOffset(0, 26)
	levelUpLabel.AutomaticSize = Enum.AutomaticSize.X
	levelUpLabel.TextWrapped = false
	local levelUp = create("Frame", {
		Name = "LevelUpPill",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = colors.LevelPill,
		BorderSizePixel = 0,
	}, {
		corner(UDim.new(0.5, 0)),
		create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		levelUpLabel,
	})
	local expLabel = text("Exp", "", fonts.Body, 15, colors.TextMuted, 2)
	local expFill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = colors.HintFill,
		BorderSizePixel = 0,
	}, { corner(UDim.new(0.5, 0)) })
	local expBar = create("Frame", {
		Name = "ExpBar",
		LayoutOrder = 3,
		Size = UDim2.new(1, -4, 0, 16),
		BackgroundColor3 = colors.ExpTrack,
		BorderSizePixel = 0,
	}, {
		corner(UDim.new(0.5, 0)),
		create("UIStroke", { Color = colors.ButtonDisabledShadow, Thickness = 2 }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
			PaddingLeft = UDim.new(0, 3),
			PaddingRight = UDim.new(0, 3),
		}),
		expFill,
	})
	local titlesLabel = text("Titles", "", fonts.Title, 16, colors.Title, 4)

	local rotationTile = tile(
		"Rotations",
		Theme.Images.Rotate,
		colors.Paper,
		1,
		tipAbove("Turns a piece in your tray until you place it. Used after the run's free turn. Not in PVP."),
		hideTip
	)
	local reviveTile = tile(
		"Revive",
		Theme.Images.Revive,
		colors.ReviveTile,
		2,
		tipAbove("At game over, clears the center 4×4 so you keep playing, with no Robux. Not in PVP."),
		hideTip
	)
	local tiles = create("Frame", {
		Name = "Tiles",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 104),
		BackgroundTransparency = 1,
	}, { list(12, Enum.FillDirection.Horizontal), rotationTile.root, reviveTile.root })
	local items = column("Items", 1, 6, { sparkled("Heading", "You got:", 19, colors.Title, 1), tiles })
	items.Visible = false

	local rewards = column("Rewards", 3, 6, { levelUp, expLabel, expBar, titlesLabel })
	rewards.Visible = false

	local menuRoot = Clay.button({ name = "Menu", text = "Menu", style = "secondary", order = 2 })

	local info = column("Info", 1, 10, {
		sparkled("Title", "Tutorial complete!", 27, colors.Text, 1),
		scoreCard,
		rewards,
	})
	local choices = column("Choices", 2, 10, { items, menuRoot })
	local card = column("Card", 2, 10, { info, choices })
	local cardLayout = card:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	card.BackgroundTransparency = 0
	card.BackgroundColor3 = colors.Panel
	corner(Theme.Radius.Panel).Parent = card
	create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }).Parent = card
	create("UIPadding", {
		PaddingTop = UDim.new(0, 44), -- room under the header's ribbon
		PaddingBottom = UDim.new(0, 18),
		PaddingLeft = UDim.new(0, 22),
		PaddingRight = UDim.new(0, 22),
	}).Parent =
		card

	return {
		header = header,
		card = card,
		score = score,
		rewards = rewards,
		levelUp = levelUp,
		levelUpLabel = levelUpLabel,
		expLabel = expLabel,
		expFill = expFill,
		titlesLabel = titlesLabel,
		items = items,
		rotationTile = rotationTile,
		reviveTile = reviveTile,
		menuButton = Clay.face(menuRoot),
		hideTip = hideTip,
		-- One column as in the mockup; two side by side on phones held sideways, where one column shrinks the text
		-- and Menu to half size.
		arrange = function(compact: boolean)
			cardLayout.FillDirection = if compact then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
			cardLayout.Padding = UDim.new(0, if compact then 20 else 10)
			local share = if compact then UDim2.new(0.5, -10, 0, 0) else UDim2.fromScale(1, 0)
			info.Size, choices.Size = share, share
		end,
	}
end

return TutorialPanel
