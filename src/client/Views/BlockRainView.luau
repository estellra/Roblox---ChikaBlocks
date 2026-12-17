--!strict
-- Block Rain, the last game (ARG_LORE 7.1 to 7.3, MOCKUP_CH05 B2 to B6): pieces rain down across the screen; the player
-- catches one and drops it on the board until the house is whole. A piece dropped where it doesn't belong: "Not there,
-- silly.", then a pointer drags it to a spot it fits, or off the board. Then the board turns into the picture and the
-- last words play over it, and "One more game?" goes back to the menu.
-- The screen is the solo game's, worn by time: stains on the board, a HUD stuck on SCOR_ 1314 whose pause button only
-- asks to finish the game, two old tray cards that are only there to look at. There is no way out but finishing.
--
-- Mouse and touch: press a falling piece, drag it onto the board. Keys and gamepad: Tab / R1 picks the next falling
-- piece, Enter / A takes it, arrows / D-pad / stick move it on the board, Enter / A drops it, Esc / B lets it go.
-- All words come from the server through the controller.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local Block = require("./Block")
local BlockRain = require("../Util/BlockRain")
local BoardView = require("./BoardView")
local Clay = require("./Clay")
local PieceView = require("./PieceView")
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Theme = require("./Theme")
local create = require("./Create")

local SIZE = 8
local FALL_SPEED = { 70, 130 } -- pixels a second
local FALL_TILT = 5 -- degrees either way, as the preview's blocks
local SPAWN_SECONDS = 0.8 -- between two pieces
local MAX_FALLING = 14
local DRAG_SECONDS = 0.9 -- the pointer taking a wrong piece where it goes
local INVITE_SECONDS = 10 -- the invitation accepts itself
local STILL_SECONDS = 2.5 -- the finished board stands still before the ending
local PICTURE_STEP = 0.035 -- between two cells of the picture
local STICK_STEP_SECONDS = 0.18
local TOUCH_LIFT_CELLS = 1.2
local LANDSCAPE_MIN_RATIO = 1.1 -- as the solo game (Gui.luau)
local SHADOW_AFTER_HINTS = 2 -- the house's outline shows after this many hints
local SHADOW_TRANSPARENCY = 0.78 -- very faint
local GLITCH_SECONDS, GLITCH_CHANCE, GLITCH_HOLD = 2.9, 0.55, 0.21
local SCORE_GLITCHES = { "13█4", "1 14", "131░", "░314" }
local LABEL_GLITCHES = { "S C ░ R E", "SC█RE", "SCOR " }
local CURSOR_HOTSPOT = Vector2.new(35 / 128, 28 / 128) -- the 3A-2 pointer's tip in its 128 px image
-- The picture's 1024 px image has a cream margin round its 8×8 tiles: the first tile's top-left, the step from one
-- tile to the next and one tile's size, in its pixels (measured on picture-ending-tiles-1024.png).
local PICTURE_ORIGIN, PICTURE_STEP_PX, PICTURE_TILE = 101, 103.7, 95
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

-- Yellowed blotches spilling over the board (MOCKUP_CH05 B3): centre, size (scales of the board), tilt, darkness.
local STAINS = {
	{ 0.11, 0.08, 0.44, 0.28, 22, 0.25 },
	{ 0.22, 0.14, 0.24, 0.16, -26, 0.17 },
	{ 0.91, 0.68, 0.34, 0.44, -16, 0.24 },
	{ 0.79, 0.84, 0.3, 0.2, 26, 0.18 },
	{ 0.2, 0.92, 0.22, 0.14, -14, 0.16 },
}

export type Say = (text: string) -> number -- shows a line, returns how long it stays
export type Start = {
	house: { BlockRain.Placement },
	hintSeconds: number,
	hints: { string },
	wrong: string,
	pause: string,
}
export type Ending = { first: string, lines: { string }, picture: { string }, music: string? }

type Falling = { color: number, button: TextButton, x: number, y: number, speed: number } -- a single block

local BlockRainView = {}
BlockRainView.__index = BlockRainView

export type BlockRainView = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		backdrop: ScreenGui,
		wash: Frame,
		root: Frame,
		boardArea: Frame,
		hudArea: Frame,
		trayArea: Frame,
		trayList: UIListLayout,
		cards: { Frame },
		board: Frame,
		cells: { Frame },
		shadow: CanvasGroup,
		stains: CanvasGroup,
		scoreLabel: TextLabel,
		scoreValue: TextLabel,
		layer: Frame,
		cursor: ImageLabel,
		hint: TextLabel,
		oneMore: Frame,
		inviteGui: ScreenGui,
		inviteCard: Frame,
		inviteText: TextLabel,
		inviteFill: Frame,
		inviteButton: Frame,
		say: Say,
		onComplete: () -> (),
		onDone: () -> (),
		rain: BlockRain.Rain?,
		data: Start?,
		falling: { Falling },
		held: Falling?,
		heldBy: "mouse" | "touch" | "keys", -- what holds the piece in hand
		target: Falling?, -- the piece Tab / R1 picked
		gx: number, -- where a piece held by keys or a gamepad sits on the board
		gy: number,
		busy: boolean, -- the pointer is dragging a wrong piece
		spawnIn: number,
		glitchIn: number,
		lastProgress: number,
		hintAt: number, -- the next hint to say
		stick: Vector3,
		stickAt: number,
		phase: "closed" | "invite" | "rain" | "still" | "ending",
		token: number,
		connections: { RBXScriptConnection },
	},
	BlockRainView
))

local function label(name: string, size: number, color: Color3, font: Font?): TextLabel
	return create("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = font or Theme.Fonts.Body,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		Text = "",
	})
