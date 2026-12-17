--!strict
-- What the end-of-run screens share (their mockup): the mascot over the top edge of a cream card whose two halves
-- (what happened, what next) stack, or sit side by side on phones held sideways, and Play again beside Menu under a
-- speech bubble. The game over panel (Hud) and the PVP result (PvpView) are built with new(); the tutorial's panel
-- (TutorialPanel) from the pieces.
local TextService = game:GetService("TextService")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

export type EndCard = {
	header: ImageLabel,
	card: Frame,
	info: Frame, -- what happened
	choices: Frame, -- what to do next: the buttons at LayoutOrder 10
	choices: Frame, -- what to do next: the buttons at LayoutOrder 10
	setCheer: (cheer: boolean) -> (), -- the happy mascot, or the sad one
	setNote: (note: string?) -> (), -- the speech bubble over Play again
	-- Sizes it for one column, or two on phones held sideways; returns how far the header reaches into the card,
	-- which the column holding both takes as negative padding.
	arrange: (compact: boolean) -> number,
}

local colors, fonts = Theme.Colors, Theme.Fonts

local BUBBLE_ROOM = 22 -- above the buttons, where the speech bubble sits
local BUBBLE_WIDTH = 200 -- its text wraps past this
local BUTTON_HEIGHT = 54 + Theme.Spacing.ButtonLip
local MENU_WIDTH, MENU_GAP = 100, 12

local EndCard = {}

EndCard.WIDTH = 340
EndCard.WIDE_WIDTH = 600 -- the two columns

function EndCard.corner(radius: UDim): UICorner
	return create("UICorner", { CornerRadius = radius })
end

function EndCard.list(padding: number, direction: Enum.FillDirection?): UIListLayout
	return create("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, padding),
	})
end

-- A full-width, wrapping line (or lines) of text, as tall as it needs.
function EndCard.text(name: string, value: string, font: Font, size: number, color: Color3, order: number): TextLabel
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

-- A full-width column, as tall as its children.
function EndCard.column(name: string, order: number, padding: number, children: { Instance }): Frame
	local frame = create("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, { EndCard.list(padding) })
	for _, child in children do
		child.Parent = frame
	end
	return frame
end

-- The cream card's face: its color, round corners and outline.
function EndCard.style(frame: Frame)
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = colors.Panel
	EndCard.corner(Theme.Radius.Panel).Parent = frame
	create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }).Parent = frame
end

-- The thick EXP bar; returns it and the fill, whose X scale is the progress.
function EndCard.expBar(order: number): (Frame, Frame)
	local fill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = colors.HintFill,
		BorderSizePixel = 0,
	}, { EndCard.corner(UDim.new(0.5, 0)) })
	local bar = create("Frame", {
		Name = "ExpBar",
		LayoutOrder = order,
		Size = UDim2.new(1, -4, 0, 16),
		BackgroundColor3 = colors.ExpTrack,
		BorderSizePixel = 0,
	}, {
		EndCard.corner(UDim.new(0.5, 0)),
		create("UIStroke", { Color = colors.ButtonDisabledShadow, Thickness = 2 }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
			PaddingLeft = UDim.new(0, 3),
			PaddingRight = UDim.new(0, 3),
		}),
		fill,
	})
	return bar, fill
end

