--!strict
-- The Liminal Lobby (PHASE10): a faded copy of the menu where things are missing or out of place (no buttons, no
-- mascot, the logo slipped down, blocks hanging still), the room washed like an old photo until the ending, with notes on
-- paper scattered across it. A note of a chapter newer than the last visit glows until it is read. Pressing a note
-- opens it on a sheet of its kind (MOCKUP_CH05 A1): a torn scrap for a memory, squared lilac paper for a Development
-- Note, a pale page fading at the corner for an Unsaved one; the house drawing shows only its picture (drawn from its
-- pieces until the image exists).
-- The notes come from the server (ArgState): this view only lays them out.
-- Back: the corner button, Escape or Backspace, the gamepad B button (closing an open note first).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local PieceView = require("./PieceView")
local Theme = require("./Theme")
local create = require("./Create")

export type Note = {
	id: number,
	chapter: number,
	title: string?,
	text: string,
	image: string?,
	drawing: boolean?,
	pieces: { { id: string, cells: { { x: number, y: number } } } }?,
}
-- memory: Chapter 05, the Lobby offers one more game (the Pacifist game).
export type Lobby = { notes: { Note }, seenChapter: number, ended: boolean, memory: boolean? }

local BACK_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
local COLUMNS, ROWS = 5, 4
-- Where the n-th note goes (column, row, tilt), so early notes spread out and a note keeps its spot as more arrive.
local SLOTS = {
	{ 2, 2, -6 },
	{ 4, 1, 5 },
	{ 1, 4, 8 },
	{ 5, 3, -4 },
	{ 3, 3, 3 },
	{ 1, 1, -9 },
	{ 4, 4, 6 },
	{ 2, 4, -3 },
	{ 5, 1, 9 },
	{ 3, 1, -5 },
	{ 1, 2, 4 },
	{ 4, 2, -8 },
	{ 2, 3, 7 },
	{ 5, 4, -6 },
	{ 3, 4, 2 },
	{ 1, 3, -2 },
	{ 5, 2, 6 },
	{ 2, 1, 3 },
	{ 3, 2, -7 },
	{ 4, 3, 5 },
}
-- Still blocks out of place.
local STILL = {
	{ id = "T4_2", x = 0.9, y = 0.18, tilt = 24 },
	{ id = "O2", x = 0.07, y = 0.55, tilt = -14 },
	{ id = "I3_H", x = 0.62, y = 0.9, tilt = 80 },
}
local STILL_CELL = 22
local GLOW_PULSE = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local SHEET_MAX_WIDTH = 440
local DRAWING_SIZE = 200
local GRID_STEP = 16 -- the Development Note's squares
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local SCRAPS = { "NoteScrapA", "NoteScrapB", "NoteScrapC" }
local TAPES = { "#f2b8ca", "#ebd396", "#c5b8eb" } -- a scrap's tape when drawn without its image
local BLINK_SECONDS = 0.55 -- Unsaved's "_"

local LiminalView = {}
LiminalView.__index = LiminalView

export type LiminalView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		wash: Frame,
		sheetGui: ScreenGui,
		board: Frame, -- holds the notes
		back: TextButton,
		play: Frame, -- one more game (Chapter 05); placeholder until the Lobby's mockup
		sheet: Frame,
		sheetNumber: TextLabel,
		sheetTitle: TextLabel,
		sheetText: TextLabel,
		sheetPicture: Frame,
		sheetPaper: ImageLabel, -- a memory's torn scrap
		sheetTape: Frame,
		sheetGrid: Frame, -- the Development Note's squares and margin
		sheetFade: UIGradient, -- the Unsaved page's fading corner
		blinkToken: number,
		cards: { [number]: TextButton }, -- note id -> its paper
		notes: { [number]: Note },
		glows: { [number]: UIStroke }, -- notes still new
		reading: Note?,
		onBack: () -> (),
		onRead: (note: Note) -> (),
		onPlay: () -> (),
		keyConnection: RBXScriptConnection?,
	},
	LiminalView
))