end

local function corner(radius: number): UICorner
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color: string, thickness: number, transparency: number?): UIStroke
	return create("UIStroke", {
		Color = Color3.fromHex(color),
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- A soft blotch: six faint ellipses inside each other, so it darkens gently towards the middle without hard rings.
local STAIN_EDGE, STAIN_MIDDLE = Color3.fromHex("#dec084"), Color3.fromHex("#caa45c")
local function stain(parent: Instance, x: number, y: number, w: number, h: number, tilt: number, dark: number)
	for ring = 0, 5 do
		local grow = 1.27 - ring * 0.11 -- 1.27 down to 0.72 of the size
		create("Frame", {
			Name = "Stain",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w * grow * 0.8, h * grow * 0.8),
			Rotation = tilt,
			BackgroundColor3 = STAIN_EDGE:Lerp(STAIN_MIDDLE, ring / 5),
			BackgroundTransparency = 1 - dark * 0.11,
			BorderSizePixel = 0,
			Parent = parent,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
end

-- A clay button in other colours (the grey "One more game?").
local function tint(root: Frame, face: string, lip: string, text: string)
	local faceButton = Clay.face(root)
	faceButton.BackgroundColor3 = Color3.fromHex(face)
	faceButton.TextColor3 = Color3.fromHex(text)
	local lipFrame = root:FindFirstChild("Lip") :: Frame?
	if lipFrame then
		lipFrame.BackgroundColor3 = Color3.fromHex(lip)
	end
end

-- An old tray card (MOCKUP_CH05 B3) holding a faded piece `id`, or nothing.
local function trayCard(index: number, paper: string, edge: string, tilt: number, id: string?): Frame
	local card = create("CanvasGroup", {
		Name = "Card" .. index,
		Rotation = tilt,
		BackgroundColor3 = Color3.fromHex(paper),
		BorderSizePixel = 0,
		LayoutOrder = index,
	}, {
		corner(12),
		create("UIAspectRatioConstraint", {}), -- square, like the solo game's tray slots
		-- The edge sits inside the group (a UIStroke on the group itself ignores its fade): Border draws it outward
		-- into the 2 px left around this frame.
		create("Frame", {
			Name = "Edge",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -4, 1, -4),
			BackgroundTransparency = 1,
		}, { corner(10), stroke(edge, 2) }),
	}) :: any
	if id then
		local piece = PieceView.build(Pieces.BY_ID[id])
		local shape = Pieces.BY_ID[id]
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromScale(0.5, 0.5)
		piece.Size = UDim2.fromScale(0.22 * shape.width, 0.22 * shape.height)
		piece.Parent = card
		create("UIAspectRatioConstraint", { AspectRatio = shape.width / shape.height, Parent = piece })
	end
	return card
end

function BlockRainView.new(playerGui: PlayerGui, say: Say, onComplete: () -> (), onDone: () -> ()): BlockRainView
	local colors = Theme.Colors
	local sky = Clay.sky("Sky", true)
	local wash = create("Frame", {
		Name = "Wash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Faded,
		BackgroundTransparency = Theme.Transparency.Faded,
		BorderSizePixel = 0,
	})

	-- The board: the solo game's, yellowed, every cell clean.
	local board = create("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#f4ecd9"),
		BorderSizePixel = 0,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1 }),
		create("UICorner", { CornerRadius = Theme.Radius.Board }),
		stroke("#625458", 2.6, 0.28),
	})
	local grid = create("Frame", {
		Name = "Grid",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
		Parent = board,
	})
	local cells = {}
	for index = 1, SIZE * SIZE do
		local block = create("Frame", {
			Name = "Block",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 - Theme.Spacing.CellInset, 1 - Theme.Spacing.CellInset),
			BorderSizePixel = 0,
		}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
		Block.decorate(block)
		Block.paint(block, 0)
		create("Frame", {
			Name = tostring(index),
			Position = UDim2.fromScale(((index - 1) % SIZE) / SIZE, math.floor((index - 1) / SIZE) / SIZE),
			Size = UDim2.fromScale(1 / SIZE, 1 / SIZE),
			BackgroundTransparency = 1,
			Parent = grid,
		}, { block })
		cells[index] = block
	end
	local shadow = create("CanvasGroup", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 2,
		Parent = grid,
	}) :: any
	local stains = create("CanvasGroup", { -- one group, so the ending can wash them all away
		Name = "Stains",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = board,
	}, { create("UICorner", { CornerRadius = Theme.Radius.Board }) }) :: any
	for _, s in STAINS do
		stain(stains, s[1], s[2], s[3], s[4], s[5], s[6])
	end
	local boardArea = create("Frame", { Name = "BoardArea", BackgroundTransparency = 1 }, { board })

	-- The HUD: worn, stuck on 1314; its pause button only asks.
	local pauseButton = create("TextButton", {
		Name = "Pause",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Color3.fromHex("#faf3e6"),
		AutoButtonColor = false,
		Text = "",
		Selectable = false,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		stroke("#756870", 2),
		create("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = Theme.Images.Pause,
			ImageColor3 = Color3.fromHex("#5e5159"),
		}),
	})
	local scoreLabel = label("Label", 13, Color3.fromHex("#7a6b73"), MONO)
	scoreLabel.Text = "SCOR_"
	scoreLabel.AnchorPoint = Vector2.new(1, 1)
	scoreLabel.Position = UDim2.new(1, -14, 0.5, 0)
	scoreLabel.Size = UDim2.fromOffset(120, 16)
	scoreLabel.TextXAlignment = Enum.TextXAlignment.Right
	local scoreValue = label("Score", 26, Color3.fromHex("#594b54"), MONO)
	scoreValue.Text = "1314"
	scoreValue.AnchorPoint = Vector2.new(1, 0)
	scoreValue.Position = UDim2.new(1, -14, 0.5, -2)
	scoreValue.Size = UDim2.fromOffset(120, 28)
	scoreValue.TextXAlignment = Enum.TextXAlignment.Right
	local hud = create("CanvasGroup", { -- a tilted frame clips its stain only as a CanvasGroup
		Name = "Hud",
		Size = UDim2.fromScale(1, 1),
		Rotation = -1,
		BackgroundColor3 = Color3.fromHex("#f2e8d6"),
		BorderSizePixel = 0,
	}, { corner(18), stroke("#7c6f75", 2), pauseButton, scoreLabel, scoreValue })
	stain(hud, 0.12, 0.9, 0.34, 1.2, 0, 0.34)
	local hudArea = create("Frame", { Name = "HudArea", BackgroundTransparency = 1 }, { hud })

	-- The tray: two old cards and the mark of a third, only to look at.
	local cards = {
		trayCard(1, "#f2e8d5", "#82767d", -1.3, "L3_3"),
		trayCard(2, "#efe6d8", "#8a7f86", 1.1, "I3_H"),
		trayCard(3, "#f0e7d6", "#6e6269", 0, nil),
	}
	stain(cards[1], 0.8, 0.84, 0.42, 0.8, 0, 0.42)
	stain(cards[1], 0.16, 0.18, 0.26, 0.5, 0, 0.28);
	(cards[1] :: any).GroupTransparency = 0.12
	-- The second fades away towards its lower right corner, and a few specks drift off it.
	create("UIGradient", {
		Rotation = 40,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(1, 0.9),
		}),
		Parent = cards[2],
	});
	(cards[3] :: any).GroupTransparency = 0.82
	local trayList = create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
	})
	local trayArea = create("Frame", { Name = "TrayArea", BackgroundTransparency = 1 }, { trayList })
	for _, card in cards do
		card.Parent = trayArea
	end
	local specks = create("Frame", {
		Name = "Specks",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
	})
	for speck, look in { { "#d9cdbf", 8, 0.9, 0.9 }, { "#c9b6f2", 6, 0.75, 0.95 }, { "#f0e5d1", 6, 0.96, 0.75 } } do
		create("Frame", {
			Name = "Speck" .. speck,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(look[3], look[4]),
			Size = UDim2.fromOffset(look[2], look[2]),
			BackgroundColor3 = Color3.fromHex(look[1]),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = specks,
		}, { corner(2) })
	end

	local root = create("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		create("UIPadding", {
			PaddingTop = UDim.new(0, 16),
			PaddingBottom = UDim.new(0, 16),
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
		}),
		boardArea,
		hudArea,
		trayArea,
	})

	local layer = create("Frame", { Name = "Rain", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local cursor = create("ImageLabel", {
		Name = "Cursor",
		AnchorPoint = CURSOR_HOTSPOT,
		Size = UDim2.fromOffset(56, 56),
		BackgroundTransparency = 1,
		Image = Theme.Images.Hand,
		ImageColor3 = colors.Hand,
		ImageTransparency = 0.25,
		Visible = false,
		ZIndex = 5,
	})
	local hint = label("Hint", 13, Color3.fromHex("#faf3e6"), Theme.Fonts.Label)
	hint.Text = "R1 / L1  Pick   ·   A  Take / Drop   ·   D-Pad  Move   ·   B  Let go"
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -8)
	hint.Size = UDim2.fromOffset(0, 28)
	hint.AutomaticSize = Enum.AutomaticSize.X
	hint.BackgroundColor3 = Color3.fromHex("#4e3d4a")
	hint.BackgroundTransparency = 0.18
	hint.TextWrapped = false
	hint.Visible = false
	hint.ZIndex = 6
	corner(14).Parent = hint
	create("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), Parent = hint })

	local oneMore = Clay.button({
		name = "OneMore",
		text = "One more game?",
		style = "secondary",
		size = UDim2.fromOffset(240, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip),
		textSize = Theme.TextSize.Label,
	})
	tint(oneMore, "#e9e5e3", "#bdb4b6", "#4e3d4a")
	oneMore.AnchorPoint = Vector2.new(0.5, 1)
	oneMore.Position = UDim2.new(0.5, 0, 1, -16)
	oneMore.Visible = false
	oneMore.ZIndex = 8

	local backdrop = create("ScreenGui", {
		Name = "BlockRainBackdrop",
		DisplayOrder = 15, -- over the game, the menu and the Lobby
		ScreenInsets = Enum.ScreenInsets.None, -- under Roblox's top bar too
		ResetOnSpawn = false,
		Enabled = false,
	}, { sky, wash })
	local gui = create("ScreenGui", {
		Name = "BlockRain",
		DisplayOrder = 16, -- under the invitations and The Echo's lines
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, { root, layer, cursor, hint, oneMore })

	-- The invitation (1A): one Play button, a 10 second bar, over everything.
	local inviteText = label("Text", 16, colors.Outline)
	inviteText.FontFace = Theme.Fonts.Label
	inviteText.Position = UDim2.fromOffset(58, 0)
	inviteText.Size = UDim2.new(1, -58, 0, 44)
	inviteText.TextXAlignment = Enum.TextXAlignment.Left
	local inviteFill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Reward,
		BorderSizePixel = 0,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local inviteButton = Clay.button({
		name = "Play",
		text = "Play",
		style = "primary",
		order = 3,
		size = UDim2.new(1, 0, 0, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip),
		textSize = Theme.TextSize.Button,
	})
	local inviteCard = create("Frame", {
		Name = "Invite",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromHex("#fbf5ea"),
		BorderSizePixel = 0,
	}, {
		corner(16),
		stroke("#4e3d4a", 3),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 16),
			PaddingBottom = UDim.new(0, 16 + Theme.Spacing.ButtonLip),
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
		}),
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14) }),
		create("Frame", {
			Name = "Row",
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
		}, {
			create("Frame", {
				Name = "Avatar",
				Size = UDim2.fromOffset(44, 44),
				BackgroundColor3 = Color3.fromHex("#ede6eb"),
			}, {
				corner(12),
				stroke("#a89ba6", 2),
				create("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(20, 20),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 0.15,
					BorderSizePixel = 0,
				}, {
					corner(4),
					create("UIGradient", {
						Rotation = 45,
						Color = ColorSequence.new(Color3.fromHex("#c9b6f2"), Color3.fromHex("#f7b6cf")),
					}),
				}),
			}),
			inviteText,
		}),
		create("Frame", {
			Name = "Bar",
			Size = UDim2.new(1, 0, 0, 8),
			BackgroundColor3 = Color3.fromHex("#e6dce3"),
			BorderSizePixel = 0,
			LayoutOrder = 2,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }), inviteFill }),
		inviteButton,
	})
	local inviteGui = create("ScreenGui", {
		Name = "RainInvite",
		DisplayOrder = 20, -- over everything but The Echo's lines
		ScreenInsets = Enum.ScreenInsets.None, -- the dim covers the whole screen; the card stays in the middle
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, {
		create("Frame", {
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("#251d28"),
			BackgroundTransparency = 0.68,
			BorderSizePixel = 0,
		}),
		inviteCard,
	})

	local self = setmetatable({
		gui = gui,
		backdrop = backdrop,
		wash = wash,
		root = root,
		boardArea = boardArea,
		hudArea = hudArea,
		trayArea = trayArea,
		trayList = trayList,
		cards = cards,
		board = grid,
		cells = cells,
		shadow = shadow,
		stains = stains,
		scoreLabel = scoreLabel,
		scoreValue = scoreValue,
		layer = layer,
		cursor = cursor,
		hint = hint,
		oneMore = oneMore,
		inviteGui = inviteGui,
		inviteCard = inviteCard,
		inviteText = inviteText,
		inviteFill = inviteFill,
		inviteButton = inviteButton,
		say = say,
		onComplete = onComplete,
		onDone = onDone,
		rain = nil,
		data = nil,
		falling = {},
		held = nil,
		heldBy = "keys",
		target = nil,
		gx = 2,
		gy = 2,
		busy = false,
		spawnIn = 0,
		glitchIn = GLITCH_SECONDS,
		lastProgress = 0,
		hintAt = 1,
		stick = Vector3.zero,
		stickAt = 0,
		phase = "closed",
		token = 0,
		connections = {},
	}, BlockRainView)

	specks.Parent = cards[2] -- shortcut: the card clips them, so they drift inside its faded corner only
	pauseButton.Activated:Connect(function()
		self:pause()
	end)
	Clay.face(inviteButton).Activated:Connect(function()
		self:acceptInvite()
	end)
	Clay.face(oneMore).Activated:Connect(function()
		if self.oneMore.Visible then
			self.onDone()
		end
	end)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:arrange()
	end)
	backdrop.Parent = playerGui
	gui.Parent = playerGui
	inviteGui.Parent = playerGui
	return self
