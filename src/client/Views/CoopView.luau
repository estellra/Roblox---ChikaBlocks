--!strict
-- Co-op screen over the menu, after its landscape mockup: a cream card on the sky with "Co-op" and a "?" (How Co-op
-- works, the tutorial) at the top. On a wide screen held sideways it has two columns: on the left a picture over
-- Co-op and Duel with Blocky (the bot); on the right the other players in the server under an "In this server (N)"
-- pill, each with their avatar, level, Duel (once PVP is playable, for a friendly match) and Invite, over Invite
-- friends. On a narrow screen it is one column: a shorter picture, the players, then the bot buttons. While something
-- is going on (the player is in a room, waits on an answer, or can't invite yet) a card saying so takes the picture's
-- place. It only draws what CoopController hands it (setState) and reports presses; the server decides everything.
-- The card is as tall as what it holds (up to the screen).
-- Closing works by the X button, Escape or Backspace, and the gamepad B button.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local BUTTON_HEIGHT = 52 + Theme.Spacing.ButtonLip -- the face is above the minimum touch size; the lip comes on top
local ROW_HEIGHT = BUTTON_HEIGHT + 20
local TEXT_SCALE = 1.5 -- every text on this screen, over the sizes the other screens use
local LABEL_SIZE = math.round(Theme.TextSize.Label * TEXT_SCALE) -- buttons
local BUTTON_WIDTH = 180
local PAIR_BUTTON_WIDTH = 140 -- each of Duel and Invite, side by side
local AVATAR_SIZE = 56
local WHO_HEIGHT = 62 -- the name over the level
local STACKED_ROW_HEIGHT = WHO_HEIGHT + 6 + BUTTON_HEIGHT + 20
local CARD_SIDES = 2 * 18 + 3 + 10 -- the card's side padding and the list's (its scroll bar room)
local ROW_SIDES = 2 * 12 + 2 * 10 + 4 -- the people panel's padding, the row's and their edges
-- Below this row width Duel and Invite go under the avatar and name, which would have no room beside them.
local ROW_MIN_WIDTH = AVATAR_SIZE + 10 + 120 + 10 + 2 * PAIR_BUTTON_WIDTH + 10
local WIDE_SCREEN = 680 -- a screen held sideways at least this wide gets the two columns
local WIDE_MAX = 960 -- the card's widest, with two columns and with one
local NARROW_MAX = 520
local LEFT_SHARE = 0.38 -- of the width, for the picture and the bot buttons
local COLUMN_GAP = 20
local ART_ASPECT = 1.28 -- the picture's card with two columns, width over height
local ART_HEIGHT_NARROW = 190
local PILL_HEIGHT = 60
local ICON_SIZE = 32
local ICON_GAP = 8
local CLOSE_SIZE = 48
local HEADER_HEIGHT = 64
local BODY_PADDING = 14 -- above and below what the card holds
local BODY_GAP = 8 -- between the header and the rest
local CARD_MARGIN = 16 -- left free above and below the card
local OPEN_START_SCALE = 0.94 -- the card grows from this as the screen opens
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

-- Why somebody can't be invited, as their button says it (the server publishes it as the CoopBusy attribute).
local BUSY_TEXT: { [string]: string } = {
	room = "In a room",
	tutorial = "In tutorial",
	loading = "Joining…",
}

export type Person = { userId: number, name: string, level: number?, busy: string? }

export type State = {
	people: { Person },
	inRoom: boolean,
	partnerName: string?, -- the other player of the room
	partnerLeft: boolean,
	invitingUserId: number?, -- who the player has an invitation out to
	myBusy: string?, -- why the player can't invite right now: "tutorial" or "loading" (in a room is inRoom)
	status: string?, -- how the last invitation ended
	canInviteFriends: boolean,
	canDuel: boolean, -- PVP is playable: free people get a Duel button too
}

type Callbacks = {
	onClose: () -> (),
	onInvite: (userId: number) -> (),
	onDuel: (userId: number) -> (),
	onCancel: () -> (),
	onLeave: () -> (),
	onInviteFriends: () -> (),
	onTutorial: () -> (),
	onPractice: () -> (), -- Co-op with Blocky, the bot
	onPracticeDuel: () -> (), -- a practice PVP match against Blocky
}

type Row = {
	frame: Frame,
	layout: UIListLayout,
	who: Frame, -- the avatar, name and level
	whoFlex: UIFlexItem,
	buttons: Frame,
	avatar: ImageLabel,
	name: TextLabel,
	level: TextLabel,
	button: Frame,
	face: TextButton,
	duelButton: Frame,
	duelFace: TextButton,
	userId: number,
	action: ("invite" | "cancel")?, -- what pressing the button does; nil when it is disabled
}

local CoopView = {}
CoopView.__index = CoopView

export type CoopView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		card: Frame,
		cardLimit: UISizeConstraint,
		content: ScrollingFrame,
		columns: UIListLayout,
		leftColumn: Frame,
		rightColumn: Frame,
		art: Frame,
		notice: Frame,
		list: Frame,
		count: TextLabel,
		rows: { Row },
		roomText: TextLabel,
		note: TextLabel,
		status: TextLabel,
		empty: Frame,
		friendsButton: Frame,
		leaveButton: Frame,
		helpButton: TextButton,
		practiceButton: Frame,
		practiceDuelButton: Frame,
		closeButton: TextButton,
		pop: UIScale,
		wide: boolean, -- drawn last with two columns
		narrow: boolean, -- the rows were last drawn for a narrow card
		state: State,
		callbacks: Callbacks,
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
	},
	CoopView
))

