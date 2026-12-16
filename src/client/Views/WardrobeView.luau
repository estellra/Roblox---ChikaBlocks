--!strict
-- The wardrobe over the menu, after its landscape mockups: "Cosmetic" over a row of colored folder tabs (Blocks,
-- Wallpaper, Board, Combo FX, SFX) and a cream card. Blocks shows the chosen skin big on a little board, with its name
-- and a Use button, beside a grid of small stitched cards to choose from; the other tabs show their default and the
-- ARG's secret item side by side, each with a picture and its own button. Secret items show only once owned, on a
-- moonlit card with "★ A gift from River?", and flash softly when worn (MOCKUP_CH05 B7).
-- The window is drawn at the mockup's size (half its pixels) and scaled to the screen; a screen held upright stacks
-- what sits side by side. It only draws what CosmeticController hands it; Use calls `onEquip(slot, id)`.
-- Closing works by the X button, Escape or Backspace, and the gamepad B button; L1 and R1 change tabs.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Audio = require("../Util/Audio")
local Block = require("./Block")
local Clay = require("./Clay")
local ComboPopup = require("./ComboPopup")
local Theme = require("./Theme")
local create = require("./Create")

local TITLE = "Cosmetic"
local USE = "Use"
local IN_USE = "✓ In use"
local EQUIPPED = "✓ Equipped"
local GIFT = "★ A gift from River?"
local GIFT_EQUIPPED = "★ Equipped"
local DEFAULT_DESCRIPTION = "Default"
local HINT = "Tap ▶ to preview"
local SAMPLE_CUES = { "place", "clear", "combo" } -- what a sound pack's ▶ plays, one after another
local CUE_NAMES: { [string]: string } = { place = "Place", clear = "Clear", combo = "Combo" }
local CUE_GAP = 0.85 -- seconds from one to the next
local FX_CHEER = "Combo x3!" -- what the Combo FX cards' cheer says
local FX_EVERY = 2.4 -- seconds between two plays of the Combo FX cards' effect

-- Sizes in design pixels: the mockup (2000×1125) at half size. The window is the card's width, from the title's top.
local WIDE_W, WIDE_H = 700, 490
local NARROW_W = 440 -- a screen held upright: the window is this wide and as tall as the screen
local SCREEN_W, SCREEN_H = 1000, 562 -- the mockup's screen, to scale the window like it on any screen
local WIDE_SCREEN = 640 -- a screen held sideways at least this wide gets things side by side
local TITLE_H = 64
local TAB_W, TAB_GAP, TAB_LEFT = 114, 9, 48
local TAB_SHOWN, TAB_SHOWN_ACTIVE, TAB_TUCK = 30, 36, 14 -- above the card; under its top edge
local CARD_TOP = TITLE_H + 8 + TAB_SHOWN
local CLOSE_SIZE = 40
local BLOCK_CARD_H = 156 -- two rows fit the card without scrolling
local SFX_CARD_H = 114 -- a sound pack's card: two of them, the heading and the footer fill the card
local PREVIEW_W = 296
local OPEN_START_SCALE = 0.94 -- the window grows from this as the screen opens
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
local TAB_KEYS: { [Enum.KeyCode]: number } = { [Enum.KeyCode.ButtonL1] = -1, [Enum.KeyCode.ButtonR1] = 1 }

local INK = Theme.Colors.Outline
local MUTED = Theme.Colors.TextMuted
local CREAM = Color3.fromHex("#fdf6e9") -- the big card
local RIM = Color3.fromHex("#eadcc4") -- its inner line
local CARD = Color3.fromHex("#fffaf2") -- an item's card
local DASH = Color3.fromHex("#d3c2a6") -- the stitching
local PICTURE_LINE = Color3.fromHex("#dccab0")
local BEIGE = Color3.fromHex("#eee2cf") -- around a board preview's grid
local GRID = Color3.fromHex("#fbf6ec")
local GRID_LINE = Color3.fromHex("#e5d9c6")
local PINK_CARD = Color3.fromHex("#fde5ec") -- the block card being previewed
local PINK_LINE = Color3.fromHex("#f494b2")
local PINK_DASH = Color3.fromHex("#f5a9c0")
local MOON_TOP = Color3.fromHex("#f8f4fe") -- a secret card's moonlight, top to bottom
local MOON_BOTTOM = Color3.fromHex("#ebe3f8")
local MOON_LINE = Color3.fromHex("#bcaee6")
local MOON_DASH = Color3.fromHex("#cbbff0")
local MOON_INK = Color3.fromHex("#6e6491")
local MOON_BADGE = Color3.fromHex("#8a74d6")
local MOON_SPARK = Color3.fromHex("#b9a8ec")
local NIGHT_TOP = Color3.fromHex("#2b2a63") -- the stand-in pictures of the night items
local NIGHT_BOTTOM = Color3.fromHex("#6a5296")
local GOLD = Color3.fromHex("#ffd36e")
local EQUIPPED_FILL = Color3.fromHex("#d5f3de")
local EQUIPPED_TEXT = Color3.fromHex("#3e8d5a")
local GREEN: Clay.CustomColors = { -- "In use"
	face = Color3.fromHex("#b7ebc9"),
	lip = Color3.fromHex("#84c99f"),
	text = INK,
	outline = INK,
}
local LILAC: Clay.CustomColors = { -- a secret item's "Use"
	face = Color3.fromHex("#e9c3ef"),
	lip = Color3.fromHex("#c79ad6"),
	text = INK,
	outline = INK,
}
local TAB_COLORS: { [string]: Color3 } = {
	BlockSkin = Color3.fromHex("#ffc8d6"),
	Wallpaper = Color3.fromHex("#bfe2fb"),
	BoardTheme = Color3.fromHex("#fde3a1"),
	ComboFx = Color3.fromHex("#c6edd4"),
	Sfx = Color3.fromHex("#dcd0f7"),
}
-- The big preview's blocks, as in the mockup: column, row (of 6×6) and piece color.
local PATTERN = {
	{ 2, 1, 1 },
	{ 3, 1, 5 },
	{ 1, 2, 1 },
	{ 2, 2, 5 },
	{ 4, 2, 5 },
	{ 1, 3, 8 },
	{ 2, 3, 5 },
	{ 3, 3, 1 },
	{ 4, 3, 8 },
	{ 2, 4, 1 },
	{ 3, 4, 5 },
	{ 4, 4, 8 },
}
local CARD_COLORS = { 1, 5, 8 } -- the three blocks a small card shows
-- Washi tape on these cards' corners (0 top left, 1 bottom right), as in the mockups.
local TAPE: { [string]: number } = { classic = 0, gem = 1, sky = 0, classicSfx = 0 }
-- Block pieces floating on the sky around the window (design pixels from its top left), as in the mockups.
local DECOR_CELL = 24
local DECOR = {
	{ cells = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 1, 1 } }, color = 2, at = Vector2.new(-55, 172), turn = -18 },
	{ cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 }, { 2, 2 } }, color = 1, at = Vector2.new(-72, 325), turn = 32 },
	{ cells = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } }, color = 5, at = Vector2.new(782, 185), turn = 24 },
	{ cells = { { 1, 0 }, { 1, 1 }, { 1, 2 }, { 0, 2 } }, color = 6, at = Vector2.new(765, 407), turn = -35 },
}

-- What changes on a sound pack's card while its sample plays.
type Listen = {
	face: TextButton,
	lip: Frame,
	pause: Frame,
	wave: Frame,
	bars: { Frame },
	cues: { [string]: TextLabel },
	track: Frame,
	fill: Frame,
	glow: Frame,
}