end

-- The solo game's two layouts: board on the left and HUD over the tray column on the right, or HUD, board and a row
-- of tray cards top to bottom on a narrow screen.
function BlockRainView.arrange(self: BlockRainView)
	local size = self.root.AbsoluteSize
	if size.Y <= 0 then
		return
	end
	local ending = self.phase == "ending" -- only the picture, centred, with room under it for "One more game?"
	self.hudArea.Visible, self.trayArea.Visible = not ending, not ending
	self.boardArea.AnchorPoint = if ending then Vector2.new(0.5, 0) else Vector2.zero
	if ending then
		self.boardArea.Position = UDim2.fromScale(0.5, 0)
		self.boardArea.Size = UDim2.new(1, 0, 1, -(Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip + 16))
		return
	end
	local landscape = size.X / size.Y >= LANDSCAPE_MIN_RATIO
	if landscape then
		self.boardArea.Position, self.boardArea.Size = UDim2.new(), UDim2.fromScale(0.6, 1)
		self.hudArea.Position, self.hudArea.Size = UDim2.fromScale(0.64, 0), UDim2.new(0.36, 0, 0, 68)
		self.trayArea.Position, self.trayArea.Size = UDim2.new(0.64, 0, 0, 84), UDim2.new(0.36, 0, 1, -84)
		self.trayList.FillDirection = Enum.FillDirection.Vertical
	else
		self.hudArea.Position, self.hudArea.Size = UDim2.new(), UDim2.fromScale(1, 0.1)
		self.boardArea.Position, self.boardArea.Size = UDim2.fromScale(0, 0.13), UDim2.fromScale(1, 0.6)
		self.trayArea.Position, self.trayArea.Size = UDim2.fromScale(0, 0.77), UDim2.fromScale(1, 0.2)
		self.trayList.FillDirection = Enum.FillDirection.Horizontal
	end
	for _, card in self.cards do
		card.Size = if landscape then UDim2.fromScale(1, 0.31) else UDim2.fromScale(0.31, 1)
	end