local function text(
	name: string,
	value: string,
	font: Font,
	size: number,
	color: Color3,
	props: { [string]: any }?
): TextLabel
	local label = create("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = value,
	})
	for key, prop in props or {} do
		(label :: any)[key] = prop
	end
	return label
end

-- A centered paragraph that wraps and grows with its text.
local function paragraph(name: string, order: number, font: Font, size: number, color: Color3): TextLabel
	return text(name, "", font, size, color, {
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
	})
end

local function list(direction: Enum.FillDirection, padding: number, props: { [string]: any }?): UIListLayout
	local layout = create("UIListLayout", {
		FillDirection = direction,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, padding),
	})
	for key, prop in props or {} do
		(layout :: any)[key] = prop
	end
	return layout
end

-- A frame as wide as `width` that is as tall as what it holds.
local function column(name: string, order: number, width: UDim2, children: { Instance }): Frame
	return create("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = width,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, children)
end

-- A Clay button whose text shrinks, on one line, when the button is too narrow for it at LABEL_SIZE (a phone held
-- sideways). TextScaled would wrap it instead.
local function clayButton(props: Clay.ButtonProps): Frame
	local root = Clay.button(props)
	local face = Clay.face(root)
	local function fit()
		face.TextSize = LABEL_SIZE
		local padding = face:FindFirstChildOfClass("UIPadding") -- the icon's room
		local room = face.AbsoluteSize.X - (if padding then padding.PaddingLeft.Offset else 0) - 20
		local need = face.TextBounds.X
		if need > room and room > 0 then
			face.TextSize = math.max(14, math.floor(LABEL_SIZE * room / need))
		end
	end
	face:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	face:GetPropertyChangedSignal("Text"):Connect(fit)
	return root
end

-- An icon before a Clay button's text, as in the mockup. "" (not uploaded yet) leaves the text alone.
local function addIcon(button: Frame, image: string)
	if image == "" then
		return
	end
	local face = Clay.face(button)
	create("UIPadding", { PaddingLeft = UDim.new(0, ICON_SIZE + ICON_GAP), Parent = face })
	local icon = create("ImageLabel", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
		BackgroundTransparency = 1,
		Image = image,
		ZIndex = face.ZIndex,
		Parent = face,
	})
	-- The face's text is centered in what the padding leaves: the icon goes just left of it.
	local function place()
		icon.Position = UDim2.new(0.5, -face.TextBounds.X / 2 - ICON_SIZE - ICON_GAP, 0.5, 0)
	end
	face:GetPropertyChangedSignal("TextBounds"):Connect(place)
	place()
	button:GetAttributeChangedSignal("Disabled"):Connect(function()
		icon.ImageTransparency = if button:GetAttribute("Disabled") == true then 0.5 else 0
	end)
end

-- Shows or hides the icon addIcon gave a button, and the room it takes before the text.
local function showIcon(button: Frame, shown: boolean)
	local face = Clay.face(button)
	local icon = face:FindFirstChild("Icon") :: ImageLabel?
	local padding = face:FindFirstChildOfClass("UIPadding")
	if icon and padding then
		icon.Visible = shown
		padding.PaddingLeft = UDim.new(0, if shown then ICON_SIZE + ICON_GAP else 0)
	end
end