type Card = {
	item: Cosmetics.Item,
	frame: GuiObject, -- a block card is itself the button that previews it
	button: Frame?, -- Use, on the other tabs' cards
	built: boolean, -- a block card's blocks, made on first sight so a skin's atlas is fetched only once someone looks
	tag: TextLabel?,
	equipped: TextLabel?,
	selectedParts: { GuiObject }, -- a block card's pink glow and sparkles
	stitch: Frame?,
	picture: ImageLabel?, -- the keepsake picture of Moonlit Keepsake and River's Sketchbook
	fx: ComboPopup.ComboPopup?, -- a Combo FX card's effect, played over its picture
	listen: Listen?, -- a sound pack's ▶ and what lights up as its sample plays
}

type Preview = { blocks: { Frame }, name: TextLabel, description: TextLabel, button: Frame }

local WardrobeView = {}
WardrobeView.__index = WardrobeView

export type WardrobeView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		window: Frame,
		fit: UIScale,
		pop: UIScale,
		decor: Frame,
		tabStrip: Frame,
		card: Frame,
		closeButton: TextButton,
		tabs: { [string]: TextButton }, -- slot id -> tab
		pages: { [string]: Frame }, -- slot id -> what its tab shows
		dividers: { [string]: Frame },
		previewPane: Frame,
		grid: ScrollingFrame,
		preview: Preview,
		cards: { Card },
		slot: Cosmetics.Slot, -- the tab shown
		selected: string, -- the block skin in the big preview
		wardrobe: Cosmetics.Wardrobe,
		pictures: { wallpaper: string, board: string },
		wide: boolean,
		onClose: () -> (),
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
		fxThread: thread?, -- plays the Combo FX cards' effects while their tab shows
		listening: { card: Card, threads: { thread }, tween: Tween }?, -- the sound pack whose sample plays
		sfxCount: TextLabel, -- the SFX tab's footer
	},
	WardrobeView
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

local function corner(radius: number): UICorner
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color: Color3, thickness: number, transparency: number?): UIStroke
	return create("UIStroke", { Color = color, Thickness = thickness, Transparency = transparency or 0 })
end

-- The gold star; white on buttons and lilac on the moonlit cards (`color`) are the plain sparkle, tinted.
local function sparkle(at: UDim2, size: number, color: Color3, props: { [string]: any }?): ImageLabel
	local tinted = color == Color3.new(1, 1, 1) or color == MOON_SPARK
	local label = create("ImageLabel", {
		Name = "Sparkle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Image = if tinted then Theme.Images.SparkleWhite else Theme.Images.CosmeticSparkle,
		ImageColor3 = if tinted then color else Color3.new(1, 1, 1),
		ZIndex = 4,
	})
	for key, prop in props or {} do
		(label :: any)[key] = prop
	end
	return label
end

-- A clipped strip of short dashes, enough to cover `length` pixels.
local DASH_LEN, DASH_GAP = 7, 5
local function dashStrip(length: number, vertical: boolean, color: Color3): Frame
	local strip = create("Frame", { Name = "Dashes", BackgroundTransparency = 1, ClipsDescendants = true }, {
		create("UIListLayout", {
			FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, DASH_GAP),
		}),
	})
	for _ = 1, math.ceil(length / (DASH_LEN + DASH_GAP)) do
		create("Frame", {
			Size = if vertical then UDim2.new(1, 0, 0, DASH_LEN) else UDim2.new(0, DASH_LEN, 1, 0),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = strip,
		})
	end
	return strip
end

