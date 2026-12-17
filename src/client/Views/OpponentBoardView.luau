--!strict
-- The opponent's card in a PVP match (mockup 07-match-playing): a colored circle and their name, their score in the
-- match, their board in small with its colors (garbage grey), and their IN column, the garbage lines waiting for them
-- as plain grey squares (their sides are only shown to the player they are coming for). It only draws what
-- PvpRunController hands it from Net.PvpOpponentBoard (see PvpBoardCodec); it never knows the opponent's tray.
-- The blocks are in the opponent's block skin (setSkin), not the local player's.
-- A wide card puts the name and score in a stack right of the IN column, so the board takes the card's height; a card
-- too narrow for that (a 4:3 tablet) puts them in a bar along its top instead. While its area's "Split" attribute is
-- set (a phone, see Gui) that bar is a panel of its own above the board's card.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Block = require("./Block")
local Config = require(ReplicatedStorage.Shared.Config)
local Format = require("./Format")
local Theme = require("./Theme")
local create = require("./Create")

local SIZE = Config.GRID_SIZE
local QUEUE = Config.PVP.GARBAGE_QUEUE_MAX
local HEADER_SHARE = 0.17 -- of the card's inner height, for the name bar of a narrow card
local CIRCLE_SIZE = 28
local NAME_TEXT_SIZE, SCORE_TEXT_SIZE = 28, 44 -- in the side stack (the score shrinks to fit it)
local BAR_TEXT_SIZE = 24 -- in the name bar
local IN_SIZE = 26 -- the IN column's squares
local COLUMN_GAP = 12 -- between the small board, the IN column, and the side stack
local CAPTION_HEIGHT, IN_GAP = 16, 4 -- the IN column's caption, and the gap between its rows
local CARD_PADDING_X, CARD_PADDING_Y = 14, 12
-- The side stack's least width; the board shrinks to leave it, unless a name bar would leave a bigger board.
local MIN_INFO = 140
local SIDE_ROOM = 2 * COLUMN_GAP + IN_SIZE + 4 + MIN_INFO
-- Split: the name bar, the gap under it, and its IN squares
local BAR_HEIGHT, BAR_GAP = 42, 6
local SPLIT_IN_SIZE = 24

local OpponentBoardView = {}
OpponentBoardView.__index = OpponentBoardView

export type OpponentBoardView = typeof(setmetatable(
	{} :: {
		card: Frame,
		circle: Frame,
		nameLabel: TextLabel,
		scoreLabel: TextLabel,
		blocks: { Frame },
		shown: { number },
		skin: string, -- the opponent's block skin id
		queue: { Frame }, -- bottom first
		splitConnection: RBXScriptConnection,
	},
	OpponentBoardView
))

-- `size` at most; smaller on a short card, so the squares, the caption and the gaps all stay inside the column.
local function inSlotSize(size: number): UDim2
	return UDim2.new(0, size, 1 / QUEUE, -math.ceil((CAPTION_HEIGHT + IN_GAP * QUEUE) / QUEUE))
end

local function inSlot(order: number): Frame
	return create("Frame", {
		Name = `In{order}`,
		LayoutOrder = order,
		Size = inSlotSize(IN_SIZE),
		BackgroundColor3 = Theme.Colors.Pieces[Config.PVP.GARBAGE_COLOR],
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = Enum.AspectType.FitWithinMaxSize }),
		create("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
		create("UIStroke", { Color = Theme.Colors.TextMuted, Thickness = 1.5 }),
	})
end