-- Invite friends as a ticket, as in the mockup: a notch in each end and a dashed line just inside each.
local function ticket(button: Frame)
	local face = Clay.face(button)
	local padding = face:FindFirstChildOfClass("UIPadding")
	local shift = if padding then padding.PaddingLeft.Offset else 0 -- the icon's room moves what the face holds
	-- The face's outline is drawn outside its edge, where clipping its children can't reach. So each notch is a
	-- whole circle over the edge, filled with the card colour to hide that outline, shown through a window that
	-- cuts away its outer half.
	local stroke = Theme.Stroke.Button
	local radius = 10
	local reach = stroke + 1 -- how far past the edge the window goes: over the outline, no further
	local windowWidth = reach + radius + stroke
	for _, side in { 0, 1 } do
		local inward = if side == 0 then 1 else -1
		create("Frame", {
			Name = "Notch",
			AnchorPoint = Vector2.new(side, 0.5),
			Position = UDim2.new(side, (if side == 0 then -shift else 0) - inward * reach, 0.5, 0),
			Size = UDim2.fromOffset(windowWidth, 2 * (radius + stroke + 1)),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = face.ZIndex,
			Parent = face,
		}, {
			create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(side, inward * reach, 0.5, 0), -- the face edge
				Size = UDim2.fromOffset(2 * radius, 2 * radius),
				BackgroundColor3 = Theme.Colors.Panel,
				ZIndex = face.ZIndex,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke", { Color = Theme.Colors.Outline, Thickness = stroke }),
			}),
		})
		for dash = 0, 3 do
			create("Frame", {
				Name = "Dash",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(side, (if side == 0 then -shift else 0) + inward * 28, 0, 8 + dash * 10),
				Size = UDim2.fromOffset(2, 6),
				BackgroundColor3 = Theme.Colors.FriendsButtonShadow,
				BorderSizePixel = 0,
				ZIndex = face.ZIndex,
				Parent = face,
			})
		end
	end
end

-- Block pieces and sparkles floating on the sky around the card, as in the mockup. The card covers whatever of
-- them is in its way on a narrow screen.
local DECOR_CELL = 24
local DECOR_PIECES = {
	{ cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } }, color = 1, at = UDim2.fromScale(0.08, 0.68), turn = -24 },
	{ cells = { { 0, 0 }, { 0, 1 }, { 1, 1 } }, color = 6, at = UDim2.fromScale(0.93, 0.56), turn = 18 },
}
local DECOR_SPARKLES = {
	{ at = UDim2.fromScale(0.91, 0.32), size = 34, color = Color3.new(1, 1, 1) },
	{ at = UDim2.fromScale(0.05, 0.3), size = 22, color = Color3.new(1, 1, 1) },
}

local function floatingDecor(parent: Instance)
	local colors = Theme.Colors
	for _, piece in DECOR_PIECES do
		local frame = create("Frame", {
			Name = "Piece",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = piece.at,
			Size = UDim2.fromOffset(3 * DECOR_CELL, 2 * DECOR_CELL),
			Rotation = piece.turn,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = parent,
		})
		for _, cell in piece.cells do
			create("Frame", {
				Position = UDim2.fromOffset(cell[1] * DECOR_CELL, cell[2] * DECOR_CELL),
				Size = UDim2.fromOffset(DECOR_CELL - 2, DECOR_CELL - 2),
				BackgroundColor3 = colors.Pieces[piece.color],
				BackgroundTransparency = 0.3,
				ZIndex = 2,
				Parent = frame,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0, 5) }),
				create("UIStroke", { Color = colors.PieceOutlines[piece.color], Thickness = 2, Transparency = 0.3 }),
			})
		end
	end
	for _, sparkle in DECOR_SPARKLES do
		create("ImageLabel", {
			Name = "Sparkle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = sparkle.at,
			Size = UDim2.fromOffset(sparkle.size, sparkle.size),
			BackgroundTransparency = 1,
			Image = Theme.Images.SparkleWhite,
			ImageColor3 = sparkle.color,
			ZIndex = 2,
			Parent = parent,
		})
	end
end