local function label(name: string, font: Font, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local object = create("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		Text = "",
	})
	for key, value in props or {} do
		(object :: any)[key] = value
	end
	return object
end

local function fullScreen(name: string, order: number, children: { Instance }): ScreenGui
	local gui = create("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, -- children draw over their parent, whatever their ZIndex
		Enabled = false,
	}, children)
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it
	return gui
end

function LiminalView.new(
	playerGui: PlayerGui,
	onBack: () -> (),
	onRead: (note: Note) -> (),
	onPlay: () -> ()
): LiminalView
	local colors, fonts = Theme.Colors, Theme.Fonts

	-- The menu's sky with what is left of it: the logo slipped down and faded, a few blocks hanging still.
	local sky = Clay.sky("Fill", true)
	local logo = label("Logo", fonts.Title, 64, colors.Text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.38, 0.72),
		Size = UDim2.fromScale(0.6, 0.2),
		Rotation = -4,
		TextTransparency = 0.82,
		Text = table.concat(Theme.Text.LogoLines, " "),
		Parent = sky,
	})
	logo.TextScaled = true
	for _, still in STILL do
		local piece = Pieces.BY_ID[still.id]
		local frame = PieceView.build(piece)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(still.x, still.y)
		frame.Size = UDim2.fromOffset(piece.width * STILL_CELL, piece.height * STILL_CELL)
		frame.Rotation = still.tilt
		frame.Parent = sky
	end
	-- The old-photo wash over the room (not the notes, whose glow must show), until the ending.
	local wash = create("Frame", {
		Name = "Wash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Faded,
		BackgroundTransparency = Theme.Transparency.Faded,
		BorderSizePixel = 0,
		ZIndex = 2, -- over the sky and what is left on it
	})
	local backdrop = fullScreen("LobbyBackdrop", 10, { sky, wash })

	local back = Clay.iconButton({ name = "Back", image = Theme.Images.Home })
	back.Position = UDim2.fromOffset(12, 12)
	back.Size = UDim2.fromOffset(Theme.MinTouchTarget.X, Theme.MinTouchTarget.Y)
	local play = Clay.button({
		name = "Play",
		text = "Play",
		style = "primary",
		size = UDim2.fromOffset(140, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip),
		textSize = Theme.TextSize.Label,
	})
	play.AnchorPoint = Vector2.new(1, 0)
	play.Position = UDim2.new(1, -12, 0, 12)
	play.Visible = false
	local board = create("Frame", {
		Name = "Notes",
		Position = UDim2.fromOffset(8, 64),
		Size = UDim2.new(1, -16, 1, -72),
		BackgroundTransparency = 1,
	})
	local gui = create("ScreenGui", {
		Name = "Lobby",
		DisplayOrder = 11,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { board, back, play })

	-- An open note: a sheet of paper over a dimmed Lobby; pressing beside it closes it.
	local sheetNumber = label("Number", fonts.Title, 26, colors.Text, {
		LayoutOrder = 1,
		Size = UDim2.new(1, -56, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local sheetTitle = label("Title", fonts.Label, 16, colors.TextMuted, {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local sheetPicture = create("Frame", {
		Name = "Picture",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(DRAWING_SIZE, DRAWING_SIZE),
		BackgroundColor3 = colors.ButtonSecondary,
		BorderSizePixel = 0,
		Visible = false,
	}, { create("UICorner", { CornerRadius = UDim.new(0, 10) }) })
	local sheetText = label("Text", fonts.Body, 20, colors.Text, {
		LayoutOrder = 4,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local sheetPaper = create("ImageLabel", {
		Name = "Paper",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 28, 1, 36),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Visible = false,
	})
	local sheetTape = create("Frame", {
		Name = "Tape",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(80, 20),
		Rotation = -3,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ZIndex = 4,
		Visible = false,
	}, { create("UICorner", { CornerRadius = UDim.new(0, 2) }) })
	local lines: { Instance } = {
		create("Frame", {
			Name = "Margin",
			Position = UDim2.fromOffset(36, 0),
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = Color3.fromHex("#d6a8b8"),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
		}),
	}
	for i = 1, 40 do
		for _, size in { UDim2.new(0, 1, 1, 0), UDim2.new(1, 0, 0, 1) } do
			table.insert(
				lines,
				create("Frame", {
					Position = if size.X.Scale == 0
						then UDim2.fromOffset(i * GRID_STEP, 0)
						else UDim2.fromOffset(0, i * GRID_STEP),
					Size = size,
					BackgroundColor3 = Color3.fromHex("#9186b2"),
					BackgroundTransparency = 0.86,
					BorderSizePixel = 0,
				})
			)
		end
	end
	local sheetGrid = create("Frame", {
		Name = "Grid",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 0,
		Visible = false,
	}, lines)
	local sheetFade = create("UIGradient", {
		Rotation = 58, -- toward the bottom right corner
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 0),
			NumberSequenceKeypoint.new(0.85, 0.3),
			NumberSequenceKeypoint.new(1, 0.65),
		}),
		Enabled = false,
	})
	local close = Clay.iconButton({ name = "Close", image = Theme.Images.Close })
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(Theme.MinTouchTarget.X, Theme.MinTouchTarget.Y)
	close.ZIndex = 5
	local sheet = create("Frame", {
		Name = "Sheet",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0),
		BackgroundColor3 = colors.Paper,
		BorderSizePixel = 0,
		Rotation = -1.5,
		ZIndex = 2, -- over the dim
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 6) }),
		create("UIStroke", { Color = colors.Outline, Thickness = 2, Transparency = 0.6 }),
		create("UISizeConstraint", { MaxSize = Vector2.new(SHEET_MAX_WIDTH, math.huge) }),
		sheetFade,
		sheetPaper,
		sheetGrid,
		sheetTape,
		create("Frame", {
			Name = "Body",
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, {
			create("UIPadding", {
				PaddingTop = UDim.new(0, 16),
				PaddingBottom = UDim.new(0, 22),
				PaddingLeft = UDim.new(0, 22),
				PaddingRight = UDim.new(0, 22),
			}),
			create("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				Padding = UDim.new(0, 10),
			}),
			sheetNumber,
			sheetTitle,
			sheetPicture,
			sheetText,
		}),
		close,
	})
	local dim = create("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Overlay,
		BackgroundTransparency = Theme.Transparency.Overlay,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	})
	local sheetGui = fullScreen("LobbyNote", 13, { dim, sheet }) -- centred and narrower than the screen: clear of notches

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		wash = wash,
		sheetGui = sheetGui,
		board = board,
		back = back,
		play = play,
		sheet = sheet,
		sheetNumber = sheetNumber,
		sheetTitle = sheetTitle,
		sheetText = sheetText,
		sheetPicture = sheetPicture,
		sheetPaper = sheetPaper,
		sheetTape = sheetTape,
		sheetGrid = sheetGrid,
		sheetFade = sheetFade,
		blinkToken = 0,
		cards = {},
		notes = {},
		glows = {},
		reading = nil,
		onBack = onBack,
		onRead = onRead,
		onPlay = onPlay,
		keyConnection = nil,
	}, LiminalView)

	Clay.face(play).Activated:Connect(function()
		if not self.reading then
			self.onPlay()
		end
	end)
	back.Activated:Connect(function()
		self.onBack()
	end)
	close.Activated:Connect(function()
		self:closeNote()
	end)
	dim.Activated:Connect(function()
		self:closeNote()
	end)

	-- The sheet is as tall as its words (not AutomaticSize: its paper, squares and tape fill it by scale).
	local body = sheet:FindFirstChild("Body") :: Frame
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		sheet.Size = UDim2.new(sheet.Size.X, UDim.new(0, body.AbsoluteSize.Y))
	end)

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	sheetGui.Parent = playerGui
	return self