end

-- Board cell size and top-left, in the rain layer's pixels.
function BlockRainView.grid(self: BlockRainView): (number, Vector2)
	return self.board.AbsoluteSize.X / SIZE, self.board.AbsolutePosition - self.layer.AbsolutePosition
end

-- The pause button (or Menu on a gamepad): no pause, only a question.
function BlockRainView.pause(self: BlockRainView)
	local data = self.data
	if self.phase == "rain" and data then
		self.say(data.pause)
	end
end

local function paintCell(self: BlockRainView, index: number, color: number)
	Block.paint(self.cells[index], color)
end

function BlockRainView.removeFalling(self: BlockRainView, drop: Falling)
	local at = table.find(self.falling, drop)
	if at then
		table.remove(self.falling, at)
	end
	if self.target == drop then
		self.target = nil
	end
	drop.button:Destroy()
end

function BlockRainView.spawn(self: BlockRainView)
	local rain = self.rain
	if not rain or #self.falling >= MAX_FALLING then
		return
	end
	local color = BlockRain.nextColor(rain, math.random)
	if not color then
		return
	end
	local cell = self:grid()
	local width = self.layer.AbsoluteSize.X
	local button = create("TextButton", {
		Name = "Block",
		Size = UDim2.fromOffset(cell, cell),
		Rotation = (math.random() * 2 - 1) * FALL_TILT,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Parent = self.layer,
	})
	local dot = table.clone(Pieces.BY_ID.Dot)
	dot.color = color
	local piece = PieceView.build(dot)
	piece.Size = UDim2.fromScale(1, 1)
	piece.Parent = button
	local drop: Falling = {
		color = color,
		button = button,
		x = math.random() * math.max(width - cell, 1),
		y = -cell,
		speed = FALL_SPEED[1] + math.random() * (FALL_SPEED[2] - FALL_SPEED[1]),
	}
	button.Position = UDim2.fromOffset(drop.x, drop.y)
	-- Touch: the finger is followed by its own InputObject. Mouse: on press, then the pointer and the button are read
	-- each frame (see update), which also covers a release outside the window.
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and not self.held and not self.busy then
			self:hold(drop, "touch")
			self:follow(input.Position.X, input.Position.Y)
		end
	end)
	button.MouseButton1Down:Connect(function()
		if UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch and not self.held and not self.busy then
			self:hold(drop, "mouse")
		end
	end)
	table.insert(self.falling, drop)