local function newRow(index: number): Row
	local colors, fonts = Theme.Colors, Theme.Fonts
	local name = text("Name", "", fonts.Title, 28, colors.Text, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local level = text("Level", "", fonts.Body, 22, colors.TextMuted, {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local names = create("Frame", {
		Name = "Names",
		LayoutOrder = 2,
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 1,
	}, {
		list(Enum.FillDirection.Vertical, 0, { VerticalAlignment = Enum.VerticalAlignment.Center }),
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		name,
		level,
	})
	-- Their Roblox head shot in a circle, with a green dot: they are in this server.
	local avatar = create("ImageLabel", {
		Name = "Avatar",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(AVATAR_SIZE, AVATAR_SIZE),
		BackgroundColor3 = colors.CellEmpty,
		Image = "",
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.RowBorder, Thickness = 2 }),
		create("Frame", {
			Name = "Online",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 1, 1, 1),
			Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = colors.Online,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = colors.TraySlot, Thickness = 2 }),
		}),
	})
	local button = clayButton({
		name = "Action",
		text = "Invite",
		style = "primary",
		order = 4,
		size = UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT),
		textSize = LABEL_SIZE,
	})
	addIcon(button, Theme.Images.IconInvite)
	local duelButton = clayButton({
		name = "Duel",
		text = "Duel",
		style = "secondary",
		order = 3,
		size = UDim2.fromOffset(PAIR_BUTTON_WIDTH, BUTTON_HEIGHT),
		textSize = LABEL_SIZE,
	})
	addIcon(duelButton, Theme.Images.IconDuel)
	duelButton.Visible = false
	local function line(): UIListLayout
		return list(Enum.FillDirection.Horizontal, 10, { VerticalAlignment = Enum.VerticalAlignment.Center })
	end
	local who = create("Frame", {
		Name = "Who",
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 1,
	}, { line(), avatar, names })
	local buttons = create("Frame", {
		Name = "Buttons",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, BUTTON_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
	}, { line(), duelButton, button })
	local layout = line()
	-- A white card with a thin edge, like the mockup's rows.
	local frame = create("Frame", {
		Name = `Person{index}`,
		LayoutOrder = index,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		BackgroundColor3 = colors.TraySlot,
		BorderSizePixel = 0,
		Visible = false,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.RowBorder, Thickness = 2 }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
		layout,
		who,
		buttons,
	})
	-- The avatar and name take whatever width the buttons leave.
	local whoFlex = create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = who })
	return {
		frame = frame,
		layout = layout,
		who = who,
		whoFlex = whoFlex,
		buttons = buttons,
		avatar = avatar,
		name = name,
		level = level,
		button = button,
		face = Clay.face(button),
		duelButton = duelButton,
		duelFace = Clay.face(duelButton),
		userId = 0,
	}
end