-- Play again and Menu side by side (Menu takes the row when Play again is gone), under the speech bubble.
local function buttons(playAgain: Frame, menu: Frame, order: number): (Frame, (note: string?) -> ())
	local words = EndCard.text("Text", "", fonts.Label, 13, colors.Text, 0)
	words.AutomaticSize = Enum.AutomaticSize.None -- measured in setNote: automatic sizing cut it short
	local bubble = create("Frame", {
		Name = "Bubble",
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, {
		EndCard.corner(UDim.new(0, 10)),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Pill }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
		words,
	})
	-- The tail is a turned square under the bubble; the patch hides the bubble's outline where they join.
	local tail = create("Frame", {
		Name = "Tail",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(9, 9),
		Rotation = 45,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, { create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Pill }) })
	local patch = create("Frame", {
		Name = "Patch",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(10, 3),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	playAgain.LayoutOrder, menu.LayoutOrder = 1, 2
	local row = create("Frame", {
		Name = "Row",
		Position = UDim2.fromOffset(0, BUBBLE_ROOM),
		Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		BackgroundTransparency = 1,
	}, { EndCard.list(MENU_GAP, Enum.FillDirection.Horizontal), playAgain, menu })
	local root = create("Frame", {
		Name = "Buttons",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, BUBBLE_ROOM + BUTTON_HEIGHT),
		BackgroundTransparency = 1,
	}, { row, bubble, tail, patch })

	local function place()
		local alone = not playAgain.Visible
		playAgain.Size = UDim2.new(1, -(MENU_WIDTH + MENU_GAP), 0, BUTTON_HEIGHT)
		menu.Size = if alone then UDim2.new(1, 0, 0, BUTTON_HEIGHT) else UDim2.fromOffset(MENU_WIDTH, BUTTON_HEIGHT)
		local x = if alone then 0 else -(MENU_WIDTH + MENU_GAP) / 2 -- the middle of Play again
		bubble.Position = UDim2.new(0.5, x, 0, BUBBLE_ROOM + 6)
		tail.Position = bubble.Position
		patch.Position = UDim2.new(0.5, x, 0, BUBBLE_ROOM + 5)
	end
	place()
	playAgain:GetPropertyChangedSignal("Visible"):Connect(place)

	local function setNote(note: string?)
		words.Text = note or ""
		if note then
			words.Size = UDim2.fromOffset(#note * 7, 16) -- until it is measured
			task.spawn(function()
				local params = Instance.new("GetTextBoundsParams")
				params.Text, params.Font, params.Size, params.Width = note, fonts.Label, words.TextSize, BUBBLE_WIDTH
				local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
				if ok and words.Text == note then
					words.Size = UDim2.fromOffset(math.ceil(bounds.X) + 2, math.ceil(bounds.Y))
				end
			end)
		end
		bubble.Visible = note ~= nil
		tail.Visible = bubble.Visible
		patch.Visible = bubble.Visible
	end
	setNote(nil)
	return root, setNote
end

-- `what` and `after` go in the two halves in LayoutOrder; the buttons go under `after`.
function EndCard.new(what: { GuiObject }, after: { GuiObject }, playAgain: Frame, menu: Frame): EndCard
	local header = create("ImageLabel", {
		Name = "Header",
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Image = Theme.Images.SadMascot,
		ZIndex = 2, -- over the card's top edge
	})
	-- The mockup's cream Menu, quieter than the pink Play again.
	Clay.setColors(
		menu,
		{ face = colors.Panel, lip = colors.ScoreCardEdge, text = colors.Text, outline = colors.Outline }
	)
	local row, setNote = buttons(playAgain, menu, 10)
	local info = EndCard.column("Info", 1, 10, what :: { Instance })
	local choices = EndCard.column("Choices", 2, 8, after :: { Instance })
	row.Parent = choices
	local card = EndCard.column("Card", 2, 10, { info, choices })
	local cardLayout = card:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	EndCard.style(card)
	local padding = create("UIPadding", {
		PaddingLeft = UDim.new(0, 22),
		PaddingRight = UDim.new(0, 22),
		Parent = card,
	})
	return {
		header = header,
		card = card,
		info = info,
		choices = choices,
		choices = choices,
		setCheer = function(cheer: boolean)
			header.Image = if cheer then Theme.Images.TutorialMascot else Theme.Images.SadMascot
		end,
		setNote = setNote,
		arrange = function(compact: boolean): number
			-- Smaller on phones held sideways, where the height is what runs out.
			header.Size = if compact then UDim2.fromOffset(128, 80) else UDim2.fromOffset(200, 125)
			padding.PaddingTop = UDim.new(0, if compact then 40 else 56)
			padding.PaddingBottom = UDim.new(0, if compact then 14 else 20)
			cardLayout.FillDirection = if compact then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
			cardLayout.Padding = UDim.new(0, if compact then 20 else 10)
			local share = if compact then UDim2.new(0.5, -10, 0, 0) else UDim2.fromScale(1, 0)
			info.Size, choices.Size = share, share
			return if compact then 36 else 53
		end,
	}
end

return EndCard