end

local function number(id: number): string
	return string.format("#%02d", id)
end

-- The house drawing from its pieces: flat crayon squares in the pieces' colours on a blue page.
local function drawPieces(picture: Frame, pieces: { { id: string, cells: { { x: number, y: number } } } })
	local side = picture.Size.X.Offset
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, placed in pieces do
		for _, cell in placed.cells do
			minX, minY = math.min(minX, cell.x), math.min(minY, cell.y)
			maxX, maxY = math.max(maxX, cell.x), math.max(maxY, cell.y)
		end
	end
	local span = math.max(maxX - minX, maxY - minY) + 1
	local size = (side - 40) / span
	local left = (side - (maxX - minX + 1) * size) / 2
	local top = (side - (maxY - minY + 1) * size) / 2
	for index, placed in pieces do
		local piece = Pieces.BY_ID[placed.id]
		for _, cell in placed.cells do
			create("Frame", {
				Name = "Crayon",
				Position = UDim2.fromOffset(left + (cell.x - minX) * size + 2, top + (cell.y - minY) * size + 2),
				Size = UDim2.fromOffset(size - 4, size - 4),
				Rotation = ((index * 7 + cell.x * 3 + cell.y) % 7) - 3, -- a child's hand: never quite straight
				BackgroundColor3 = Theme.Colors.Pieces[if piece then piece.color else 1],
				BorderSizePixel = 0,
				Parent = picture,
			}, { create("UICorner", { CornerRadius = UDim.new(0, 3) }) })
		end
	end