end

function BlockRainView.hold(self: BlockRainView, drop: Falling, by: "mouse" | "touch" | "keys")
	self.held, self.heldBy = drop, by
	drop.button.ZIndex = 4
	drop.button.Rotation = 0 -- square with the board while held
	Audio.play("pick")
end

-- The held piece follows a pointer at (x, y), screen pixels like InputObject.Position.
function BlockRainView.follow(self: BlockRainView, x: number, y: number)
	local drop = self.held
	if not drop then
		return
	end
	local cell = self:grid()
	local origin = self.layer.AbsolutePosition
	local lift = if self.heldBy == "touch" then TOUCH_LIFT_CELLS * cell + cell / 2 else 0
	drop.x, drop.y = x - origin.X - cell / 2, y - origin.Y - cell / 2 - lift
	drop.button.Position = UDim2.fromOffset(drop.x, drop.y)
end

-- Where the held block would go: its cell, and whether its middle is over the board.
function BlockRainView.spot(self: BlockRainView, drop: Falling): (number, number, boolean)
	local cell, topLeft = self:grid()
	local gx = math.round((drop.x - topLeft.X) / cell)
	local gy = math.round((drop.y - topLeft.Y) / cell)
	local mx, my = gx + 0.5, gy + 0.5
	return gx, gy, mx >= 0 and my >= 0 and mx <= SIZE and my <= SIZE
end

-- Lets go of the piece in hand where it is: on the board when its middle is over it, else back in the rain.
function BlockRainView.put(self: BlockRainView)
	local drop = self.held
	if drop then
		local gx, gy, over = self:spot(drop)
		if over then
			self:release(gx, gy)
		else
			self:letGo()
		end
	end
end

-- Puts the held piece back in the rain where it is.
function BlockRainView.letGo(self: BlockRainView)
	local drop = self.held
	self.held = nil
	if drop then
		drop.button.ZIndex = 1
	end
end

local function boardPosition(self: BlockRainView, gx: number, gy: number): UDim2
	local cell, topLeft = self:grid()
	return UDim2.fromOffset(topLeft.X + gx * cell, topLeft.Y + gy * cell)
end