-- The stitching just inside a card: dashed sides joined by rounded corners, `inset` from its edges. `long` is the
-- longest side it may have to cover.
local STITCH_RADIUS = 10
local function stitch(parent: GuiObject, color: Color3, inset: number, long: number): Frame
	local holder = create("Frame", { Name = "Stitch", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local reach = inset + STITCH_RADIUS
	for _, side in { 0, 1 } do
		local edge = if side == 0 then inset else -inset - 2
		local across = dashStrip(long, false, color)
		across.Position = UDim2.new(0, reach, side, edge)
		across.Size = UDim2.new(1, -2 * reach, 0, 2)
		across.Parent = holder
		local down = dashStrip(long, true, color)
		down.Position = UDim2.new(side, edge, 0, reach)
		down.Size = UDim2.new(0, 2, 1, -2 * reach)
		down.Parent = holder
	end
	for _, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		-- A quarter of a ring, clipped from a whole one.
		create("Frame", {
			Name = "Corner",
			AnchorPoint = at,
			Position = UDim2.new(
				at.X,
				if at.X == 0 then inset - 1 else -inset + 1,
				at.Y,
				if at.Y == 0 then inset - 1 else -inset + 1
			),
			Size = UDim2.fromOffset(STITCH_RADIUS + 1, STITCH_RADIUS + 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Parent = holder,
		}, {
			create("Frame", {
				Position = UDim2.fromOffset(-at.X * (STITCH_RADIUS + 1), -at.Y * (STITCH_RADIUS + 1)),
				Size = UDim2.fromOffset(2 * STITCH_RADIUS + 2, 2 * STITCH_RADIUS + 2),
				BackgroundTransparency = 1,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke", {
					Color = color,
					Thickness = 2,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
			}),
		})
	end
	holder.Parent = parent
	return holder
end

-- A strip of washi tape across a card's corner.
local function tape(parent: GuiObject, which: number, length: number)
	create("ImageLabel", {
		Name = "Tape",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if which == 0 then UDim2.fromOffset(12, 10) else UDim2.new(1, -12, 1, -10),
		Size = UDim2.fromOffset(length, math.round(length / 4.2)),
		Rotation = -38,
		BackgroundTransparency = 1,
		Image = Theme.Images.CosmeticTape,
		ZIndex = 6,
		Parent = parent,
	})
end

-- A little paper scrap tucked on a secret card's edge.
local function note(parent: GuiObject, at: UDim2, turn: number)
	create("ImageLabel", {
		Name = "Note",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(32, 30),
		Rotation = turn,
		BackgroundTransparency = 1,
		Image = Theme.Images.CosmeticNote,
		ZIndex = 6,
		Parent = parent,
	})
end

-- Cream paper ruled in `cols` × `rows` squares.
local function gridPaper(cols: number, rows: number): Frame
	local paper = create("Frame", { Name = "Grid", BackgroundColor3 = GRID, BorderSizePixel = 0 }, {
		stroke(GRID_LINE, 1),
	})
	for i = 1, cols - 1 do
		create("Frame", {
			Position = UDim2.fromScale(i / cols, 0),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = GRID_LINE,
			BorderSizePixel = 0,
			Parent = paper,
		})
	end
	for i = 1, rows - 1 do
		create("Frame", {
			Position = UDim2.fromScale(0, i / rows),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = GRID_LINE,
			BorderSizePixel = 0,
			Parent = paper,
		})
	end
	return paper
end

-- A little board: a square 6×6 grid on beige. Returns the beige and the grid.
local function littleBoard(): (Frame, Frame)
	local grid = gridPaper(6, 6)
	grid.AnchorPoint = Vector2.new(0.5, 0.5)
	grid.Position = UDim2.fromScale(0.5, 0.5)
	grid.Size = UDim2.new(1, -16, 1, -16)
	create("UIAspectRatioConstraint", { AspectRatio = 1, Parent = grid })
	local beige = create("Frame", {
		Name = "Board",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BEIGE,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, { corner(12), grid })
	return beige, grid
end

local function nightGradient(): UIGradient
	return create("UIGradient", { Color = ColorSequence.new(NIGHT_TOP, NIGHT_BOTTOM), Rotation = 90 })
end

local function moonGradient(): UIGradient
	return create("UIGradient", { Color = ColorSequence.new(MOON_TOP, MOON_BOTTOM), Rotation = 90 })
end

-- Moonlit Keepsake's picture until its image comes: a night sky with a few stars.
local function nightSky(frame: Frame)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	nightGradient().Parent = frame
	for i, at in { { 0.15, 0.3 }, { 0.35, 0.7 }, { 0.55, 0.25 }, { 0.7, 0.6 }, { 0.88, 0.3 }, { 0.25, 0.5 } } do
		sparkle(UDim2.fromScale(at[1], at[2]), if i % 2 == 0 then 12 else 18, GOLD).Parent = frame
	end
end

-- A card's picture. Moonlit Keepsake and River's Sketchbook get their image from setPictures (it comes after the
-- ending); a Combo FX card's is a bit of board, for its effect to play over (see fxStage).
local function picture(item: Cosmetics.Item): (Frame, ImageLabel?)
	local secret = item.source == "secret"
	local frame = create("Frame", {
		Name = "Picture",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = GRID,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, {
		corner(12),
		stroke(if secret then MOON_LINE else PICTURE_LINE, 2),
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
	})
	local image: ImageLabel? = nil
	if item.id == "sky" then
		Clay.sky("Sky").Parent = frame
	elseif item.id == "cream" then
		local beige, grid = littleBoard()
		grid.Size = UDim2.fromScale(1, 1)
		beige.Parent = frame
	elseif item.slot == "ComboFx" then
		local paper = gridPaper(10, 6)
		paper.Size = UDim2.fromScale(1, 1)
		paper.Parent = frame
	elseif item.id == "moonlit" or item.id == "sketchbook" then
		if item.id == "moonlit" then
			nightSky(frame)
		else
			frame.BackgroundColor3 = Color3.fromHex("#efe9fb")
		end
		image = create("ImageLabel", {
			Name = "Image",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScaleType = if item.id == "moonlit" then Enum.ScaleType.Crop else Enum.ScaleType.Fit,
			ZIndex = 5,
			Parent = frame,
		})
	end
	return frame, image
end

-- The real combo cheer over a Combo FX card's picture: the bubble in its top part, the sparkles over all of it.
local function fxStage(frame: Frame): ComboPopup.ComboPopup
	local strip = create("Frame", {
		Name = "CheerStrip",
		Size = UDim2.fromScale(1, 0.42),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = frame,
	})
	return ComboPopup.new(frame, strip)
end

-- Little white sparkles in the corners of a big button's face, as in the mockups.
local function buttonSparkles(button: Frame)
	local face = Clay.face(button)
	for _, spec in { { 0, 16, 0.32, 12 }, { 0, 27, 0.18, 7 }, { 1, -18, 0.68, 12 }, { 1, -30, 0.84, 7 } } do
		sparkle(UDim2.new(spec[1], spec[2], spec[3], 0), spec[4], Color3.new(1, 1, 1), {
			ImageTransparency = 0.15,
			ZIndex = face.ZIndex + 1,
			Parent = face,
		})
	end
end

local function useButton(order: number): Frame
	local button = Clay.button({
		name = "Use",
		text = USE,
		style = "primary",
		order = order,
		size = UDim2.new(1, 0, 0, 46),
		textSize = 24,
	})
	buttonSparkles(button)
	return button
end

-- "★ A gift from River?", on a secret item's card.
local function giftPill(size: number): TextLabel
	return text("Gift", GIFT, Theme.Fonts.Label, size, Color3.fromHex("#fbfaff"), {
		Size = UDim2.fromOffset(0, size + 10),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = MOON_BADGE,
		BackgroundTransparency = 0,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 7,
	})
end

local function pillShape(label: GuiObject, padding: number)
	create("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = label })
	create("UIPadding", { PaddingLeft = UDim.new(0, padding), PaddingRight = UDim.new(0, padding), Parent = label })
end

-- A small card on the Blocks tab: three blocks of the skin, its name and tag (or "✓ Equipped").
local function blockCard(item: Cosmetics.Item, order: number): Card
	local secret = item.source == "secret"
	local frame = create("TextButton", {
		Name = item.id,
		LayoutOrder = order,
		BackgroundColor3 = CARD,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
	}, {
		corner(14),
		stroke(INK, 2),
		text("ItemName", item.name, Theme.Fonts.Title, 19, INK, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 106),
			Size = UDim2.new(1, -20, 0, 24),
			TextScaled = true, -- "Memory Blocks" shrinks to fit
			ZIndex = 3,
		}, { create("UITextSizeConstraint", { MinTextSize = 11, MaxTextSize = 19 }) }),
	})
	local tag = text("Tag", item.tag or DEFAULT_DESCRIPTION, Theme.Fonts.Body, 13, if secret then MOON_INK else MUTED, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 129),
		Size = UDim2.new(1, -20, 0, 18),
		ZIndex = 3,
		Parent = frame,
	})
	local equipped = text("Equipped", EQUIPPED, Theme.Fonts.Label, 12, EQUIPPED_TEXT, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 130),
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = EQUIPPED_FILL,
		BackgroundTransparency = 0,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 3,
		Visible = false,
		Parent = frame,
	})
	pillShape(equipped, 9)
	local glow = create("Frame", { -- soft pink around the card being previewed
		Name = "Glow",
		Position = UDim2.fromOffset(-3, -3),
		Size = UDim2.new(1, 6, 1, 6),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = frame,
	}, { corner(17), stroke(PINK_LINE, 5, 0.6) })
	local selectedParts: { GuiObject } = {
		glow,
		sparkle(UDim2.fromOffset(122, 36), 14, PINK_LINE, { Visible = false, Parent = frame }),
		sparkle(UDim2.fromOffset(17, 78), 12, PINK_LINE, { Visible = false, Parent = frame }),
	}
	if secret then
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		moonGradient().Parent = frame
		local gift = giftPill(10)
		gift.AnchorPoint = Vector2.new(0.5, 0)
		gift.Position = UDim2.new(0.5, 0, 0, 8)
		pillShape(gift, 6)
		gift.Parent = frame
	end
	if TAPE[item.id] then
		tape(frame, TAPE[item.id], 44)
	end
	return {
		item = item,
		frame = frame,
		button = nil,
		built = false,
		tag = tag,
		equipped = equipped,
		selectedParts = selectedParts,
		stitch = stitch(frame, if secret then MOON_DASH else DASH, 6, BLOCK_CARD_H),
		picture = nil,
		fx = nil,
		listen = nil,
	}
end