end

-- The sheet's paper for `note`'s kind (MOCKUP_CH05 A1).
local function dress(self: LiminalView, note: Note)
	local sheet, stroke = self.sheet, self.sheet:FindFirstChildOfClass("UIStroke") :: UIStroke
	local corner = sheet:FindFirstChildOfClass("UICorner") :: UICorner
	local padding = (sheet:FindFirstChild("Body") :: Frame):FindFirstChildOfClass("UIPadding") :: UIPadding
	local tv = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local kind = if note.drawing
		then "drawing"
		elseif note.title == "Development Note" then "dev"
		elseif note.title == "Unsaved" then "unsaved"
		else "scrap"
	local scrap = SCRAPS[(note.id - 1) % #SCRAPS + 1]
	local scrapImage = if kind == "scrap" then Theme.Images[scrap] else ""
	self.blinkToken += 1

	sheet.Rotation = if kind == "dev" then 0.8 elseif kind == "unsaved" then -0.6 else -1.5
	sheet.BackgroundTransparency = if scrapImage ~= "" then 1 else 0
	sheet.BackgroundColor3 = Color3.fromHex(if kind == "dev"
		then "#f3f0f8"
		elseif kind == "unsaved" then "#f6efec"
		elseif kind == "drawing" then "#fffdf8"
		elseif note.chapter >= 6 then "#fffbf0" -- after the ending the paper is warm again
		else "#f8eed9")
	stroke.Enabled = scrapImage == ""
	stroke.Color =
		Color3.fromHex(if kind == "dev" then "#695d80" elseif kind == "drawing" then "#dfd3c3" else "#8b7a84")
	stroke.Thickness = if kind == "drawing" then 3 else 2
	stroke.Transparency = if kind == "unsaved" then 0.25 elseif kind == "scrap" then 0.6 else 0
	corner.CornerRadius = UDim.new(0, if kind == "scrap" then 4 else 14)
	self.sheetPaper.Visible = scrapImage ~= ""
	self.sheetPaper.Image = scrapImage
	self.sheetGrid.Visible = kind == "dev"
	self.sheetFade.Enabled = kind == "unsaved"
	self.sheetTape.Visible = kind == "drawing" or (kind == "scrap" and scrapImage == "")
	self.sheetTape.BackgroundColor3 =
		Color3.fromHex(if kind == "drawing" then "#c9b6f2" else TAPES[(note.id - 1) % #TAPES + 1])
	-- the number line sits beside the close button (10 to 54 px), the text starts below it
	padding.PaddingTop = UDim.new(0, if scrapImage ~= "" then 30 elseif kind == "drawing" then 10 else 22)
	padding.PaddingLeft = UDim.new(0, if kind == "dev" then 46 elseif kind == "drawing" then 10 else 22)
	padding.PaddingRight = UDim.new(0, if kind == "drawing" then 10 else 22)
	padding.PaddingBottom = UDim.new(0, if kind == "drawing" then 10 else 22)

	-- The number line: "#01"; "#19 · DEVELOPMENT NOTE" on a tag; "#33 · Unsaved_" with the "_" blinking.
	local numberLabel = self.sheetNumber
	numberLabel.Visible = kind ~= "drawing"
	numberLabel.FontFace = MONO
	numberLabel.TextSize = if tv then 24 else 14
	numberLabel.BackgroundTransparency = if kind == "dev" then 0 else 1
	numberLabel.BackgroundColor3 = Color3.fromHex("#e4ddf2")
	numberLabel.Size = if kind == "dev" then UDim2.fromOffset(0, 24) else UDim2.new(1, 0, 0, 24)
	numberLabel.AutomaticSize = if kind == "dev" then Enum.AutomaticSize.X else Enum.AutomaticSize.None
	numberLabel.TextColor3 =
		Color3.fromHex(if kind == "dev" then "#59497a" elseif kind == "unsaved" then "#8a7180" else "#8f7a6d")
	local tag = numberLabel:FindFirstChild("Tag")
	if kind == "dev" and not tag then
		create(
			"UIPadding",
			{ Name = "Tag", PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = numberLabel }
		)
		create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = numberLabel })
	elseif kind ~= "dev" and tag then
		tag:Destroy();
		(numberLabel:FindFirstChildOfClass("UICorner") :: UICorner):Destroy()
	end
	local base = number(note.id)
	if kind == "dev" then
		numberLabel.Text = base .. " · DEVELOPMENT NOTE"
	elseif kind == "unsaved" then
		numberLabel.Text = base .. " · Unsaved_"
		if not GuiService.ReducedMotionEnabled then
			local token = self.blinkToken
			task.spawn(function()
				local on = true
				while self.blinkToken == token do
					task.wait(BLINK_SECONDS)
					on = not on
					if self.blinkToken == token then
						numberLabel.Text = base .. " · Unsaved" .. if on then "_" else " "
					end
				end
			end)
		end
	else
		numberLabel.Text = base
	end
	self.sheetTitle.Visible = false -- the title is on the number line

	local text = self.sheetText
	text.Visible = kind ~= "drawing" -- the drawing has no words
	text.Text = note.text
	text.TextSize = if tv then 24 else 18
	text.LineHeight = 1.2
	text.FontFace = if kind == "dev"
		then MONO
		elseif kind == "unsaved" then Font.new(
			Theme.Fonts.Body.Family,
			Enum.FontWeight.Bold,
			Enum.FontStyle.Italic
		)
		else Theme.Fonts.Body
	text.TextColor3 =
		Color3.fromHex(if kind == "dev" then "#453c54" elseif kind == "unsaved" then "#52434f" else "#4e3d4a")

	local size = if kind == "drawing" then (if tv then 360 else 330) else DRAWING_SIZE
	self.sheetPicture.Size = UDim2.fromOffset(size, size)
	local height = (sheet:FindFirstChild("Body") :: Frame).AbsoluteSize.Y
	sheet.Size = if kind == "drawing" then UDim2.fromOffset(size + 20, height) else UDim2.new(0.9, 0, 0, height)
end

function LiminalView.openNote(self: LiminalView, note: Note)
	self.reading = note
	dress(self, note)
	local picture = self.sheetPicture
	picture:ClearAllChildren()
	create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = picture })
	local image, pieces = note.image, note.pieces
	picture.Visible = (image ~= nil and image ~= "") or pieces ~= nil
	if image and image ~= "" then
		create("ImageLabel", {
			Name = "Image",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = image,
			Parent = picture,
		})
	elseif pieces then
		drawPieces(picture, pieces)
	end
	local glow = self.glows[note.id]
	if glow then
		glow:Destroy() -- its pulse goes with it
		self.glows[note.id] = nil
	end
	Audio.play("open")
	self.sheetGui.Enabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.sheet:FindFirstChild("Close") :: GuiObject
	end
	self.onRead(note)