function CoopView.new(playerGui: PlayerGui, callbacks: Callbacks): CoopView
	local colors, fonts, images = Theme.Colors, Theme.Fonts, Theme.Images

	-- Opaque full-screen sky over the menu; the card sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "CoopBackdrop",
		DisplayOrder = 12,
		ResetOnSpawn = false,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, { Clay.sky("Fill", true) })
	floatingDecor(backdrop)
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	-- "Co-op" and the "?" beside it: How Co-op works, the tutorial.
	local helpButton = Clay.iconButton({ name = "Help", text = "?", order = 2 })
	helpButton.Size = UDim2.fromOffset(56, 56)
	local helpMark = helpButton:FindFirstChild("Icon") :: TextLabel
	helpMark.TextSize = 40
	helpButton.BackgroundColor3 = colors.Reward
	local header = create("Frame", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, -CLOSE_SIZE, 0, HEADER_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		list(Enum.FillDirection.Horizontal, 12, { VerticalAlignment = Enum.VerticalAlignment.Center }),
		text("Heading", "Co-op", fonts.Title, 60, colors.Text, {
			LayoutOrder = 1,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextTruncate = Enum.TextTruncate.None,
		}),
		helpButton,
	})

	-- The picture: a pink card with the two friends at one board, its ribbon drawn in.
	local art = create("Frame", {
		Name = "Art",
		Size = UDim2.new(1, 0, 0, ART_HEIGHT_NARROW),
		BackgroundColor3 = colors.CoopArt,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.CoopArtEdge, Thickness = 4 }),
		create("ImageLabel", {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -12, 1, -12),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = images.CoopArt,
		}),
	})

	-- In the picture's place while something is going on: the room the player is in with who they are with and the
	-- way out, the invitation they wait on or how the last one ended, and why they can't invite yet.
	local roomText = paragraph("RoomText", 1, fonts.Title, 27, colors.Text)
	local note = paragraph("Note", 2, fonts.Body, 24, colors.Title)
	local status = paragraph("Status", 3, fonts.Title, 27, colors.Title)
	local leaveRoot = clayButton({
		name = "Leave",
		text = "Leave room",
		style = "secondary",
		order = 4,
		size = UDim2.new(0.8, 0, 0, BUTTON_HEIGHT),
		textSize = LABEL_SIZE,
	})
	local notice = create("Frame", {
		Name = "Notice",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.Lavender,
		BorderSizePixel = 0,
		Visible = false,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.Title, Thickness = 2 }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 18),
			PaddingBottom = UDim.new(0, 16),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
		list(Enum.FillDirection.Vertical, 10, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		roomText,
		note,
		status,
		leaveRoot,
	})
	local hero = column("Hero", 1, UDim2.fromScale(1, 0), { art, notice })

	-- Blocky, the bot, for when nobody else can play.
	local practiceRoot = clayButton({
		name = "PracticeCoop",
		text = "Co-op with Blocky (bot)",
		style = "reward",
		order = 2,
		size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		textSize = LABEL_SIZE,
	})
	addIcon(practiceRoot, images.IconBot)
	local practiceDuelRoot = clayButton({
		name = "PracticeDuel",
		text = "Duel with Blocky (bot)",
		style = "secondary",
		order = 3,
		size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		textSize = LABEL_SIZE,
	})
	addIcon(practiceDuelRoot, images.IconDuel)

	-- The people in this server: a peach panel with the "In this server (N)" pill over its top edge.
	local pill = Clay.pill({
		name = "InThisServer",
		text = "In this server",
		icon = if images.IconPeople ~= "" then images.IconPeople else nil,
		order = 1,
	})
	Clay.setPillHeight(pill, PILL_HEIGHT)
	Clay.pillLabel(pill).TextSize = math.round(15 * TEXT_SCALE * 1.5) -- the pill's own size, scaled up twice
	pill.ZIndex = 2
	pill.BackgroundColor3 = colors.ScoreCard
	local pillEdge = pill:FindFirstChildOfClass("UIStroke") :: UIStroke
	pillEdge.Color = colors.ScoreCardEdge
	pillEdge.Thickness = 2
	local empty = create("Frame", {
		Name = "Empty",
		LayoutOrder = 1000, -- after every row
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
	}, {
		list(Enum.FillDirection.Vertical, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
		create("ImageLabel", {
			Name = "Mascot",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(88, 88),
			BackgroundTransparency = 1,
			Image = images.MascotHappy,
		}),
		text("Message", "No one else is here yet.", fonts.Title, 27, colors.Text, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 36),
		}),
	})
	local people = create("Frame", {
		Name = "People",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.ScoreCard,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.ScoreCardEdge, Thickness = 2 }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, PILL_HEIGHT / 2 + 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
		list(Enum.FillDirection.Vertical, 10),
		empty,
	})
	-- The negative gap pulls the panel up under the lower half of the pill.
	local server = column("Server", 1, UDim2.fromScale(1, 0), {
		list(Enum.FillDirection.Vertical, -PILL_HEIGHT / 2, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		pill,
		people,
	})

	local friendsRoot = clayButton({
		name = "InviteFriends",
		text = "Invite friends",
		style = "secondary",
		order = 2,
		size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		textSize = LABEL_SIZE,
	})
	Clay.setColors(friendsRoot, {
		face = colors.FriendsButton,
		lip = colors.FriendsButtonShadow,
		text = colors.Text,
		outline = colors.Outline,
	})
	addIcon(friendsRoot, images.IconTicket)
	ticket(friendsRoot)
	friendsRoot.Visible = false

	-- render() lays the two columns side by side or one over the other, and moves the bot buttons between them.
	local columns = list(Enum.FillDirection.Horizontal, COLUMN_GAP)
	local leftColumn = column("Left", 1, UDim2.fromScale(1, 0), {
		list(Enum.FillDirection.Vertical, 14),
		hero,
		practiceRoot,
		practiceDuelRoot,
	})
	local rightColumn = column("Right", 2, UDim2.fromScale(1, 0), {
		list(Enum.FillDirection.Vertical, 14),
		server,
		friendsRoot,
	})

	local content = create("ScrollingFrame", {
		Name = "Content",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = colors.TextMuted,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = true, -- the gamepad's stick scrolls it once selected
	}, {
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		columns,
		-- The right side clears the scroll bar; the rest keeps the outlines of what fills the width from being cut.
		create("UIPadding", {
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
			PaddingLeft = UDim.new(0, 3),
			PaddingRight = UDim.new(0, 10),
		}),
		leftColumn,
		rightColumn,
	})

	local closeButton = Clay.iconButton({ name = "Close", image = images.Close })
	closeButton.Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE)
	closeButton.ZIndex = 5

	local pop = create("UIScale", { Name = "Pop" })
	local cardLimit = create("UISizeConstraint", { MaxSize = Vector2.new(NARROW_MAX, math.huge) })
	local card = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.94, 0, 1, -CARD_MARGIN), -- fitCard() shrinks it to what it holds
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		pop,
		cardLimit,
		create("Frame", {
			Name = "Body",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			create("UIPadding", {
				PaddingTop = UDim.new(0, BODY_PADDING),
				PaddingBottom = UDim.new(0, BODY_PADDING),
				PaddingLeft = UDim.new(0, 18),
				PaddingRight = UDim.new(0, 18),
			}),
			list(Enum.FillDirection.Vertical, BODY_GAP),
			header,
			content,
		}),
		closeButton, -- on top of the body, outside its layout
	})
	local gui = create("ScreenGui", {
		Name = "Coop",
		DisplayOrder = 13,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { card })

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		card = card,
		cardLimit = cardLimit,
		content = content,
		columns = columns,
		leftColumn = leftColumn,
		rightColumn = rightColumn,
		art = art,
		notice = notice,
		list = people,
		count = Clay.pillLabel(pill),
		rows = {},
		roomText = roomText,
		note = note,
		status = status,
		empty = empty,
		friendsButton = friendsRoot,
		leaveButton = leaveRoot,
		helpButton = helpButton,
		practiceButton = practiceRoot,
		practiceDuelButton = practiceDuelRoot,
		closeButton = closeButton,
		pop = pop,
		wide = false,
		narrow = false,
		state = {
			people = {},
			inRoom = false,
			partnerName = nil,
			partnerLeft = false,
			invitingUserId = nil,
			myBusy = nil,
			status = nil,
			canInviteFriends = false,
			canDuel = false,
		},
		callbacks = callbacks,
		keyConnection = nil,
		connections = {},
	}, CoopView)

	table.insert(self.connections, closeButton.Activated:Connect(callbacks.onClose))
	table.insert(self.connections, helpButton.Activated:Connect(callbacks.onTutorial))
	table.insert(self.connections, Clay.face(leaveRoot).Activated:Connect(callbacks.onLeave))
	table.insert(self.connections, Clay.face(friendsRoot).Activated:Connect(callbacks.onInviteFriends))
	table.insert(self.connections, Clay.face(practiceRoot).Activated:Connect(callbacks.onPractice))
	table.insert(self.connections, Clay.face(practiceDuelRoot).Activated:Connect(callbacks.onPracticeDuel))
	-- The card follows what it holds, and the screen it has to fit on. Fitting resizes the card, which these signals
	-- report again: deferred, once per frame at most, it settles instead of running inside its own signal.
	local fitQueued = false
	local function queueFit()
		if not fitQueued then
			fitQueued = true
			task.defer(function()
				fitQueued = false
				self:fitCard()
			end)
		end
	end
	table.insert(self.connections, columns:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(queueFit))
	table.insert(
		self.connections,
		-- One column or two, rows stacked or not, and the picture's height follow the screen (render fits the card).
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:render()
		end)
	)
	-- The list's window is only known once the card is laid out; measuring it settles the card in one more step.
	table.insert(self.connections, content:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(queueFit))

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	self:render()
	return self