-- Drops the held piece on the board at (gx, gy).
function BlockRainView.release(self: BlockRainView, gx: number, gy: number)
	local drop, rain, data = self.held, self.rain, self.data
	if not drop or not rain or not data then
		return
	end
	self.held = nil
	local at = table.find(self.falling, drop)
	if at then
		table.remove(self.falling, at)
	end
	if self.target == drop then
		self.target = nil
	end
	local result = BlockRain.drop(rain, drop.color, gx, gy)
	drop.button.Position = boardPosition(self, gx, gy)
	if result.kind == "placed" then
		Audio.play("place")
		drop.button:Destroy()
		paintCell(self, gy * SIZE + gx + 1, drop.color)
		self:progressed()
		return
	end
	-- Not there: the pointer takes it where it goes, as the other player once did.
	self.busy = true
	self.say(data.wrong)
	Audio.play("invalid")
	local token = self.token
	local cell = self:grid()
	local start = drop.button.Position
	local goal = if result.kind == "moved"
		then boardPosition(self, result.x, result.y)
		else UDim2.fromOffset(self.layer.AbsoluteSize.X + 40, start.Y.Offset)
	task.delay(0.5, function()
		if self.token ~= token then
			return
		end
		local cursor = self.cursor
		local held = Theme.Images.CursorHold
		cursor.Image = if held ~= "" then held else Theme.Images.Hand
		cursor.ImageColor3 = if held ~= "" then Color3.new(1, 1, 1) else Theme.Colors.Hand
		cursor.Size = UDim2.fromOffset(cell * 1.1, cell * 1.1) -- about one cell (MOCKUP_CH05 B4)
		local offset = UDim2.fromOffset(cell * 0.4, cell * 0.4) -- beside the piece, not over the cell it goes to
		cursor.Position = start + offset
		cursor.Visible = true
		local info = TweenInfo.new(DRAG_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		TweenService:Create(cursor, info, { Position = goal + offset }):Play()
		local move = TweenService:Create(drop.button, info, { Position = goal })
		move:Play()
		move.Completed:Wait()
		cursor.Visible = false
		drop.button:Destroy()
		if self.token ~= token then
			return
		end
		self.busy = false
		if result.kind == "moved" then
			Audio.play("place")
			paintCell(self, result.y * SIZE + result.x + 1, drop.color)
			self:progressed()
		end
	end)
end

function BlockRainView.progressed(self: BlockRainView)
	self.lastProgress = os.clock()
	local rain = self.rain
	if not rain or not BlockRain.isComplete(rain) then
		return
	end
	-- The house is whole: the rain stops, the music goes, the board stands still.
	self.phase = "still"
	self:letGo()
	for _, drop in table.clone(self.falling) do
		self:removeFalling(drop)
	end
	TweenService:Create(self.shadow, TweenInfo.new(0), { GroupTransparency = 1 }):Play() -- also stops a fade-in
	self.hint.Visible = false
	Audio.setHushed(true)
	local token = self.token
	task.delay(STILL_SECONDS, function()
		if self.token == token then
			self.onComplete()
		end
	end)
end

-- Keys and gamepad: the next falling piece, left to right.
function BlockRainView.nextTarget(self: BlockRainView)
	local list = table.clone(self.falling)
	table.sort(list, function(a, b)
		return a.x < b.x
	end)
	if #list == 0 then
		self.target = nil
		return
	end
	local at = if self.target then table.find(list, self.target) else nil
	self.target = list[(at or 0) % #list + 1]
end

function BlockRainView.showHeldAt(self: BlockRainView)
	local drop = self.held
	if drop then
		self.gx = math.clamp(self.gx, 0, SIZE - 1)
		self.gy = math.clamp(self.gy, 0, SIZE - 1)
		local position = boardPosition(self, self.gx, self.gy)
		drop.x, drop.y = position.X.Offset, position.Y.Offset
		drop.button.Position = position
	end
end

function BlockRainView.step(self: BlockRainView, dx: number, dy: number)
	if self.held and self.heldBy == "keys" then
		self.gx += dx
		self.gy += dy
		self:showHeldAt()
	end
end

local KEY_STEP: { [Enum.KeyCode]: { number } } = {
	[Enum.KeyCode.Left] = { -1, 0 },
	[Enum.KeyCode.Right] = { 1, 0 },
	[Enum.KeyCode.Up] = { 0, -1 },
	[Enum.KeyCode.Down] = { 0, 1 },
	[Enum.KeyCode.DPadLeft] = { -1, 0 },
	[Enum.KeyCode.DPadRight] = { 1, 0 },
	[Enum.KeyCode.DPadUp] = { 0, -1 },
	[Enum.KeyCode.DPadDown] = { 0, 1 },
}
local TAKE = { [Enum.KeyCode.Return] = true, [Enum.KeyCode.KeypadEnter] = true, [Enum.KeyCode.ButtonA] = true }
local NEXT = { [Enum.KeyCode.Tab] = true, [Enum.KeyCode.ButtonR1] = true, [Enum.KeyCode.ButtonL1] = true }
local CANCEL = { [Enum.KeyCode.Escape] = true, [Enum.KeyCode.ButtonB] = true }

function BlockRainView.onKey(self: BlockRainView, input: InputObject)
	local key = input.KeyCode
	if self.phase == "invite" and TAKE[key] then
		self:acceptInvite()
	elseif self.phase == "ending" and self.oneMore.Visible and (TAKE[key] or CANCEL[key]) then
		self.onDone()
	elseif self.phase ~= "rain" or self.busy then
		return
	elseif key == Enum.KeyCode.ButtonStart then
		self:pause()
	elseif KEY_STEP[key] then
		self:step(KEY_STEP[key][1], KEY_STEP[key][2])
	elseif NEXT[key] and not self.held then
		self:nextTarget()
	elseif TAKE[key] then
		if self.held and self.heldBy == "keys" then
			self:release(self.gx, self.gy)
		elseif not self.held then
			if not self.target then
				self:nextTarget()
			end
			local drop = self.target
			if drop then
				self:hold(drop, "keys")
				self.gx, self.gy = 3, 3
				self:showHeldAt()
			end
		end
	elseif CANCEL[key] and self.held and self.heldBy == "keys" then
		self:letGo() -- only lets go of the piece: there is no way out of the last game
	end
end

-- SCOR_ 1314 loses a character now and then for a moment, and always comes back.
function BlockRainView.glitch(self: BlockRainView)
	if GuiService.ReducedMotionEnabled or math.random() >= GLITCH_CHANCE then
		return
	end
	self.scoreValue.Text = SCORE_GLITCHES[math.random(#SCORE_GLITCHES)]
	self.scoreLabel.Text = LABEL_GLITCHES[math.random(#LABEL_GLITCHES)]
	task.delay(GLITCH_HOLD, function()
		self.scoreValue.Text = "1314"
		self.scoreLabel.Text = "SCOR_"
	end)
end

function BlockRainView.update(self: BlockRainView, dt: number)
	if self.phase ~= "rain" then
		return
	end
	self.spawnIn -= dt
	if self.spawnIn <= 0 then
		self.spawnIn = SPAWN_SECONDS
		self:spawn()
	end
	self.glitchIn -= dt
	if self.glitchIn <= 0 then
		self.glitchIn = GLITCH_SECONDS
		self:glitch()
	end
	self.hint.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	if self.held and self.heldBy == "mouse" then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			local pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			self:follow(pointer.X, pointer.Y)
		else
			self:put()
		end
	end
	local bottom = self.layer.AbsoluteSize.Y
	for _, drop in table.clone(self.falling) do
		if drop ~= self.held then
			drop.y += drop.speed * dt
			drop.button.Position = UDim2.fromOffset(drop.x, drop.y)
			if drop.y > bottom then
				self:removeFalling(drop)
			end
		end
		local outline = drop.button:FindFirstChild("Target")
		if drop == self.target and not outline then
			create("UIStroke", {
				Name = "Target",
				Color = Theme.Colors.Reward,
				Thickness = 3,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = drop.button,
			})
		elseif drop ~= self.target and outline then
			outline:Destroy()
		end
	end
	local now = os.clock()
	if self.stick.Magnitude > 0.6 and now - self.stickAt >= STICK_STEP_SECONDS then
		self.stickAt = now
		local horizontal = math.abs(self.stick.X) > math.abs(self.stick.Y)
		self:step(if horizontal then math.sign(self.stick.X) else 0, if horizontal then 0 else -math.sign(self.stick.Y))
	end
	local data = self.data
	if data and now - self.lastProgress >= data.hintSeconds and self.hintAt <= #data.hints then
		self.say(data.hints[self.hintAt])
		self.hintAt += 1
		self.lastProgress = now
		if self.hintAt - 1 == SHADOW_AFTER_HINTS then -- the house's outline comes back, very faint
			local fade = TweenInfo.new(if GuiService.ReducedMotionEnabled then 0 else 2)
			TweenService:Create(self.shadow, fade, { GroupTransparency = SHADOW_TRANSPARENCY }):Play()
		end
	end
end

-- Specks drifting off the second tray card, over and over (not with Reduce Motion).
local function drift(self: BlockRainView)
	local specks = self.cards[2]:FindFirstChild("Specks")
	if not specks or GuiService.ReducedMotionEnabled then
		return
	end
	for index, speck in specks:GetChildren() do
		local frame = speck :: Frame
		local from = frame.Position
		local info =
			TweenInfo.new(2.1 + index * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1, false, index * 0.6)
		frame.BackgroundTransparency = 0.1
		TweenService:Create(frame, info, {
			Position = from + UDim2.fromOffset(14, -22),
			BackgroundTransparency = 1,
		}):Play()
	end
end

function BlockRainView.open(self: BlockRainView)
	if self.phase ~= "closed" then
		return
	end
	self.token += 1
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	self:arrange()
	self.wash.BackgroundTransparency = Theme.Transparency.Faded
	self.inviteGui.Enabled = false
	self.oneMore.Visible = false
	self.cursor.Visible = false
	self.hint.Visible = false
	self.shadow.GroupTransparency = 1
	self.shadow:ClearAllChildren()
	self.stains.GroupTransparency = 0
	for index in self.cells do
		self.cells[index].Visible = true
		paintCell(self, index, 0)
		local paint = self.cells[index].Parent and self.cells[index].Parent:FindFirstChild("Paint")
		if paint then
			paint:Destroy()
		end
	end
	GuiService.SelectedObject = nil -- A and Enter belong to Block Rain
	table.insert(
		self.connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed or input.UserInputType == Enum.UserInputType.Gamepad1 then
				self:onKey(input)
			end
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.Thumbstick1 then
				self.stick = input.Position
			elseif self.held and self.heldBy == "touch" and input.UserInputType == Enum.UserInputType.Touch then
				self:follow(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if self.held and self.heldBy == "touch" and input.UserInputType == Enum.UserInputType.Touch then
				self:put()
			end
		end)
	)
	table.insert(
		self.connections,
		RunService.Heartbeat:Connect(function(dt: number)
			self:update(dt)
		end)
	)
end

-- The invitation: accept only, and it accepts itself when its bar runs out.
function BlockRainView.invite(self: BlockRainView, text: string, data: Start)
	self:open()
	self.data = data
	self.phase = "invite"
	self.inviteText.Text = text
	local big = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad -- a TV across the room
	self.inviteCard.Size = UDim2.fromOffset(if big then 460 else 340, 0)
	self.inviteText.TextSize = if big then 24 else 16
	Clay.face(self.inviteButton).Text = if big then "Play  [A]" else "Play"
	self.inviteFill.Size = UDim2.fromScale(1, 1)
	TweenService:Create(self.inviteFill, TweenInfo.new(INVITE_SECONDS, Enum.EasingStyle.Linear), {
		Size = UDim2.fromScale(0, 1),
	}):Play()
	self.inviteGui.Enabled = true
	Audio.play("invite")
	local token = self.token
	task.delay(INVITE_SECONDS, function()
		if self.token == token and self.phase == "invite" then
			self:acceptInvite()
		end
	end)
end

function BlockRainView.acceptInvite(self: BlockRainView)
	local data = self.data
	if self.phase ~= "invite" or not data then
		return
	end
	self.inviteGui.Enabled = false
	self.rain = BlockRain.new(data.house, SIZE, Pieces.BY_ID)
	self.falling, self.held, self.target, self.busy = {}, nil, nil, false
	for _, piece in data.house do -- its outline, shown after a few hints
		for _, cell in piece.cells do
			local edge = Color3.fromHex("#8a7f86")
			BoardView.ghostCell(cell.x, cell.y, edge, 1, edge).Parent = self.shadow
		end
	end
	self.spawnIn, self.hintAt, self.lastProgress, self.glitchIn = 0, 1, os.clock(), GLITCH_SECONDS
	self.phase = "rain"
	drift(self)
end

-- The ending: the colours come back, the board turns into the picture, the last words, then "One more game?".
function BlockRainView.showEnding(self: BlockRainView, ending: Ending)
	if self.phase == "closed" then
		self:open()
		local data = self.data
		if data then -- opened by the Studio debug bridge: the house as it was finished
			for _, piece in data.house do
				local shape = Pieces.BY_ID[piece.id]
				for _, cell in piece.cells do
					paintCell(self, cell.y * SIZE + cell.x + 1, if shape then shape.color else 1)
				end
			end
		end
	end
	if self.phase == "ending" then
		return
	end
	self.phase = "ending"
	self:letGo()
	for _, drop in table.clone(self.falling) do -- already gone when the house was finished; not when sent early
		self:removeFalling(drop)
	end
	self:arrange()
	self.hint.Visible = false
	TweenService:Create(self.shadow, TweenInfo.new(0), { GroupTransparency = 1 }):Play() -- also stops a fade-in
	Audio.setHushed(true)
	local token = self.token
	local reduced = GuiService.ReducedMotionEnabled
	local image = Theme.Images.EndingPicture
	local name = Players.LocalPlayer.DisplayName
	task.spawn(function()
		task.wait(self.say(ending.first))
		if self.token ~= token then
			return
		end
		local fade = TweenInfo.new(if reduced then 0 else 1.5)
		TweenService:Create(self.wash, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(self.stains, fade, { GroupTransparency = 1 }):Play()
		Audio.setSong(ending.music) -- the music box, under the hushed track
		-- 64 tiles of the picture, left to right and top to bottom (its colours until its image is uploaded).
		for index, hex in ending.picture do
			local block = self.cells[index]
			if (hex ~= "" or image ~= "") and block and block.Parent then
				local x, y = (index - 1) % SIZE, math.floor((index - 1) / SIZE)
				local paint = create(if image ~= "" then "ImageLabel" else "Frame", {
					Name = "Paint",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = block.Size,
					BackgroundColor3 = if hex ~= "" then Color3.fromHex(hex) else Theme.Colors.Panel,
					BackgroundTransparency = if reduced then 0 else 1,
					BorderSizePixel = 0,
					ZIndex = 4,
					Parent = block.Parent,
				}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
				local goal: { [string]: any } = { BackgroundTransparency = 0 }
				if image ~= "" then
					local tile = paint :: ImageLabel
					tile.Image = image
					tile.ImageRectOffset = Vector2.new(
						math.round(PICTURE_ORIGIN + x * PICTURE_STEP_PX),
						math.round(PICTURE_ORIGIN + y * PICTURE_STEP_PX)
					)
					tile.ImageRectSize = Vector2.new(PICTURE_TILE, PICTURE_TILE)
					tile.ImageTransparency = if reduced then 0 else 1
					goal.ImageTransparency = 0
				end
				if reduced then
					block.Visible = false
				else
					local tween = TweenService:Create(paint, TweenInfo.new(0.4), goal)
					tween.Completed:Connect(function()
						block.Visible = false -- its outline would show around the tile
					end)
					tween:Play()
					task.wait(PICTURE_STEP)
				end
			end
		end
		for _, line in ending.lines do
			if self.token ~= token then
				return
			end
			line = string.gsub(line, "%[player_name%]", (string.gsub(name, "%%", "%%%%")))
			task.wait(self.say(line) + 0.6)
		end
		if self.token ~= token then
			return
		end
		local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		Clay.face(self.oneMore).Text = if gamepad then "One more game?  [A]" else "One more game?"
		self.oneMore.Visible = true
		if gamepad then
			GuiService.SelectedObject = Clay.face(self.oneMore)
		end
	end)
end

function BlockRainView.close(self: BlockRainView)
	if self.phase == "closed" then
		return
	end
	self.token += 1
	self.phase = "closed"
	for _, connection in self.connections do
		connection:Disconnect()
	end
	self.connections = {}
	for _, drop in table.clone(self.falling) do
		self:removeFalling(drop)
	end
	self.held, self.rain = nil, nil
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	self.inviteGui.Enabled = false
	Audio.setSong(nil)
	Audio.setHushed(false)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
end

function BlockRainView.isOpen(self: BlockRainView): boolean
	return self.phase ~= "closed"
end

-- For the Studio debug bridge.
function BlockRainView.describe(self: BlockRainView): string
	local filled, target = 0, 0
	local rain = self.rain
	if rain then
		for _ in rain.filled do
			filled += 1
		end
		for _ in rain.target do
			target += 1
		end
	end
	return `phase={self.phase} falling={#self.falling} held={if self.held then self.held.color else "none"} filled={filled}/{target} hint={self.hintAt} shadow={self.shadow.GroupTransparency < 1} busy={self.busy} oneMore={self.oneMore.Visible}`
end

-- For the Studio debug bridge: as if the player caught a falling block (made now) and dropped it at (x, y).
function BlockRainView.debugDrop(self: BlockRainView, x: number, y: number): boolean
	if self.phase ~= "rain" or self.busy then
		return false
	end
	self:spawn()
	local drop = self.falling[#self.falling]
	if not drop then
		return false
	end
	self:hold(drop, "keys")
	self:release(x, y)
	return true
end

return BlockRainView