-- Three blocks of the skin side by side, on a block card.
local function cardBlocks(card: Card)
	card.built = true
	local row = create("Frame", {
		Name = "Blocks",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, if card.item.source == "secret" then 58 else 55),
		Size = UDim2.fromOffset(100, 30),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 5),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for order, color in CARD_COLORS do
		local block = create("Frame", {
			Name = "Block",
			LayoutOrder = order,
			Size = UDim2.fromOffset(30, 30),
			BorderSizePixel = 0,
			ZIndex = 3,
		}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
		Block.decorate(block)
		Block.paint(block, color, card.item.id)
		block.Parent = row
	end
	row.Parent = card.frame
end

-- The ▶ on a sound pack's card, a round button on a lip: plays a short sample of the pack; ❚❚ (stop) while it plays.
local function listenButton(): (Frame, TextButton, Frame)
	local face = create("TextButton", {
		Name = "Face",
		Size = UDim2.fromOffset(44, 44),
		AutoButtonColor = false,
		FontFace = Theme.Fonts.Title,
		TextSize = 20,
		TextColor3 = INK,
		Text = "▶",
		ZIndex = 3,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = INK, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	local pause = create("Frame", {
		Name = "Pause",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 3,
		Parent = face,
	})
	for side = 0, 1 do
		create("Frame", {
			Position = UDim2.fromScale(side * 0.62, 0),
			Size = UDim2.fromScale(0.38, 1),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = pause,
		}, { corner(2) })
	end
	local root = create("Frame", {
		Name = "Listen",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(44, 48),
		BackgroundTransparency = 1,
	}, {
		create("Frame", {
			Name = "Lip",
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.fromOffset(44, 44),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = INK, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		}),
		face,
	})
	return root, face, pause
end

-- A little sound wave in a rounded box beside the ▶: soft blue bars on cream, or bright bars on a night box for River's.
local WAVE = { 0.42, 0.8, 0.5, 0.66, 0.36, 0.58, 0.44 }
local WAVE_NIGHT = { "#f6a5c0", "#ffd36e", "#9fd3f7", "#c9b6f2", "#f6a5c0", "#ffd36e", "#9fd3f7" }
local function waveBox(secret: boolean): (Frame, { Frame })
	local box = create("Frame", {
		Name = "Wave",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(64, 46),
		BackgroundColor3 = if secret then Color3.new(1, 1, 1) else Color3.fromHex("#f6ecdd"),
		BorderSizePixel = 0,
	}, {
		corner(10),
		stroke(if secret then Color3.fromHex("#5b4b8a") else PICTURE_LINE, 2),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 3),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	if secret then
		create("UIGradient", {
			Color = ColorSequence.new(Color3.fromHex("#5a4a93"), Color3.fromHex("#3a3270")),
			Rotation = 90,
			Parent = box,
		})
	end
	local bars = {}
	for index, height in WAVE do
		local bar = create("Frame", {
			Name = "Bar",
			LayoutOrder = index,
			Size = UDim2.new(0, 5, height, 0),
			BackgroundColor3 = if secret then Color3.fromHex(WAVE_NIGHT[index]) else Color3.fromHex("#8ccaf2"),
			BorderSizePixel = 0,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		if not secret then
			stroke(Color3.fromHex("#4f8fc0"), 1).Parent = bar
		end
		bar.Parent = box
		table.insert(bars, bar)
	end
	return box, bars
end

-- A small pill: "Default" beside a name, or one of the cues a pack's sample plays (Place, Clear, Combo).
local function smallPill(name: string, value: string, order: number): TextLabel
	local label = text(name, value, Theme.Fonts.Label, 13, INK, {
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		TextTruncate = Enum.TextTruncate.None,
	}, { create("UIStroke", { Color = DASH, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
	pillShape(label, 10)
	return label
end

-- How a cue's pill looks: gold with a ♪ while its sound plays.
local function styleCue(pill: TextLabel, cue: string, playing: boolean, secret: boolean)
	pill.Text = if playing then `♪ {CUE_NAMES[cue]}` else CUE_NAMES[cue]
	pill.BackgroundColor3 = if playing then GOLD elseif secret then Color3.new(1, 1, 1) else CARD
	local outline = pill:FindFirstChildOfClass("UIStroke") :: UIStroke
	outline.Color = if playing then Color3.fromHex("#e2a73c") elseif secret then MOON_DASH else DASH
end

-- How a sound pack's card looks while its sample plays, or not.
local function styleListen(listen: Listen, secret: boolean, playing: boolean)
	listen.face.BackgroundColor3 = if playing
		then GOLD
		elseif secret then Color3.fromHex("#dccdf7")
		else Color3.fromHex("#a9dbff")
	listen.lip.BackgroundColor3 = if playing
		then Color3.fromHex("#e2a73c")
		elseif secret then Color3.fromHex("#a991de")
		else Color3.fromHex("#62b2e8")
	listen.face.Text = if playing then "" else "▶"
	listen.pause.Visible = playing
	listen.glow.Visible = playing
	listen.track.Visible = playing
	listen.fill.Size = UDim2.fromScale(0, 1)
	for cue, pill in listen.cues do
		styleCue(pill, cue, false, secret)
	end
	for index, bar in listen.bars do
		bar.Size = UDim2.new(0, 5, WAVE[index], 0)
	end
end

-- A sound pack's card, a long low one: ▶ and its sound wave, its name, description and the cues it changes, then Use.
-- Playing its sample lights the card up, shows the cue playing and a bar filling as it goes.
local function sfxCard(item: Cosmetics.Item, order: number): Card
	local secret = item.source == "secret"
	local listenRoot, face, pause = listenButton()
	local wave, bars = waveBox(secret)
	local button = Clay.button({
		name = "Use",
		text = USE,
		style = "primary",
		order = 4,
		size = UDim2.fromOffset(120, 50),
		textSize = 22,
	})
	buttonSparkles(button)
	local nameRow = create("Frame", {
		Name = "NameRow",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		text("ItemName", item.name, Theme.Fonts.Title, 22, INK, {
			LayoutOrder = 1,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextTruncate = Enum.TextTruncate.None,
		}),
	})
	if not secret then
		local default = smallPill("Default", DEFAULT_DESCRIPTION, 2)
		default.BackgroundColor3 = Color3.fromHex("#fde0c4")
		default.TextColor3 = Color3.fromHex("#b8743a")
		local outline = default:FindFirstChildOfClass("UIStroke") :: UIStroke
		outline.Color = Color3.fromHex("#f3c79e")
		default.Parent = nameRow
	end
	local cues = create("Frame", {
		Name = "Cues",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	})
	local pills: { [string]: TextLabel } = {}
	for index, cue in SAMPLE_CUES do
		local pill = smallPill(cue, CUE_NAMES[cue], index)
		styleCue(pill, cue, false, secret)
		pill.Parent = cues
		pills[cue] = pill
	end
	local words = create("Frame", {
		Name = "Words",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		nameRow,
		text(
			"Description",
			item.description or DEFAULT_DESCRIPTION,
			Theme.Fonts.Body,
			15,
			if secret then MOON_INK else MUTED,
			{
				LayoutOrder = 2,
				Size = UDim2.new(1, 0, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Left,
			}
		),
		cues,
	})
	local track = create("Frame", {
		Name = "Progress",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 24, 1, -17),
		Size = UDim2.new(1, -48, 0, 7),
		BackgroundColor3 = if secret then Color3.fromHex("#d9cdf5") else Color3.fromHex("#efe3cf"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local fill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = track,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local glow = create("Frame", { -- pink light round the card whose sample plays
		Name = "Glow",
		Position = UDim2.fromOffset(-4, -4),
		Size = UDim2.new(1, 8, 1, 8),
		BackgroundTransparency = 1,
		Visible = false,
	}, { corner(22), stroke(PINK_LINE, 6, 0.55) })
	local frame = create("Frame", {
		Name = item.id,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, SFX_CARD_H),
		BackgroundColor3 = if secret then Color3.new(1, 1, 1) else CARD,
		BorderSizePixel = 0,
	}, {
		corner(18),
		stroke(if secret then MOON_LINE else INK, if secret then 3 else 2.5),
		glow,
		create("Frame", { -- a soft colored edge down the card's left side
			Name = "Edge",
			Position = UDim2.fromOffset(4, 14),
			Size = UDim2.new(0, 6, 1, -28),
			BackgroundColor3 = if secret then MOON_SPARK else Color3.fromHex("#a9dbff"),
			BorderSizePixel = 0,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		create("Frame", {
			Name = "Body",
			Size = UDim2.new(1, 0, 1, -18), -- the progress bar has the bottom
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, {
			create("UIPadding", {
				PaddingTop = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 24),
				PaddingRight = UDim.new(0, 24),
			}),
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 14),
			}),
			listenRoot,
			wave,
			words,
			button,
		}),
		track,
	})
	if secret then
		moonGradient().Parent = frame
		local gift = giftPill(14)
		gift.AnchorPoint = Vector2.new(0, 0.5) -- on the top edge, as in the mockup
		gift.Position = UDim2.fromOffset(24, 0)
		gift.ZIndex = 8
		pillShape(gift, 10)
		gift.Parent = frame
		for _, spec in { { 1, -26, 0, 20, 18 }, { 1, -14, 0, 34, 9 }, { 1, -168, 1, -36, 14 }, { 0, 16, 1, -30, 10 } } do
			sparkle(UDim2.new(spec[1], spec[2], spec[3], spec[4]), spec[5], GOLD).Parent = frame
		end
	end
	if TAPE[item.id] then
		tape(frame, TAPE[item.id], 58)
	end
	local listen: Listen = {
		face = face,
		lip = listenRoot:FindFirstChild("Lip") :: Frame,
		pause = pause,
		wave = wave,
		bars = bars,
		cues = pills,
		track = track,
		fill = fill,
		glow = glow,
	}
	styleListen(listen, secret, false)
	return {
		item = item,
		frame = frame,
		button = button,
		built = true,
		tag = nil,
		equipped = nil,
		selectedParts = {},
		stitch = stitch(frame, if secret then MOON_DASH else DASH, 8, 900),
		picture = nil,
		fx = nil,
		listen = listen,
	}
end

-- The SFX tab's heading: "Sound Packs" and a hint to try them.
local function sfxHeading(): Frame
	-- The sparkles get a frame of their own after the words: placed by scale on a label sized to its text, they land
	-- on it.
	local sparkles = create("Frame", { LayoutOrder = 2, Size = UDim2.new(0, 30, 1, 0), BackgroundTransparency = 1 })
	for _, spec in { { 8, 0.18, 16 }, { 20, 0.55, 9 }, { 4, 0.86, 5 } } do
		sparkle(UDim2.new(0, spec[1], spec[2], 0), spec[3], INK, { Parent = sparkles })
	end
	local heading = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}),
		text("Heading", "Sound Packs", Theme.Fonts.Title, 28, INK, {
			LayoutOrder = 1,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextTruncate = Enum.TextTruncate.None,
		}),
		sparkles,
	})
	local hint = create("Frame", {
		Name = "Hint",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromHex("#fdeedb"),
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		stroke(Color3.fromHex("#f0cfa6"), 1.5),
		create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12) }),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		create("ImageLabel", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(18, 18),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = Theme.Images.CosmeticIconSfx,
		}),
		text("Words", HINT, Theme.Fonts.Label, 15, INK, {
			LayoutOrder = 2,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			TextTruncate = Enum.TextTruncate.None,
		}),
	})
	return create("Frame", {
		Name = "Heading",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
	}, { create("UIPadding", { PaddingLeft = UDim.new(0, 4) }), heading, hint })
end

-- Under the sound packs, in a dashed box: how many are unlocked (render sets the words).
local function sfxFooter(): (Frame, TextLabel)
	local words = text("Words", "", Theme.Fonts.Body, 15, MUTED, {
		Size = UDim2.fromScale(1, 1),
		TextTruncate = Enum.TextTruncate.None,
	})
	local box = create("Frame", {
		Name = "Footer",
		LayoutOrder = 9,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
	}, { words })
	stitch(box, DASH, 0, 900)
	return box, words
end

-- A card on the other tabs: its picture, name, description and Use button.
local function pairCard(item: Cosmetics.Item, order: number): Card
	local secret = item.source == "secret"
	local align = if item.slot == "Wallpaper" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	local button = useButton(4)
	local pictureFrame, image = picture(item)
	local frame = create("Frame", {
		Name = item.id,
		LayoutOrder = order,
		BackgroundColor3 = CARD,
		BorderSizePixel = 0,
	}, {
		corner(18),
		stroke(if secret then MOON_LINE else INK, if secret then 3 else 2.5),
		create("Frame", {
			Name = "Body",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, {
			create("UIPadding", {
				PaddingTop = UDim.new(0, 16),
				PaddingBottom = UDim.new(0, 18),
				PaddingLeft = UDim.new(0, 18),
				PaddingRight = UDim.new(0, 18),
			}),
			create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
			pictureFrame,
			text("ItemName", item.name, Theme.Fonts.Title, 23, INK, {
				LayoutOrder = 2,
				Size = UDim2.new(1, 0, 0, 30),
				TextXAlignment = align,
				TextYAlignment = Enum.TextYAlignment.Bottom,
			}),
			text(
				"Description",
				item.description or DEFAULT_DESCRIPTION,
				Theme.Fonts.Body,
				14,
				if secret then MOON_INK else MUTED,
				{
					LayoutOrder = 3,
					Size = UDim2.new(1, 0, 0, 36),
					TextXAlignment = align,
					TextYAlignment = Enum.TextYAlignment.Top,
					TextWrapped = true,
				}
			),
			button,
		}),
	})
	if secret then
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		moonGradient().Parent = frame
		local gift = giftPill(14)
		gift.AnchorPoint = Vector2.new(1, 0)
		gift.Position = UDim2.new(1, -14, 0, 10)
		pillShape(gift, 10)
		gift.Parent = frame
		for _, spec in { { 0, 44, 0, 34, 18 }, { 0.45, 0, 0, 30, 13 }, { 0, 26, 0.7, 0, 16 }, { 1, -26, 0.72, 0, 18 } } do
			sparkle(UDim2.new(spec[1], spec[2], spec[3], spec[4]), spec[5], MOON_SPARK).Parent = frame
		end
		note(frame, UDim2.fromOffset(4, 86), -18)
		note(frame, UDim2.new(1, -6, 0.6, 0), 12)
	end
	if TAPE[item.id] then
		tape(frame, TAPE[item.id], 58)
	end
	return {
		item = item,
		frame = frame,
		button = button,
		built = true,
		tag = nil,
		equipped = nil,
		selectedParts = {},
		stitch = stitch(frame, if secret then MOON_DASH else DASH, 8, 480),
		picture = image,
		fx = if item.slot == "ComboFx" then fxStage(pictureFrame) else nil,
		listen = nil,
	}
end

-- The Blocks tab's big preview: the chosen skin's blocks on a little board, the bun peeking in, its name and Use.
local function newPreview(): (Frame, Preview)
	local beige, grid = littleBoard()
	local blocks = {}
	for _, spec in PATTERN do
		local cell = create("Frame", {
			Position = UDim2.fromScale(spec[1] / 6, spec[2] / 6),
			Size = UDim2.fromScale(1 / 6, 1 / 6),
			BackgroundTransparency = 1,
			Parent = grid,
		})
		local block = create("Frame", {
			Name = "Block",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -3, 1, -3),
			BorderSizePixel = 0,
			Parent = cell,
		}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
		block:SetAttribute("PatternColor", spec[3])
		Block.decorate(block)
		table.insert(blocks, block)
	end
	create("ImageLabel", {
		Name = "Mascot",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(76, 90),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = Theme.Images.CosmeticMascot,
		ZIndex = 4,
		Parent = beige,
	})
	local frame = create("Frame", {
		Name = "BoardCard",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = CARD,
		BorderSizePixel = 0,
	}, {
		corner(16),
		stroke(INK, 2.5),
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
		beige,
	})
	local name = text("ItemName", "", Theme.Fonts.Title, 26, INK, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 34) })
	local description = text("Description", "", Theme.Fonts.Body, 15, MUTED, {
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 20),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local button = useButton(4)
	local pane = create("Frame", {
		Name = "Preview",
		LayoutOrder = 1,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		frame,
		name,
		description,
		create("Frame", { Name = "Gap", LayoutOrder = 4, Size = UDim2.fromOffset(0, 4), BackgroundTransparency = 1 }),
		button,
	})
	button.LayoutOrder = 5
	return pane, { blocks = blocks, name = name, description = description, button = button }
end

-- The dashed line between the preview and the cards, or between two cards.
local function divider(order: number): Frame
	local strip = dashStrip(700, true, DASH)
	strip.Size = UDim2.fromScale(1, 1)
	return create("Frame", {
		Name = "Divider",
		LayoutOrder = order,
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundTransparency = 1,
	}, { strip })
end

local TAB_ICONS: { [string]: string } = {
	BlockSkin = Theme.Images.CosmeticIconBlocks,
	Wallpaper = Theme.Images.CosmeticIconWallpaper,
	BoardTheme = Theme.Images.CosmeticIconBoard,
	ComboFx = Theme.Images.CosmeticIconComboFx,
	Sfx = Theme.Images.CosmeticIconSfx,
}
local function tabIcon(slot: string): GuiObject
	return create("ImageLabel", {
		Name = "Icon",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = TAB_ICONS[slot],
	})
end

local function newTab(slot: string, label: string, order: number): TextButton
	return create("TextButton", {
		Name = slot,
		LayoutOrder = order,
		Size = UDim2.fromOffset(TAB_W, TAB_SHOWN + TAB_TUCK),
		BackgroundColor3 = TAB_COLORS[slot],
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
	}, {
		corner(14),
		stroke(INK, 3),
		create("Frame", {
			Name = "Content",
			Size = UDim2.new(1, 0, 1, -TAB_TUCK),
			BackgroundTransparency = 1,
		}, {
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			tabIcon(slot),
			text("Label", label, Theme.Fonts.Title, 19, INK, {
				LayoutOrder = 2,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				TextTruncate = Enum.TextTruncate.None,
			}),
		}),
	})
end

-- "Cosmetic" with sparkles either side, over the tabs.
local function newTitle(): Frame
	local label = text("Heading", TITLE, Theme.Fonts.Title, 40, INK, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextTruncate = Enum.TextTruncate.None,
	})
	for _, spec in
		{
			{ 0, -22, 0.42, 18 },
			{ 0, -36, 0.2, 10 },
			{ 0, -14, 0.82, 12 },
			{ 1, 22, 0.12, 22 },
			{ 1, 36, 0.42, 11 },
			{ 1, 18, 0.78, 6 },
		}
	do
		sparkle(UDim2.new(spec[1], spec[2], spec[3], 0), spec[4], INK, { Parent = label })
	end
	return create("Frame", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, TITLE_H),
		BackgroundTransparency = 1,
	}, { label })