end

function LiminalView.closeNote(self: LiminalView)
	local note = self.reading
	if not note then
		return
	end
	self.reading = nil
	self.blinkToken += 1
	self.sheetGui.Enabled = false
	local card = self.cards[note.id]
	if card and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = card
	end
end

-- Lays out `lobby`'s notes and shows the Lobby.
function LiminalView.open(self: LiminalView, lobby: Lobby)
	self.board:ClearAllChildren()
	self.cards, self.notes, self.glows = {}, {}, {}
	for index, note in lobby.notes do
		local slot = SLOTS[(index - 1) % #SLOTS + 1]
		local card = create("TextButton", {
			Name = number(note.id),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(
				(slot[1] - 0.5 + ((index * 37) % 9 - 4) * 0.05) / COLUMNS, -- off the grid a little, the same every time
				(slot[2] - 0.5 + ((index * 53) % 9 - 4) * 0.04) / ROWS
			),
			Size = UDim2.fromScale(0.7 / COLUMNS, 0.7 / ROWS),
			Rotation = slot[3],
			BackgroundColor3 = Theme.Colors.Paper,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			FontFace = Theme.Fonts.Title,
			TextSize = 20,
			TextColor3 = Theme.Colors.Text,
			Text = number(note.id),
			Parent = self.board,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 4) }),
			create("UIStroke", {
				Name = "Edge",
				Color = Theme.Colors.Outline,
				Thickness = 1.5,
				Transparency = 0.6,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			create("UIAspectRatioConstraint", { AspectRatio = 0.85 }),
			create("UISizeConstraint", {
				MinSize = Theme.MinTouchTarget + Vector2.new(8, 8),
				MaxSize = Vector2.new(110, 130),
			}),
		})
		card.Activated:Connect(function()
			if not self.reading then
				self:openNote(note)
			end
		end)
		self.cards[note.id] = card
		self.notes[note.id] = note
		if note.chapter > lobby.seenChapter then -- new since the last visit: it glows until read
			local glow = create("UIStroke", {
				Name = "Glow",
				Color = Theme.Colors.Reward,
				Thickness = 4,
				Transparency = 0,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = card,
			})
			self.glows[note.id] = glow
			if not GuiService.ReducedMotionEnabled then
				TweenService:Create(glow, GLOW_PULSE, { Transparency = 0.6 }):Play()
			end
		end
	end
	self.wash.Visible = not lobby.ended -- after the ending the colours come back
	self.play.Visible = lobby.memory == true
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		local first = lobby.notes[1]
		GuiService.SelectedObject = if first then self.cards[first.id] else self.back
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or not BACK_KEYS[input.KeyCode] then
				return
			end
			if self.reading then
				self:closeNote()
			else
				self.onBack()
			end
		end)
	end
end

function LiminalView.close(self: LiminalView)
	self.reading = nil
	self.blinkToken += 1
	self.sheetGui.Enabled = false
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	local selected = GuiService.SelectedObject
	if selected and (selected:IsDescendantOf(self.gui) or selected:IsDescendantOf(self.sheetGui)) then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

function LiminalView.isOpen(self: LiminalView): boolean
	return self.gui.Enabled
end

-- For the Studio debug bridge.
function LiminalView.describe(self: LiminalView): string
	local notes, glowing = {}, {}
	for id in self.cards do
		table.insert(notes, id)
	end
	for id in self.glows do
		table.insert(glowing, id)
	end
	table.sort(notes)
	table.sort(glowing)
	local reading = self.reading
	return `open={self:isOpen()} washed={self.wash.Visible} notes={table.concat(notes, ",")} new={table.concat(
		glowing,
		","
	)} reading={if reading then reading.id else "none"}`
end

-- For the Studio debug bridge: as if the player pressed note `id`.
function LiminalView.press(self: LiminalView, id: number): boolean
	local note = self.notes[id]
	if not note or self.reading or not self:isOpen() then
		return false
	end
	self:openNote(note)
	return true
end

return LiminalView