end

-- Whether the screen gets two columns, and whether the rows' buttons go under the names (a narrow single column).
function CoopView.shape(self: CoopView): (boolean, boolean)
	local size = self.gui.AbsoluteSize
	local wide = size.X >= WIDE_SCREEN and size.X > size.Y
	-- The widths before the opening pop.
	local inner = math.min(size.X * 0.94, if wide then WIDE_MAX else NARROW_MAX) - CARD_SIDES
	local row = (if wide then inner * (1 - LEFT_SHARE) - COLUMN_GAP / 2 else inner) - ROW_SIDES
	return wide, row < ROW_MIN_WIDTH
end

-- Makes the card as tall as the header and what is under it, but never taller than the screen. Once the card is laid
-- out, the part of it that isn't the list is measured rather than added up, so the list gets exactly the room its
-- content needs: a few pixels short would clip the last button's lip and show a scroll bar for nothing.
function CoopView.fitCard(self: CoopView)
	local scale = self.pop.Scale -- the opening pop scales every absolute size alike
	local window = self.content.AbsoluteWindowSize.Y
	local chrome = HEADER_HEIGHT + BODY_GAP + 2 * BODY_PADDING
	if window > 0 and scale > 0 then
		chrome = (self.card.AbsoluteSize.Y - window) / scale
	end
	local padding = 6 -- the content's top and bottom padding
	local wanted = chrome + padding + self.columns.AbsoluteContentSize.Y / math.max(scale, 0.01)
	local room = self.gui.AbsoluteSize.Y - CARD_MARGIN
	if room <= 0 then
		return -- not laid out yet
	end
	local height = math.ceil(math.min(wanted, room))
	if math.abs(self.card.AbsoluteSize.Y / math.max(scale, 0.01) - height) >= 1 then
		self.card.Size = UDim2.new(0.94, 0, 0, height)
	end
end