end

-- The pieces floating on the sky around the window.
local function newDecor(): Frame
	local colors = Theme.Colors
	local decor = create("Frame", { Name = "Decor", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	for _, piece in DECOR do
		local frame = create("Frame", {
			Name = "Piece",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(piece.at.X, piece.at.Y),
			Size = UDim2.fromOffset(3 * DECOR_CELL, 3 * DECOR_CELL),
			Rotation = piece.turn,
			BackgroundTransparency = 1,
			Parent = decor,
		})
		for _, cell in piece.cells do
			create("Frame", {
				Position = UDim2.fromOffset(cell[1] * DECOR_CELL, cell[2] * DECOR_CELL),
				Size = UDim2.fromOffset(DECOR_CELL - 2, DECOR_CELL - 2),
				BackgroundColor3 = colors.Pieces[piece.color],
				BackgroundTransparency = 0.1,
				Parent = frame,
			}, {
				corner(5),
				create("UIStroke", { Color = colors.PieceOutlines[piece.color], Thickness = 2 }),
			})
		end
	end
	return decor
end

-- Wearing a secret item: a flash of moonlight over its card and "★ Equipped" rising from it.
local function equipFlash(card: Card)
	local flash = create("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.25,
		ZIndex = 10,
	}, { corner(18) })
	local toast = text("Equipped", GIFT_EQUIPPED, Theme.Fonts.Label, 13, Color3.fromHex("#fbfaff"), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromHex("#5c4e8e"),
		BackgroundTransparency = 0.12,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 11,
	})
	pillShape(toast, 14)
	local holder = create("Frame", {
		Name = "EquipFx",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = card.frame,
	}, { flash, toast })
	TweenService:Create(flash, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	local rise = TweenService:Create(
		toast,
		TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.fromScale(0.5, 0.2), BackgroundTransparency = 1, TextTransparency = 1 }
	)
	rise.Completed:Once(function()
		holder:Destroy()
	end)
	rise:Play()