function OpponentBoardView.new(parent: GuiObject): OpponentBoardView
	local colors, fonts = Theme.Colors, Theme.Fonts

	local circle = create("Frame", {
		Name = "Circle",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(CIRCLE_SIZE, CIRCLE_SIZE),
		BackgroundColor3 = colors.ButtonSecondary,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = 2 }),
		create("ImageLabel", {
			Name = "Avatar",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
	})
	local nameLabel = create("TextLabel", {
		Name = "Name",
		LayoutOrder = 2,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = NAME_TEXT_SIZE,
		TextColor3 = colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local nameFlex = create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = nameLabel })
	local scoreLabel = create("TextLabel", {
		Name = "Score",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = SCORE_TEXT_SIZE,
		TextColor3 = colors.Text,
		Text = "0",
	}, {
		create("UITextSizeConstraint", { MinTextSize = 20, MaxTextSize = SCORE_TEXT_SIZE }),
	})
	local scoreCaption = create("TextLabel", {
		Name = "ScoreCaption",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		FontFace = fonts.Label,
		TextSize = 13,
		TextColor3 = colors.TextMuted,
		Text = "SCORE",
	})
	local nameRow = create("Frame", {
		Name = "NameRow",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	})
	local infoPanel = create("Frame", {
		Name = "Info",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 1,
	}, {
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
		nameRow,
		scoreCaption,
	})
	local header = create("Frame", {
		Name = "Header",
		Size = UDim2.fromScale(1, HEADER_SHARE),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	})

	-- The small board: the same blocks as the big one, without the motion.
	local grid = create("Frame", {
		Name = "Board",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Board,
		BorderSizePixel = 0,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = Enum.AspectType.FitWithinMaxSize }),
		create("UICorner", { CornerRadius = UDim.new(0, 8) }),
		create("UIStroke", { Color = colors.Outline, Thickness = 2 }),
	})
	local cells = create("Frame", {
		Name = "Cells",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.94),
		BackgroundTransparency = 1,
		Parent = grid,
	})
	local blocks: { Frame } = table.create(SIZE * SIZE)
	for y = 0, SIZE - 1 do
		for x = 0, SIZE - 1 do
			local block = create("Frame", {
				Name = "Block",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.86, 0.86),
				BackgroundColor3 = colors.CellEmpty,
				BorderSizePixel = 0,
			}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
			Block.decorate(block)
			create("Frame", {
				Name = `Cell_{x}_{y}`,
				Position = UDim2.fromScale(x / SIZE, y / SIZE),
				Size = UDim2.fromScale(1 / SIZE, 1 / SIZE),
				BackgroundTransparency = 1,
				Parent = cells,
			}, { block })
			blocks[y * SIZE + x + 1] = block
		end
	end

	local queue: { Frame } = {}
	local column = create("Frame", {
		Name = "In",
		Size = UDim2.new(0, IN_SIZE + 4, 1, 0),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			Padding = UDim.new(0, IN_GAP),
		}),
		create("TextLabel", {
			Name = "Caption",
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, CAPTION_HEIGHT),
			BackgroundTransparency = 1,
			FontFace = fonts.Label,
			TextSize = 11,
			TextColor3 = colors.TextMuted,
			Text = "IN",
		}),
	})
	for i = 1, QUEUE do
		-- Listed top to bottom, so the slot nearest to entering (queue[1]) is the last one.
		local slot = inSlot(QUEUE - i + 1)
		slot.Parent = column
		queue[i] = slot
	end

	local boardHolder = create("Frame", {
		Name = "BoardHolder",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = Enum.AspectType.FitWithinMaxSize }),
		grid,
	})
	local body = create("Frame", {
		Name = "Body",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, COLUMN_GAP),
		}),
		boardHolder,
		column,
		infoPanel,
	})
	column.LayoutOrder = 2

	local card = create("Frame", {
		Name = "Opponent",
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	}, {
		header,
		body,
	})

	-- One panel for everything, or (split) a panel for the header and one for the board.
	local function panel(frame: GuiObject): (UIStroke, UIPadding)
		frame.BackgroundColor3 = colors.Panel
		frame.BorderSizePixel = 0
		create("UICorner", { CornerRadius = Theme.Radius.Panel, Parent = frame })
		local stroke = create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel, Parent = frame })
		return stroke, create("UIPadding", { Parent = frame })
	end
	local cardStroke, cardPadding = panel(card)
	local headerStroke, headerPadding = panel(header)
	local bodyStroke, bodyPadding = panel(body)
	local function pad(padding: UIPadding, x: number, top: number, bottom: number)
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, x), UDim.new(0, x)
		padding.PaddingTop, padding.PaddingBottom = UDim.new(0, top), UDim.new(0, bottom)
	end
	local function applyLayout()
		local split = parent:GetAttribute("Split") == true
		local side = false
		if not split then
			local width = card.AbsoluteSize.X - 2 * CARD_PADDING_X
			local height = card.AbsoluteSize.Y - 2 * CARD_PADDING_Y
			local sideBoard = math.min(height, width - SIDE_ROOM)
			local barBoard = math.min(height * (1 - HEADER_SHARE), width - COLUMN_GAP - IN_SIZE - 4)
			side = sideBoard > 0 and sideBoard >= barBoard
		end
		card.BackgroundTransparency = if split then 1 else 0
		header.Visible = not side
		infoPanel.Visible = side
		header.BackgroundTransparency = if split then 0 else 1
		body.BackgroundTransparency = header.BackgroundTransparency
		cardStroke.Enabled = not split
		headerStroke.Enabled, bodyStroke.Enabled = split, split
		local cardX, cardY = if split then 0 else CARD_PADDING_X, if split then 0 else CARD_PADDING_Y
		pad(cardPadding, cardX, cardY, cardY)
		pad(headerPadding, if split then 12 else 0, 0, 0)
		pad(bodyPadding, if split then 14 else 0, if split then 10 else 0, if split then 10 else 0)
		if split then
			header.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
			body.Position = UDim2.fromOffset(0, BAR_HEIGHT + BAR_GAP)
			body.Size = UDim2.new(1, 0, 1, -(BAR_HEIGHT + BAR_GAP))
		else
			local bar = if side then 0 else HEADER_SHARE
			header.Size = UDim2.fromScale(1, HEADER_SHARE)
			body.Position = UDim2.fromScale(0, bar)
			body.Size = UDim2.fromScale(1, 1 - bar)
		end
		boardHolder.Size = if side then UDim2.new(1, -SIDE_ROOM, 1, 0) else UDim2.fromScale(1, 1)
		if side then
			circle.Parent = nameRow
			nameLabel.Parent = nameRow
			scoreLabel.Parent = infoPanel
			nameFlex.FlexMode = Enum.UIFlexMode.Shrink -- a long name shrinks (and truncates) instead of the row growing
			nameLabel.AutomaticSize = Enum.AutomaticSize.X
			nameLabel.TextSize = NAME_TEXT_SIZE
			scoreLabel.TextScaled = true
			scoreLabel.AutomaticSize = Enum.AutomaticSize.None
			scoreLabel.Size = UDim2.new(1, 0, 0, 50)
			scoreLabel.TextXAlignment = Enum.TextXAlignment.Center
		else
			circle.Parent = header
			nameLabel.Parent = header
			scoreLabel.Parent = header
			nameFlex.FlexMode = Enum.UIFlexMode.Fill
			nameLabel.AutomaticSize = Enum.AutomaticSize.None
			nameLabel.TextSize = BAR_TEXT_SIZE
			scoreLabel.TextScaled = false
			scoreLabel.AutomaticSize = Enum.AutomaticSize.X
			scoreLabel.Size = UDim2.fromScale(0, 1)
			scoreLabel.TextXAlignment = Enum.TextXAlignment.Right
			scoreLabel.TextSize = BAR_TEXT_SIZE
		end
		local inSize = if split then SPLIT_IN_SIZE else IN_SIZE
		column.Size = UDim2.new(0, inSize + 4, 1, 0)
		for _, slot in queue do
			slot.Size = inSlotSize(inSize)
		end
	end
	applyLayout()
	-- Destroyed with the card, so it needs no disconnecting.
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)

	return setmetatable({
		splitConnection = parent:GetAttributeChangedSignal("Split"):Connect(applyLayout),
		card = card,
		circle = circle,
		nameLabel = nameLabel,
		scoreLabel = scoreLabel,
		blocks = blocks,
		shown = table.create(SIZE * SIZE, 0),
		skin = "classic",
		queue = queue,
	}, OpponentBoardView)