-- A row for each person, made when first needed and reused afterwards.
local function rowAt(self: CoopView, index: number): Row
	local row = self.rows[index]
	if not row then
		row = newRow(index)
		row.frame.Parent = self.list
		table.insert(
			self.connections,
			row.face.Activated:Connect(function()
				if row.action == "invite" then
					self.callbacks.onInvite(row.userId)
				elseif row.action == "cancel" then
					self.callbacks.onCancel()
				end
			end)
		)
		table.insert(
			self.connections,
			row.duelFace.Activated:Connect(function()
				if row.action == "invite" then
					self.callbacks.onDuel(row.userId)
				end
			end)
		)
		self.rows[index] = row
	end
	return row
end

-- What a person's button says and whether it can be pressed, given who the player is already inviting. A button
-- that can't be pressed is pale, whatever the reason.
local function setAction(row: Row, person: Person, state: State, narrow: boolean)
	-- Duel shows beside Invite only while the person can be invited; any other state is one button.
	local free = person.busy == nil and state.invitingUserId ~= person.userId
	local pair = state.canDuel and free
	row.duelButton.Visible = pair
	-- On a narrow card the pair takes a line of its own under the name, each button half of it.
	local stacked = pair and narrow
	local half = UDim2.new(0.5, -5, 0, BUTTON_HEIGHT)
	row.frame.Size = UDim2.new(1, 0, 0, if stacked then STACKED_ROW_HEIGHT else ROW_HEIGHT)
	row.layout.FillDirection = if stacked then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
	row.layout.Padding = UDim.new(0, if stacked then 6 else 10)
	row.whoFlex.FlexMode = if stacked then Enum.UIFlexMode.None else Enum.UIFlexMode.Fill
	row.who.Size = if stacked then UDim2.new(1, 0, 0, WHO_HEIGHT) else UDim2.fromScale(0, 1)
	row.buttons.AutomaticSize = if stacked then Enum.AutomaticSize.None else Enum.AutomaticSize.X
	row.buttons.Size = if stacked then UDim2.new(1, 0, 0, BUTTON_HEIGHT) else UDim2.fromOffset(0, BUTTON_HEIGHT)
	row.duelButton.Size = if stacked then half else UDim2.fromOffset(PAIR_BUTTON_WIDTH, BUTTON_HEIGHT)
	row.button.Size = if stacked
		then half
		else UDim2.fromOffset(if pair then PAIR_BUTTON_WIDTH else BUTTON_WIDTH, BUTTON_HEIGHT)
	if pair then
		Clay.setEnabled(row.duelButton, not (state.inRoom or state.myBusy ~= nil or state.invitingUserId ~= nil))
	end
	if state.invitingUserId == person.userId then
		row.action = "cancel"
		row.face.Text = "Cancel"
		Clay.setStyle(row.button, "secondary")
		Clay.setEnabled(row.button, true)
	else
		Clay.setStyle(row.button, "primary")
		if person.busy ~= nil then
			row.action = nil
			row.face.Text = BUSY_TEXT[person.busy] or "Busy"
			Clay.setEnabled(row.button, false)
		elseif state.inRoom or state.myBusy ~= nil or state.invitingUserId ~= nil then
			row.action = nil -- the player can't invite anyone right now
			row.face.Text = "Invite"
			Clay.setEnabled(row.button, false)
		else
			row.action = "invite"
			row.face.Text = "Invite"
			Clay.setEnabled(row.button, true)
		end
	end
	showIcon(row.button, row.face.Text == "Invite") -- the envelope goes with Invite only
end