end

-- What a Use button shows: green "✓ In use" on what is worn, lilac on a secret item, pink otherwise.
local function styleUse(button: Frame, inUse: boolean, secret: boolean, usable: boolean)
	Clay.face(button).Text = if inUse then IN_USE else USE
	Clay.setColors(button, if inUse then GREEN elseif secret then LILAC else nil)
	Clay.setEnabled(button, usable)
end

function WardrobeView.new(
	playerGui: PlayerGui,
	onClose: () -> (),
	onEquip: (slot: Cosmetics.Slot, id: string) -> ()
): WardrobeView
	-- Opaque full-screen sky over the menu; the window sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "WardrobeBackdrop",
		DisplayOrder = 12,
		ResetOnSpawn = false,
		Enabled = false,
	}, { Clay.sky("Fill", true) })
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	local tabs: { [string]: TextButton } = {}
	local tabStrip = create("Frame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(TAB_LEFT, CARD_TOP - TAB_SHOWN_ACTIVE),
		Size = UDim2.new(1, -TAB_LEFT, 0, TAB_SHOWN_ACTIVE + TAB_TUCK),
		BackgroundTransparency = 1,
		ZIndex = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, TAB_GAP),
		}),
	})
	for order, slot in Cosmetics.SLOTS do
		local tab = newTab(slot.id, slot.name, order)
		tab.Parent = tabStrip
		tabs[slot.id] = tab
	end

	-- The pages, one per tab.
	local cards: { Card } = {}
	local pages: { [string]: Frame } = {}
	local dividers: { [string]: Frame } = {}
	local previewPane, preview = newPreview()
	local grid = create("ScrollingFrame", {
		Name = "Cards",
		LayoutOrder = 3,
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = MUTED,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false, -- the cards take the gamepad's selection and scroll it
	}, {
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		create("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellSize = UDim2.new(0.5, -8, 0, BLOCK_CARD_H),
			CellPadding = UDim2.fromOffset(14, 12),
		}),
		create("UIPadding", { -- room for the tape, the glow and the scroll bar
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 4),
		}),
	})
	dividers.BlockSkin = divider(2)
	pages.BlockSkin = create(
		"Frame",
		{ Name = "BlockSkin", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 },
		{
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 20),
			}),
			previewPane,
			dividers.BlockSkin,
			grid,
		}
	)
	for _, slot in Cosmetics.SLOTS do
		if slot.id ~= "BlockSkin" then
			pages[slot.id] = create(
				"Frame",
				{ Name = slot.id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 },
				{
					create("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, if slot.id == "Sfx" then 14 else 22),
					}),
				}
			)
		end
	end
	-- SFX lists its packs under a heading, with a footer.
	sfxHeading().Parent = pages.Sfx
	local sfxFooterBox, sfxCount = sfxFooter()
	sfxFooterBox.Parent = pages.Sfx
	-- Board puts a dashed line between its two cards, as in its mockup.
	dividers.BoardTheme = divider(2)
	dividers.BoardTheme.Parent = pages.BoardTheme
	for order, item in Cosmetics.ITEMS do
		-- The other tabs: the default left of the line, the secret item right of it.
		local side = if item.source == "secret" then 3 else 1
		local entry = if item.slot == "BlockSkin"
			then blockCard(item, order)
			elseif item.slot == "Sfx" then sfxCard(item, side)
			else pairCard(item, side)
		entry.frame.Parent = if item.slot == "BlockSkin" then grid else pages[item.slot]
		table.insert(cards, entry)
	end

	local body = create("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		create("UIPadding", {
			PaddingTop = UDim.new(0, 26),
			PaddingBottom = UDim.new(0, 22),
			PaddingLeft = UDim.new(0, 30),
			PaddingRight = UDim.new(0, 30),
		}),
	})
	for _, page in pages do
		page.Parent = body
	end
	local card = create("Frame", {
		Name = "Card",
		Position = UDim2.fromOffset(0, CARD_TOP),
		Size = UDim2.new(1, 0, 1, -CARD_TOP),
		BackgroundColor3 = CREAM,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		corner(28),
		stroke(INK, 3),
		create("Frame", { -- the inner line just inside the edge
			Name = "Rim",
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 1, -12),
			BackgroundTransparency = 1,
		}, { corner(23), stroke(RIM, 1.5) }),
		body,
	})

	local closeButton = Clay.iconButton({ name = "Close", image = Theme.Images.Close })
	closeButton.AnchorPoint = Vector2.new(0.5, 0.5)
	closeButton.Position = UDim2.new(1, -10, 0, CARD_TOP + 10)
	closeButton.Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE)
	closeButton.ZIndex = 5

	local decor = newDecor()
	local pop = create("UIScale", { Name = "Pop" })
	local inner = create("Frame", {
		Name = "Inner",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, { pop, decor, newTitle(), tabStrip, card, closeButton })
	local fit = create("UIScale", { Name = "Fit" })
	local window = create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE_W, WIDE_H),
		BackgroundTransparency = 1,
	}, { fit, inner })
	local gui = create("ScreenGui", {
		Name = "Wardrobe",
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
		fit = fit,
		pop = pop,
		decor = decor,
		tabStrip = tabStrip,
		card = card,
		closeButton = closeButton,
		tabs = tabs,
		pages = pages,
		dividers = dividers,
		previewPane = previewPane,
		grid = grid,
		preview = preview,
		cards = cards,
		slot = Cosmetics.SLOTS[1].id,
		selected = Cosmetics.DEFAULTS.BlockSkin,
		wardrobe = { owned = {}, equipped = {} },
		pictures = { wallpaper = "", board = "" },
		wide = true,
		onClose = onClose,
		keyConnection = nil,
		connections = {},
		fxThread = nil,
		listening = nil,
		sfxCount = sfxCount,
	}, WardrobeView)

	local function equip(item: Cosmetics.Item, flashOn: Card?)
		if Cosmetics.equipped(self.wardrobe.equipped, item.slot) ~= item.id then
			onEquip(item.slot, item.id)
			if flashOn and item.source == "secret" and not GuiService.ReducedMotionEnabled then
				equipFlash(flashOn)
			end
		end
	end
	for _, slot in Cosmetics.SLOTS do
		table.insert(
			self.connections,
			tabs[slot.id].Activated:Connect(function()
				Audio.play("click")
				self.slot = slot.id
				self:render()
			end)
		)
	end
	for _, entry in cards do
		local item = entry.item
		local listen = entry.listen
		if listen then
			table.insert(
				self.connections,
				listen.face.Activated:Connect(function()
					self:listen(entry)
				end)
			)
		end
		if entry.button then
			table.insert(
				self.connections,
				Clay.face(entry.button).Activated:Connect(function()
					equip(item, entry)
				end)
			)
		else
			table.insert(
				self.connections,
				(entry.frame :: TextButton).Activated:Connect(function()
					Audio.play("click")
					self.selected = item.id
					self:render()
				end)
			)
		end
	end
	table.insert(
		self.connections,
		Clay.face(preview.button).Activated:Connect(function()
			for _, entry in cards do
				if entry.item.id == self.selected then
					equip(entry.item, entry)
				end
			end
		end)
	)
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