end

--- Who the opponent is: the name next to the circle, and their avatar in it (a plain circle for a bot).
function OpponentBoardView.setName(self: OpponentBoardView, name: string, userId: number?)
	self.nameLabel.Text = name
	local avatar = self.circle:FindFirstChild("Avatar") :: ImageLabel
	avatar.Image = Format.headshot(userId)
end

--- ■■■'s card (MOCKUP_CH05 A4): the paper gone old, a hazy pastel dot for a face; off for everyone else.
function OpponentBoardView.setFaded(self: OpponentBoardView, on: boolean)
	local paper = if on then Color3.fromHex("#faf4ea") else Theme.Colors.Panel
	for _, name in { "Header", "Body" } do
		local frame = self.card:FindFirstChild(name)
		if frame and frame:IsA("Frame") then
			frame.BackgroundColor3 = paper
		end
	end
	self.card.BackgroundColor3 = paper
	self.circle.BackgroundColor3 = if on then Color3.new(1, 1, 1) else Theme.Colors.ButtonSecondary
	local haze = self.circle:FindFirstChild("Haze")
	if on and not haze then
		create("UIGradient", {
			Name = "Haze",
			Color = ColorSequence.new(Color3.fromHex("#c9b6f2"), Color3.fromHex("#f7b6cf")),
			Rotation = 45,
			Parent = self.circle,
		})
	elseif not on and haze then
		haze:Destroy()
	end
	if on then
		(self.circle:FindFirstChild("Avatar") :: ImageLabel).Image = ""
	end
end

--- The block skin the opponent wears.
function OpponentBoardView.setSkin(self: OpponentBoardView, skin: string)
	self.skin = skin
	for index, block in self.blocks do
		Block.paint(block, self.shown[index], skin)
	end
end

--- Draws the opponent's board, score and how many garbage lines wait for them (a PvpBoardCodec.View).
function OpponentBoardView.render(self: OpponentBoardView, view: { cells: { number }, score: number, pending: number })
	for index, value in view.cells do
		if self.shown[index] ~= value and self.blocks[index] then
			Block.paint(self.blocks[index], value, self.skin)
			self.shown[index] = value
		end
	end
	self.scoreLabel.Text = Format.withCommas(view.score)
	for i, slot in self.queue do
		slot.BackgroundTransparency = if i <= view.pending then 0 else 1
	end
end

--- An empty board and score, for a match that is about to start.
function OpponentBoardView.reset(self: OpponentBoardView)
	self:render({ cells = table.create(SIZE * SIZE, 0), score = 0, pending = 0 })
end

function OpponentBoardView.destroy(self: OpponentBoardView)
	self.splitConnection:Disconnect()
	self.card:Destroy()
end

return OpponentBoardView