-- Draws the whole screen from the last state.
function CoopView.render(self: CoopView)
	local state = self.state

	-- Two columns side by side, or one column: the picture, the people, then the bot buttons.
	local wide, narrow = self:shape()
	self.wide, self.narrow = wide, narrow
	local half = UDim2.new(LEFT_SHARE, -COLUMN_GAP / 2, 0, 0)
	self.columns.FillDirection = if wide then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	self.leftColumn.Size = if wide then half else UDim2.fromScale(1, 0)
	self.rightColumn.Size = if wide then UDim2.new(1 - LEFT_SHARE, -COLUMN_GAP / 2, 0, 0) else UDim2.fromScale(1, 0)
	local bots = if wide then self.leftColumn else self.rightColumn
	self.practiceButton.Parent = bots
	self.practiceDuelButton.Parent = bots
	self.practiceButton.LayoutOrder = if wide then 2 else 3
	self.practiceDuelButton.LayoutOrder = if wide then 3 else 4
	-- The left column's width: the card's, less its padding and the list's scroll bar room, shared with the right.
	local inner = math.min(self.gui.AbsoluteSize.X * 0.94, WIDE_MAX) - CARD_SIDES
	local artHeight = if wide then math.floor((inner * LEFT_SHARE - COLUMN_GAP / 2) / ART_ASPECT) else ART_HEIGHT_NARROW
	self.art.Size = UDim2.new(1, 0, 0, artHeight)
	self.notice.Size = UDim2.new(1, 0, 0, artHeight) -- at least as tall as the picture, so nothing under it jumps
	self.cardLimit.MaxSize = Vector2.new(if wide then WIDE_MAX else NARROW_MAX, math.huge)
	-- The X sits on the card's corner when there is room around the card, inside it otherwise.
	self.closeButton.AnchorPoint = if wide then Vector2.new(0.5, 0.5) else Vector2.new(1, 0)
	self.closeButton.Position = if wide then UDim2.new(1, -6, 0, 6) else UDim2.new(1, -10, 0, 10)

	self.roomText.Text = if not state.inRoom
		then ""
		elseif state.partnerLeft then "Your partner left the room."
		else `In a room with {state.partnerName or "your partner"}.`
	self.roomText.Visible = state.inRoom
	self.leaveButton.Visible = state.inRoom

	self.note.Text = if state.inRoom
		then ""
		elseif state.myBusy == "tutorial" then "Finish the tutorial to play Co-op."
		elseif state.myBusy == "loading" then "Loading your data…"
		else ""
	self.note.Visible = self.note.Text ~= ""

	-- While an invitation is out, the line says who it waits for; afterwards, how the last one ended.
	local waitingFor: string? = nil
	for _, person in state.people do
		if person.userId == state.invitingUserId then
			waitingFor = person.name
		end
	end
	self.status.Text = if waitingFor then `Waiting for {waitingFor} to answer…` else state.status or ""
	self.status.Visible = self.status.Text ~= ""

	local busy = state.inRoom or self.note.Visible or self.status.Visible
	self.notice.Visible = busy
	self.art.Visible = not busy

	self.count.Text = `In this server ({#state.people})`
	for index, person in state.people do
		local row = rowAt(self, index)
		if row.userId ~= person.userId then
			row.avatar.Image = `rbxthumb://type=AvatarHeadShot&id={person.userId}&w=150&h=150`
		end
		row.userId = person.userId
		row.name.Text = person.name
		row.level.Text = if person.level then `Lv {person.level}` else ""
		row.frame.Visible = true
		setAction(row, person, state, narrow)
	end
	for index = #state.people + 1, #self.rows do
		self.rows[index].frame.Visible = false
		self.rows[index].action = nil
	end
	self.empty.Visible = #state.people == 0

	self.friendsButton.Visible = state.canInviteFriends
	local free = not state.inRoom and state.myBusy == nil
	self.helpButton.Interactable = free
	self.helpButton.Selectable = free
	local helpIcon = self.helpButton:FindFirstChild("Icon") :: TextLabel
	helpIcon.TextTransparency = if free then 0 else 0.6
	Clay.setEnabled(self.practiceButton, free and state.invitingUserId == nil)
	self.practiceDuelButton.Visible = state.canDuel
	Clay.setEnabled(self.practiceDuelButton, free and state.invitingUserId == nil)
	self:fitCard()
end

function CoopView.setState(self: CoopView, state: State)
	self.state = state
	self:render()
end

function CoopView.open(self: CoopView)
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	self:render()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		for _, row in self.rows do
			if row.frame.Visible and row.action ~= nil then
				GuiService.SelectedObject = row.face
				break
			end
		end
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self.callbacks.onClose()
			end
		end)
	end
end

function CoopView.close(self: CoopView)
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

function CoopView.isOpen(self: CoopView): boolean
	return self.gui.Enabled
end

-- For the Studio debug bridge: the notes, the room and each person with what their button says.
function CoopView.describe(self: CoopView): string
	local room = if self.roomText.Visible then `"{self.roomText.Text}"` else "none"
	local lines = {
		`status="{self.status.Text}" note="{self.note.Text}" room={room} friendsButton={self.friendsButton.Visible} empty={self.empty.Visible} wide={self.wide} card={self.card.AbsoluteSize.X // 1}x{self.card.AbsoluteSize.Y // 1}`,
	}
	for _, row in self.rows do
		if row.frame.Visible then
			table.insert(
				lines,
				`{row.name.Text} {row.level.Text} [{row.face.Text}{if row.action then "" else " (disabled)"}] id={row.userId}`
			)
		end
	end
	return table.concat(lines, "\n")
end

return CoopView