-- Fits the screen: the window at the mockup's size, scaled as the mockup's screen would be to this one; a screen held
-- upright gets a narrower, taller window with what sits side by side stacked.
function WardrobeView.layout(self: WardrobeView)
	local size = self.gui.AbsoluteSize
	if size.X == 0 then
		return
	end
	local wide = size.X >= WIDE_SCREEN and size.X > size.Y
	self.wide = wide
	local scale = if wide then math.min(size.X / SCREEN_W, size.Y / SCREEN_H) else size.X / (NARROW_W + 30)
	self.fit.Scale = scale
	self.window.Size = if wide
		then UDim2.fromOffset(WIDE_W, WIDE_H)
		else UDim2.fromOffset(NARROW_W, size.Y / scale - 16)
	self.decor.Visible = wide

	local tabWidth = if wide then TAB_W else math.floor((NARROW_W - 2 * 20 - 4 * 6) / 5)
	self.tabStrip.Position = UDim2.fromOffset(if wide then TAB_LEFT else 20, CARD_TOP - TAB_SHOWN_ACTIVE)
	local strip = self.tabStrip:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	strip.Padding = UDim.new(0, if wide then TAB_GAP else 6)
	for _, tab in self.tabs do
		tab.Size = UDim2.fromOffset(tabWidth, tab.Size.Y.Offset)
		local label = (tab:FindFirstChild("Content") :: Frame):FindFirstChild("Label") :: TextLabel
		label.TextSize = if wide then 19 else 14
	end

	local direction = if wide then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	for slot, page in self.pages do
		local layout = page:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		layout.FillDirection = if slot == "Sfx" then Enum.FillDirection.Vertical else direction
		local line = self.dividers[slot]
		if line then
			line.Visible = wide
		end
	end
	self.previewPane.Size = if wide then UDim2.new(0, PREVIEW_W, 1, 0) else UDim2.new(1, 0, 0.5, -10)
	self.grid.Size = if wide then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 0)
	for _, entry in self.cards do
		if entry.button then
			local split = if self.dividers[entry.item.slot] then 22 else 11
			if entry.listen then
				entry.listen.wave.Visible = wide -- an upright screen has no room for it
				entry.button.Size = UDim2.fromOffset(if wide then 120 else 96, 50)
			else
				entry.frame.Size = if wide then UDim2.new(0.5, -split, 1, 0) else UDim2.new(1, 0, 0.5, -11)
			end
		end
	end
end

-- Shows the tab chosen and what each card's button can do. A secret item shows once owned; the Blocks preview shows
-- the skin chosen there.
function WardrobeView.render(self: WardrobeView)
	local owned, equipped = self.wardrobe.owned, self.wardrobe.equipped
	for id, tab in self.tabs do
		local active = id == self.slot
		tab.Size = UDim2.fromOffset(tab.Size.X.Offset, (if active then TAB_SHOWN_ACTIVE else TAB_SHOWN) + TAB_TUCK)
		local icon = (tab:FindFirstChild("Content") :: Frame):FindFirstChild("Icon") :: ImageLabel
		icon.Visible = active and self.wide
	end
	for id, page in self.pages do
		page.Visible = id == self.slot
	end
	if not Cosmetics.isVisible(owned, self.selected) then
		self.selected = Cosmetics.equipped(equipped, "BlockSkin")
	end

	local secretShown: { [string]: boolean } = {}
	for _, card in self.cards do
		local item = card.item
		local secret = item.source == "secret"
		local inUse = Cosmetics.equipped(equipped, item.slot) == item.id
		card.frame.Visible = Cosmetics.isVisible(owned, item.id)
		if card.frame.Visible and secret then
			secretShown[item.slot] = true
		end
		if card.button then
			-- The SFX mockup keeps a secret pack's Use pink.
			styleUse(card.button, inUse, secret and item.slot ~= "Sfx", Cosmetics.canEquip(owned, item.slot, item.id))
		else
			if card.frame.Visible and self.gui.Enabled and self.slot == "BlockSkin" and not card.built then
				cardBlocks(card)
			end
			local chosen = item.id == self.selected
			for _, part in card.selectedParts do
				part.Visible = chosen
			end
			local frame = card.frame :: TextButton
			if not secret then
				frame.BackgroundColor3 = if chosen then PINK_CARD else CARD
			end
			local outline = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
			outline.Color = if chosen then PINK_LINE elseif secret then MOON_LINE else INK
			outline.Thickness = if chosen then 3 else 2
			for _, dash in (card.stitch :: Frame):GetDescendants() do
				if dash:IsA("Frame") and dash.BackgroundTransparency == 0 then
					dash.BackgroundColor3 = if chosen then PINK_DASH elseif secret then MOON_DASH else DASH
				elseif dash:IsA("UIStroke") then
					dash.Color = if chosen then PINK_DASH elseif secret then MOON_DASH else DASH
				end
			end
			local tag, pill = card.tag :: TextLabel, card.equipped :: TextLabel
			tag.Visible = not inUse
			pill.Visible = inUse
		end
		if card.picture then
			card.picture.Image = if item.id == "moonlit" then self.pictures.wallpaper else self.pictures.board
		end
	end
	-- Before the ending a tab has only its default: one card, centred, and no line beside it.
	local board = self.dividers.BoardTheme
	board.Visible = self.wide and secretShown.BoardTheme == true

	local item = Cosmetics.BY_ID[self.selected]
	local preview = self.preview
	preview.name.Text = item.name
	preview.description.Text = item.description or DEFAULT_DESCRIPTION
	styleUse(
		preview.button,
		Cosmetics.equipped(equipped, "BlockSkin") == item.id,
		item.source == "secret",
		Cosmetics.canEquip(owned, "BlockSkin", item.id)
	)
	if self.gui.Enabled and self.slot == "BlockSkin" then
		for _, block in preview.blocks do
			Block.paint(block, block:GetAttribute("PatternColor") :: number, item.id)
		end
	end
	self:playFx(self.gui.Enabled and self.slot == "ComboFx")

	local packs = 0
	for _, card in self.cards do
		if card.listen and card.frame.Visible then
			packs += 1
		end
	end
	self.sfxCount.Text = `♫  {packs} sound pack{if packs == 1 then "" else "s"} unlocked · More coming soon  ♪`
	if not (self.gui.Enabled and self.slot == "Sfx") then
		self:listen(nil)
	end
end

-- Plays a sound pack's sample on its card: its cues one after another, each lighting its pill, the wave bouncing and
-- the bar filling. Its card again, or nil, stops it; one plays at a time.
function WardrobeView.listen(self: WardrobeView, card: Card?)
	local current = self.listening
	if current then
		self.listening = nil
		for _, thread in current.threads do
			if thread ~= coroutine.running() then
				task.cancel(thread)
			end
		end
		current.tween:Cancel()
		styleListen(current.card.listen :: Listen, current.card.item.source == "secret", false)
		if current.card == card then
			return
		end
	end
	if not card then
		return
	end
	local listen = card.listen :: Listen
	local secret = card.item.source == "secret"
	styleListen(listen, secret, true)
	local tween = TweenService:Create(
		listen.fill,
		TweenInfo.new(#SAMPLE_CUES * CUE_GAP, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(1, 1) }
	)
	tween:Play()
	local state = { card = card, threads = {}, tween = tween }
	self.listening = state
	table.insert(
		state.threads,
		task.spawn(function()
			local random = Random.new()
			while true do
				for _, bar in listen.bars do
					TweenService
						:Create(bar, TweenInfo.new(0.14), { Size = UDim2.new(0, 5, random:NextNumber(0.25, 0.95), 0) })
						:Play()
				end
				task.wait(0.14)
			end
		end)
	)
	table.insert(
		state.threads,
		task.spawn(function()
			for index, cue in SAMPLE_CUES do
				if index > 1 then
					local last = SAMPLE_CUES[index - 1]
					styleCue(listen.cues[last], last, false, secret)
				end
				styleCue(listen.cues[cue], cue, true, secret)
				Audio.play(cue, nil, secret)
				task.wait(CUE_GAP)
			end
			if self.listening == state then
				self:listen(nil)
			end
		end)
	)
end

-- Plays each Combo FX card's effect over its picture, again and again, while `on`.
function WardrobeView.playFx(self: WardrobeView, on: boolean)
	if on and not self.fxThread then
		self.fxThread = task.spawn(function()
			while true do
				for _, card in self.cards do
					local fx = card.fx
					if fx and card.frame.Visible then
						fx.scale = self.fit.Scale * self.pop.Scale
						fx:show(FX_CHEER)
						fx:sparkle(card.item.id)
					end
				end
				task.wait(FX_EVERY)
			end
		end)
	elseif not on and self.fxThread then
		task.cancel(self.fxThread)
		self.fxThread = nil
	end
end

-- Selects what a gamepad starts on in the tab shown: the previewed block card, or the first card's Use.
function WardrobeView.selectFirst(self: WardrobeView)
	for _, card in self.cards do
		if card.frame.Visible and card.item.slot == self.slot then
			if card.button then
				GuiService.SelectedObject = Clay.face(card.button)
				return
			elseif card.item.id == self.selected then
				GuiService.SelectedObject = card.frame
				return
			end
		end
	end
end

-- Shows the next (+1) or previous (-1) tab, wrapping round.
function WardrobeView.stepTab(self: WardrobeView, step: number)
	local at = 1
	for index, slot in Cosmetics.SLOTS do
		if slot.id == self.slot then
			at = index
		end
	end
	self.slot = Cosmetics.SLOTS[(at - 1 + step) % #Cosmetics.SLOTS + 1].id
	self:render()
	self:selectFirst()
end

function WardrobeView.setWardrobe(self: WardrobeView, wardrobe: Cosmetics.Wardrobe)
	self.wardrobe = wardrobe
	self:render()
end

-- The keepsake pictures for the Moonlit Keepsake and River's Sketchbook cards (sent after the ending).
function WardrobeView.setPictures(self: WardrobeView, wallpaper: string, board: string)
	self.pictures = { wallpaper = wallpaper, board = board }
	self:render()
end

function WardrobeView.open(self: WardrobeView)
	Audio.play("open")
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	self.selected = Cosmetics.equipped(self.wardrobe.equipped, "BlockSkin")
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	self:layout()
	self:render()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		self:selectFirst()
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed then
				return
			elseif CLOSE_KEYS[input.KeyCode] then
				self.onClose()
			elseif TAB_KEYS[input.KeyCode] then
				self:stepTab(TAB_KEYS[input.KeyCode])
			end
		end)
	end
end

function WardrobeView.close(self: WardrobeView)
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	self:playFx(false)
	self:listen(nil)
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

function WardrobeView.isOpen(self: WardrobeView): boolean
	return self.gui.Enabled
end

return WardrobeView
