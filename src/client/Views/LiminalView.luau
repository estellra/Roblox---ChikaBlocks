--!strict
-- The Liminal Lobby (PHASE10, MOCKUP_CH05 B1): the main menu itself, forgotten and worn by time. It is a second
-- MenuView that open() wears down by the chapter (2 to 5): the sky fades, the buttons bleach, lose their lip and lean a
-- little, letters of the logo slip and lose a few pixels, the pills forget their numbers, the tagline fades. Every
-- button still presses but lost its use: "Wake up" (where Support us was) goes back to the menu, the mode buttons
-- answer with a quiet line, Cosmetic does nothing, and Play only works in Chapter 05, where it glows warm (the
-- Pacifist game). Small things happen while it is open (not with Reduce Motion): the mascot blinks out for a frame, a
-- pink block and "Waiting for ████" show beside it, a second pointer drifts and fades, pale blocks fall and some break
-- up on the way. After the ending the fading goes and the sky is warm again; Play stays dim.
-- "?" asks "Do you want to remember?" in words floating over the darkened room (it glows while a note is new). Yes
-- goes into the memory: a pitch-black screen where the notes lie on paper, seen only by the light of a small ember
-- that follows the pointer (a finger on a phone, the left stick on a gamepad). Where the ember passed stays lit for a
-- moment, then goes dark again (MemoryLight). A note of a chapter newer than the last visit gives off a faint spark
-- until it is read. Pressing a lit note (A on a gamepad: the nearest lit one) opens it on a sheet of its kind
-- (MOCKUP_CH05 A1): a torn scrap for a memory, squared lilac paper for a Development Note, a pale page fading at the
-- corner for an Unsaved one; the house drawing shows only its picture (drawn from its pieces until the image exists).
-- The notes and the Lobby's words come from the server (ArgState): this view only lays them out.
-- Back: Escape or Backspace, the gamepad B button, closing the question, a note, then the memory first ("Wake up" in
-- the memory's corner goes back to the room, the room's "Wake up" to the menu).
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Audio = require("../Util/Audio")
local MemoryLight = require("../Util/MemoryLight")
local Clay = require("./Clay")
local Format = require("./Format")
local MenuView = require("./LobbyMenuView") -- the old menu, not the new one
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
-- The Lobby's words (ArgContent.LOBBY on the server).
export type LobbyText = {
	help: string,
	ranked: string,
	coop: string,
	leaderboard: string,
	taglines: { string },
	title: string,
	waiting: string,
}
-- memory: Chapter 05, the Lobby offers one more game (the Pacifist game).
export type Lobby = {
	notes: { Note },
	seenChapter: number,
	ended: boolean,
	memory: boolean?,
	chapter: number?,
	text: LobbyText?,
}

local BACK_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
local TILTS = { -6, 5, 8, -4, 3, -9, 6, -3, 9, -5, 4, -8, 7, -6, 2, -2, 6, 3, -7, 5 } -- the n-th note's tilt
local NOTE_HEIGHT = { 52, 76 } -- pixels, from the screen's short side; a note is 0.85 as wide
local GLOW_PULSE = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local SHEET_MAX_WIDTH = 440
local DRAWING_SIZE = 200
local GRID_STEP = 16 -- the Development Note's squares
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local SCRAPS = { "NoteScrapA", "NoteScrapB", "NoteScrapC" }
local TAPES = { "#f2b8ca", "#ebd396", "#c5b8eb" } -- a scrap's tape when drawn without its image
local BLINK_SECONDS = 0.55 -- Unsaved's "_"
-- A logo letter's missing pixel shows the sky behind it: the faded one, or after the ending the clear one (about the
-- logo's height on the sky's gradient).
local FADED_CHIP = Color3.fromHex("#dcd9dc")
local ENDED_CHIP = Theme.Colors.Background:Lerp(Theme.Colors.SkyBottom, 0.4)

-- The room, from the preview (ch05_revised_preview.html, tab 2).
local FADED_SKY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#c6d8e4")),
	ColorSequenceKeypoint.new(0.52, Color3.fromHex("#dcd9dc")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#e8dad9")),
})
-- A button's face and lip, fresh (Chapter 02) and worn (from Chapter 03), its lean, and where its stain sits.
type Wear = { fresh: { string }, worn: { string }, lean: number, stain: Vector2 }
local WEAR: { [string]: Wear } = {
	Play = {
		fresh = { "#f2b5c8", "#d48ea4" },
		worn = { "#dfc5cd", "#bfa5ad" },
		lean = -0.4,
		stain = Vector2.new(0.88, 0.82),
	},
	Ranked = {
		fresh = { "#f2d894", "#d1b56b" },
		worn = { "#e3d8bc", "#c4b89c" },
		lean = 1,
		stain = Vector2.new(0.15, 0.2),
	},
	Coop = {
		fresh = { "#b8daf2", "#86b2d1" },
		worn = { "#c8d6df", "#a7b6c0" },
		lean = -1.2,
		stain = Vector2.new(0.85, 0.75),
	},
	Leaderboard = {
		fresh = { "#b8daf2", "#86b2d1" },
		worn = { "#c9d4dc", "#a9b5be" },
		lean = 0.8,
		stain = Vector2.new(0.18, 0.82),
	},
	Wardrobe = {
		fresh = { "#dcd2f2", "#b1a2d4" },
		worn = { "#d7d1de", "#bab3c2" },
		lean = -0.9,
		stain = Vector2.new(0.82, 0.24),
	},
}
-- Each letter's slip (x, y in pixels at a 48 px logo, degrees), by line, and the letters missing pixels from a chapter.
local SLIPS = {
	{ { 0, 0, 0 }, { 0, 1.5, -2 }, { 0, -1, 1 }, { 1, 2.5, -3 }, { -1, 1, 2 } },
	{ { 0, 0, -1 }, { 0, 2, 2 }, { -1, -1.5, -2 }, { 1, 2.5, 3 }, { 0, -1, -2 }, { 1, 3, 4 } },
}
local CHIPS: { { [number]: number } } = { { [2] = 2, [4] = 2 }, { [3] = 2, [6] = 3, [1] = 4 } }
local FALLING = {
	{ "#f0c4d2", "#d196a9" },
	{ "#cfc2eb", "#a594cc" },
	{ "#b5d5ea", "#86adc9" },
	{ "#ecdba6", "#ccb67a" },
	{
		"#bfe0ca",
		"#8eb89c",
	},
}
local FALL_SPEED = { 21, 48 } -- pixels a second
local FALL_SPAWN_SECONDS = 0.7
local GLITCH = Color3.fromHex("#857f93")
local MOMENT_SECONDS = 3.8 -- how often the mascot may blink out or have company
local PHANTOM_SECONDS = 6.5
local PHANTOM_TRACKS =
	{ { Vector2.new(0.12, 0.22), Vector2.new(0.31, 0.62) }, { Vector2.new(0.82, 0.24), Vector2.new(0.64, 0.48) } }
local AWAKE_PULSE = TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
-- The memory (PHASE10): the ember's light, as rings from the outside in (diameter as a share of the light's, opacity),
-- from deep orange to pale gold, like the menu's fireflies; what a trail spot keeps of it; the small hot core.
local EMBER_RINGS = {
	{ 1, 0.025 },
	{ 0.9, 0.03 },
	{ 0.8, 0.035 },
	{ 0.7, 0.045 },
	{ 0.6, 0.055 },
	{ 0.5, 0.065 },
	{ 0.4, 0.08 },
	{ 0.3, 0.1 },
	{ 0.21, 0.13 },
	{ 0.13, 0.18 },
}
local TRAIL_RINGS = { { 1, 0.05 }, { 0.62, 0.08 }, { 0.32, 0.11 } }
local CORE_RINGS = { { 1, 0.22 }, { 0.55, 0.45 } }
local EMBER_OUTER, EMBER_INNER = Color3.fromHex("#ff8a33"), Color3.fromHex("#ffd99a")
local EMBER_RADIUS = 0.15 -- the light's reach, as a share of the screen's short side
local LIT = 0.3 -- how lit a note must be to be pressed
local STICK_SPEED = 0.8 -- short sides a second, the left stick fully pushed
local STICK_DEADZONE = 0.2
local SPARK_SECONDS = 0.16

local LiminalView = {}
LiminalView.__index = LiminalView

type Letter = { label: TextLabel, line: number, index: number, chip: Frame, stroke: UIStroke? }

export type LiminalView = typeof(setmetatable(
	{} :: {
		room: MenuView.MenuView, -- the menu the Lobby is made of
		wakeRoot: Frame,
		helpRoot: Frame,
		hero: Frame,
		letters: { Letter },
		wash: Frame,
		falling: Frame, -- the pale blocks falling on the sky
		company: Frame, -- the pink block beside the mascot
		waiting: TextLabel,
		phantom: ImageLabel,
		glow: Frame, -- behind Play, in Chapter 05
		glowTween: Tween?,
		helpGlow: Frame, -- behind "?", while a note is new
		gui: ScreenGui, -- over the room: the drifting pointer
		sheetGui: ScreenGui,
		board: Frame, -- holds the notes, in the memory
		askGui: ScreenGui, -- "Do you want to remember?"
		askDim: TextButton,
		askText: TextLabel,
		askYes: TextButton,
		askNo: TextButton,
		asking: boolean,
		darkGui: ScreenGui, -- the memory's black and the light on it, under the notes
		dark: TextButton,
		trailLayer: Frame,
		emberGlow: Frame,
		memoryGui: ScreenGui, -- the notes, the ember's core and its sparks, the way out
		ember: Frame,
		sparks: Frame,
		memoryWake: TextButton,
		remembering: boolean,
		light: Vector2, -- where the ember is, in GUI space
		radius: number, -- its reach this frame, in pixels
		trail: MemoryLight.Trail,
		ghosts: { [MemoryLight.Point]: Frame }, -- a trail spot's glow
		lit: { [number]: number }, -- note id -> how lit its middle is
		shades: { [number]: { gradient: UIGradient, last: Vector3 } }, -- note id -> its darkness, as last set
		stick: Vector2,
		sparkAt: number,
		memoryConnections: { RBXScriptConnection },
		dialogGui: ScreenGui, -- a button's quiet line
		dialogTitle: TextLabel,
		dialogText: TextLabel,
		dialogClose: TextButton,
		sheet: Frame,
		sheetNumber: TextLabel,
		sheetTitle: TextLabel,
		sheetText: TextLabel,
		sheetPicture: Frame,
		sheetPaper: ImageLabel, -- a memory's torn scrap
		sheetTape: Frame,
		sheetGrid: CanvasGroup, -- the Development Note's squares and margin
		sheetFade: UIGradient, -- the Unsaved page's fading corner
		blinkToken: number,
		liveToken: number, -- the little things that happen while the Lobby is open
		stage: number, -- how worn the room is: the chapter, 2 to 5
		ended: boolean,
		memory: boolean,
		text: LobbyText?,
		order: { number }, -- note ids, as laid out
		placing: boolean,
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

-- Paints a Clay button's face, lip, text and outline.
local function paint(root: Frame, face: string, lip: string, text: string, edge: string)
	local faceButton = Clay.face(root)
	local lipFrame = root:FindFirstChild("Lip") :: Frame
	faceButton.BackgroundColor3 = Color3.fromHex(face)
	faceButton.TextColor3 = Color3.fromHex(text)
	lipFrame.BackgroundColor3 = Color3.fromHex(lip)
	for _, part in { faceButton :: GuiObject, lipFrame } do
		local stroke = part:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.fromHex(edge)
		end
	end
end

-- How much of a button's lip still shows (pixels) and how see-through it is.
local function setLip(root: Frame, shown: number, fade: number)
	local face = Clay.face(root)
	local lipFrame = root:FindFirstChild("Lip") :: Frame
	lipFrame.Position = UDim2.fromOffset(0, shown) -- its bottom edge then sits `shown` pixels under the face
	face.BackgroundTransparency = fade
	face.TextTransparency = fade
	lipFrame.BackgroundTransparency = fade
	for _, part in { face :: GuiObject, lipFrame } do
		local stroke = part:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = fade
		end
	end
end

-- Logo letters one by one, so each can slip (see wear).
local function spell(parent: Instance, line: number, word: string, color: Color3, outlined: boolean): { Letter }
	local letters = {}
	local frame = create("Frame", {
		Name = "Worn" .. word,
		LayoutOrder = line,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	for index = 1, #word do
		local holder = create("Frame", {
			Name = tostring(index),
			LayoutOrder = index,
			Size = UDim2.fromScale(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Parent = frame,
		})
		local letter = label("Letter", Theme.Fonts.Title, 72, color, {
			Size = UDim2.fromScale(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			Text = string.sub(word, index, index),
			Parent = holder,
		})
		local stroke = if outlined
			then create("UIStroke", {
				Color = Theme.Colors.Outline,
				Thickness = 5,
				LineJoinMode = Enum.LineJoinMode.Round,
				Parent = letter,
			})
			else nil
		local chip = create("Frame", {
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.68, 0.52), -- on the stroke of the letter, below the line's top padding
			BackgroundColor3 = FADED_CHIP,
			BorderSizePixel = 0,
			Visible = false,
			Parent = letter,
		})
		table.insert(letters, { label = letter, line = line, index = index, chip = chip, stroke = stroke })
	end
	return letters
end

-- A scrap's paper is its image. Until the image has loaded the sheet keeps a plain paper colour, so the words never
-- float on nothing.
local function paperUp(self: LiminalView)
	local paper = self.sheetPaper
	local loaded = ContentProvider:GetAssetFetchStatus(paper.Image) == Enum.AssetFetchStatus.Success
	self.sheet.BackgroundTransparency = if paper.Visible and loaded then 1 else 0
end

function LiminalView.new(
	playerGui: PlayerGui,
	onBack: () -> (),
	onRead: (note: Note) -> (),
	onPlay: () -> ()
): LiminalView
	local colors, fonts = Theme.Colors, Theme.Fonts
	local lip = Theme.Spacing.ButtonLip

	-- The room: the menu, worn down by open(). Its guis take the Lobby's names (the real menu is hidden meanwhile).
	local me: LiminalView? = nil
	local function say(title: string, key: string): () -> ()
		return function()
			if me then
				me:say(title, key)
			end
		end
	end
	local room = MenuView.new(
		playerGui,
		function()
			local view = me
			if view and view.memory and not view.reading and not view.dialogGui.Enabled then
				view.onPlay()
			end
		end,
		say("Leaderboard", "leaderboard"),
		function()
			if me then
				me:ask()
			end
		end,
		function()
			if me and not me.dialogGui.Enabled then
				me.onBack()
			end
		end,
		say("Co-op", "coop"),
		say("Ranked", "ranked"),
		function() end,
		function() end,
		function() end
	)
	room.backdrop.Name = "LobbyBackdrop"
	room.gui.Name = "Lobby"
	room:setReady(0, 1, nil) -- its buttons answer from the start; open() writes the pills
	room:setModes(true, true)
	room.codesRoot.Visible = false
	room.settingsButton.Visible = false
	for _, frame in room.floaterFrames do
		frame.Visible = false -- pale blocks fall instead (see fall)
	end
	local wakeRoot = room.supportButton.Parent :: Frame
	paint(wakeRoot, "#cedde6", "#9db1be", "#4b5763", "#746c73")
	local helpRoot = room.helpButton.Parent :: Frame
	helpRoot.Size = UDim2.fromOffset(44, 44 + lip)
	room.helpButton.Text = "?"
	paint(helpRoot, "#f3ede0", "#d6cbb7", "#665c63", "#7c7178")
	for _, corner in helpRoot:GetDescendants() do
		if corner:IsA("UICorner") then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
	end
	local helpGlow = create("Frame", {
		Name = "Remember",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -lip / 2),
		Size = UDim2.new(1, 12, 1, 12 - lip),
		BackgroundColor3 = Theme.Colors.Reward,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 0,
		Visible = false,
		Parent = helpRoot,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	if not GuiService.ReducedMotionEnabled then
		TweenService:Create(helpGlow, GLOW_PULSE, { BackgroundTransparency = 0.15 }):Play()
	end
	room.wardrobeButton.Text = "Cosmetic"
	local hero = room.main:FindFirstChild("Hero") :: Frame
	room.logoTop.Visible = false
	room.logoBottom.Visible = false
	local logo = room.logoTop.Parent :: Frame
	local letters = spell(logo, 1, Theme.Text.LogoLines[1], colors.Text, false)
	for _, letter in spell(logo, 2, Theme.Text.LogoLines[2], colors.Button, true) do
		table.insert(letters, letter)
	end

	local wash = create("Frame", {
		Name = "Wash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = room.sky,
	}, { create("UIGradient", { Color = FADED_SKY, Rotation = 90 }) })
	local falling = create("Frame", {
		Name = "Falling",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 6,
		Parent = room.sky,
	})
	local company = create("Frame", {
		Name = "Company",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(1, 6, 1, -8),
		Size = UDim2.fromScale(0.36, 0.36),
		BackgroundColor3 = Color3.fromHex("#ffb3c9"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = room.mascot,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
		create("UIStroke", { Color = Color3.fromHex("#e57fa0"), Thickness = 2, Transparency = 1 }),
	})
	local waiting = label("Waiting", MONO, 12, Color3.fromHex("#5b4d5a"), {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 6),
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Color3.fromHex("#f7f0e4"),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Visible = false,
		Parent = company,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = waiting })
	create("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), Parent = waiting })
	local playRoot = room.playButton.Parent :: Frame
	local glow = create("Frame", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -lip / 2),
		Size = UDim2.new(1, 12, 1, 12 - lip),
		BackgroundColor3 = Color3.fromHex("#ffd36e"),
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		ZIndex = 0,
		Visible = false,
		Parent = playRoot,
	}, { create("UICorner", { CornerRadius = Theme.Radius.Button + UDim.new(0, 6) }) })

	local phantom = create("ImageLabel", {
		Name = "Phantom",
		AnchorPoint = Vector2.new(0.27, 0.22), -- the cursor's hotspot (35, 28 of 128)
		Size = UDim2.fromOffset(36, 36),
		BackgroundTransparency = 1,
		Image = Theme.Images.CursorIdle,
		ImageTransparency = 1,
		Visible = false,
		ZIndex = 10,
	})
	local gui = create("ScreenGui", {
		Name = "LobbyNotes",
		DisplayOrder = 12, -- over the room, which has the menu's orders
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { phantom })

	-- "Do you want to remember?": words floating over the room as it darkens, no card.
	local askDim = create("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	})
	local askText = label("Question", fonts.Title, 34, Color3.fromHex("#f3ebf0"), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromScale(0.9, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextTransparency = 1,
	})
	local function answer(name: string, order: number): TextButton
		return create("TextButton", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.fromOffset(110, Theme.MinTouchTarget.Y),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			FontFace = fonts.Label,
			TextSize = 24,
			TextColor3 = Color3.fromHex("#f3ebf0"),
			TextTransparency = 1,
			Text = name,
		})
	end
	local askYes, askNo = answer("Yes", 1), answer("No", 2)
	local askGui = fullScreen("LobbyAsk", 14, {
		askDim,
		askText,
		create("Frame", {
			Name = "Answers",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.48, 24),
			Size = UDim2.fromOffset(260, Theme.MinTouchTarget.Y),
			BackgroundTransparency = 1,
		}, {
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 40),
			}),
			askYes,
			askNo,
		}),
	})

	-- The memory: pitch black, the ember's light and the glow it leaves under the notes; the notes, the ember's core,
	-- its sparks and the way out over them.
	local function rings(name: string, list: { { number } }, outer: Color3, inner: Color3, z: number): Frame
		local frame = create("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = z,
		})
		for index, ring in list do
			create("Frame", {
				Name = tostring(index),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(ring[1], ring[1]),
				BackgroundColor3 = outer:Lerp(inner, (index - 1) / math.max(#list - 1, 1)),
				BackgroundTransparency = 1 - ring[2],
				BorderSizePixel = 0,
				ZIndex = z,
				Parent = frame,
			}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end
		return frame
	end
	local dark = create("TextButton", { -- a button, so nothing under the memory takes a press
		Name = "Black",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	})
	local trailLayer = create("Frame", { Name = "Trail", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local emberGlow = rings("Light", EMBER_RINGS, EMBER_OUTER, EMBER_INNER, 2)
	local darkGui = fullScreen("LobbyDark", 15, { dark, trailLayer, emberGlow })
	local board = create("Frame", {
		Name = "Notes",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	})
	local sparks = create("Frame", { Name = "Sparks", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local ember = rings("Ember", CORE_RINGS, EMBER_OUTER, EMBER_INNER, 3)
	ember.Size = UDim2.fromOffset(28, 28)
	create("Frame", {
		Name = "Core",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(7, 7),
		BackgroundColor3 = Color3.fromHex("#fff4d8"),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = ember,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local memoryWake = create("TextButton", {
		Name = "Wake",
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(130, Theme.MinTouchTarget.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		FontFace = fonts.Label,
		TextSize = 17,
		TextColor3 = Color3.fromHex("#d9cfd6"),
		TextTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Wake up",
		ZIndex = 4,
	})
	local memoryGui = create("ScreenGui", {
		Name = "LobbyMemory",
		DisplayOrder = 16,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- the notes and the way out keep clear of notches
		Enabled = false,
	}, { board, sparks, ember, memoryWake })

	-- A button's quiet line: a small card over a dimmed room.
	local dialogTitle = label("Title", fonts.Label, 13, Color3.fromHex("#8c7b88"), {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 16),
	})
	local dialogText = label("Text", fonts.Label, 18, Color3.fromHex("#4e3d4a"), {
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LineHeight = 1.2,
	})
	local dialogClose = create("TextButton", {
		Name = "Close",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(96, Theme.MinTouchTarget.Y),
		BackgroundColor3 = Color3.fromHex("#ebe2d3"),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = fonts.Label,
		TextSize = 18,
		TextColor3 = Color3.fromHex("#4e3d4a"),
		Text = "...",
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 12) }),
		create("UIStroke", {
			Color = Color3.fromHex("#5b4d5a"),
			Thickness = 2,
			Transparency = 0.4,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
	local dialogCard = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromHex("#faf3e6"),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 16) }),
		create("UIStroke", { Color = Color3.fromHex("#5b4d5a"), Thickness = 2.5 }),
		create("UISizeConstraint", { MaxSize = Vector2.new(384, math.huge) }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 20),
			PaddingBottom = UDim.new(0, 20),
			PaddingLeft = UDim.new(0, 20),
			PaddingRight = UDim.new(0, 20),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),
		dialogTitle,
		dialogText,
		dialogClose,
	})
	local dialogDim = create("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#2a222b"),
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	})
	local dialogGui = fullScreen("LobbyDialog", 14, { dialogDim, dialogCard })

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
		-- The square scrap on a wide sheet: its torn edges, corners and tape keep their shape, only the middle stretches.
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(70, 100, 442, 455), -- the bottom slice is only the torn strip
		SliceScale = 0.45,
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
	table.insert(lines, create("UICorner", { CornerRadius = UDim.new(0, 14) })) -- the Development Note's corners
	local sheetGrid = create("CanvasGroup", { -- the sheet is tilted: only a CanvasGroup keeps the squares on it
		Name = "Grid",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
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
	local sheetGui = fullScreen("LobbyNote", 17, { dim, sheet }) -- over the memory; narrower than the screen: clear of notches

	local self = setmetatable({
		room = room,
		wakeRoot = wakeRoot,
		helpRoot = helpRoot,
		hero = hero,
		letters = letters,
		wash = wash,
		falling = falling,
		company = company,
		waiting = waiting,
		phantom = phantom,
		glow = glow,
		glowTween = nil,
		helpGlow = helpGlow,
		gui = gui,
		sheetGui = sheetGui,
		board = board,
		askGui = askGui,
		askDim = askDim,
		askText = askText,
		askYes = askYes,
		askNo = askNo,
		asking = false,
		darkGui = darkGui,
		dark = dark,
		trailLayer = trailLayer,
		emberGlow = emberGlow,
		memoryGui = memoryGui,
		ember = ember,
		sparks = sparks,
		memoryWake = memoryWake,
		remembering = false,
		light = Vector2.zero,
		radius = 100,
		trail = MemoryLight.new(),
		ghosts = {},
		lit = {},
		shades = {},
		stick = Vector2.zero,
		sparkAt = 0,
		memoryConnections = {},
		dialogGui = dialogGui,
		dialogTitle = dialogTitle,
		dialogText = dialogText,
		dialogClose = dialogClose,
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
		liveToken = 0,
		stage = 2,
		ended = false,
		memory = false,
		text = nil,
		order = {},
		placing = false,
		cards = {},
		notes = {},
		glows = {},
		reading = nil,
		onBack = onBack,
		onRead = onRead,
		onPlay = onPlay,
		keyConnection = nil,
	}, LiminalView)
	me = self

	for _, scrap in SCRAPS do -- ImageLabel.IsLoaded doesn't signal reliably
		ContentProvider:GetAssetFetchStatusChangedSignal(Theme.Images[scrap]):Connect(function()
			paperUp(self)
		end)
	end
	close.Activated:Connect(function()
		self:closeNote()
	end)
	dim.Activated:Connect(function()
		self:closeNote()
	end)
	dialogClose.Activated:Connect(function()
		self:hush()
	end)
	dialogDim.Activated:Connect(function()
		self:hush()
	end)
	askYes.Activated:Connect(function()
		self:answer(true)
	end)
	askNo.Activated:Connect(function()
		self:answer(false)
	end)
	askDim.Activated:Connect(function()
		self:answer(false)
	end)
	memoryWake.Activated:Connect(function()
		if not self.reading then
			self:forget()
		end
	end)

	-- The sheet is as tall as its words (not AutomaticSize: its paper, squares and tape fill it by scale).
	local body = sheet:FindFirstChild("Body") :: Frame
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		sheet.Size = UDim2.new(sheet.Size.X, UDim.new(0, body.AbsoluteSize.Y))
	end)
	-- The notes follow the screen's size; the letters follow the logo's.
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:placeNotesSoon()
	end)
	room.logoTop:GetPropertyChangedSignal("TextSize"):Connect(function()
		self:slipLetters()
	end)

	gui.Parent = playerGui
	sheetGui.Parent = playerGui
	dialogGui.Parent = playerGui
	askGui.Parent = playerGui
	darkGui.Parent = playerGui
	memoryGui.Parent = playerGui
	self:slipLetters()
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
	paperUp(self)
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
		glow:Destroy()
		self.glows[note.id] = nil
		local card = self.cards[note.id]
		local spark = card and card:FindFirstChild("Spark")
		if spark then
			spark:Destroy()
		end
		self.helpGlow.Visible = next(self.glows) ~= nil
	end
	Audio.play("open")
	UserInputService.MouseIconEnabled = true -- the sheet is pressed with the real pointer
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
	if self.remembering then
		UserInputService.MouseIconEnabled = false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.sheetGui) then
			GuiService.SelectedObject = nil -- the stick moves the ember again
		end
	end
end

-- Sets each logo letter's slip and missing pixels for the stage, at the logo's current size.
function LiminalView.slipLetters(self: LiminalView)
	local size = self.room.logoTop.TextSize
	local stage = self.stage
	local scale = math.min(stage, 4) * 0.55 * size / 48 -- the preview's slips are at a 48 px logo
	local chip = math.max(3, math.floor(size * 0.09))
	for _, letter in self.letters do
		local slip = SLIPS[letter.line][letter.index]
		letter.label.TextSize = size
		letter.label.Position = UDim2.fromOffset(slip[1] * scale, slip[2] * scale)
		letter.label.Rotation = slip[3] * math.min(stage, 4) * 0.55 * 0.75
		local from = CHIPS[letter.line][letter.index]
		letter.chip.Visible = from ~= nil and stage >= from
		letter.chip.BackgroundColor3 = if self.ended then ENDED_CHIP else FADED_CHIP
		letter.chip.Size = UDim2.fromOffset(chip, chip)
	end
end

-- Wears the room down for the stage: the sky, the buttons, the logo, the pills, the tagline, the mascot.
function LiminalView.wear(self: LiminalView, best: number, level: number)
	local stage, room, text = self.stage, self.room, self.text
	local worn = stage >= 3
	self.wash.Visible = not self.ended -- after the ending the colours come back
	self.wash.BackgroundTransparency = 0.45 - (stage - 2) * 0.1
	self.hero.Rotation = -stage * 0.55
	room.mascot.ImageTransparency = math.min(0.32, stage * 0.06)

	local textColor = if stage >= 4 then "#6e636a" else "#5d5159"
	local edge = if stage >= 4 then "#8a7f86" else "#73666f"
	for name, look in WEAR do
		local root = if name == "Play"
			then room.playButton.Parent :: Frame
			else room.actions:FindFirstChild(name, true) :: Frame
		local colors = if worn then look.worn else look.fresh
		paint(root, colors[1], colors[2], textColor, edge)
		setLip(root, if stage >= 4 then 2 else 3, if name == "Wardrobe" and worn then 0.26 else 0)
		root.Rotation = look.lean * (stage - 1) * 0.4
		local face = Clay.face(root)
		-- The blot sits in a CanvasGroup shaped like the face: ClipsDescendants would neither follow the round corners
		-- nor clip at all once the button leans.
		local stain = face:FindFirstChild("Stain") :: CanvasGroup?
		if worn and not stain then
			local faceCorner = face:FindFirstChildOfClass("UICorner")
			stain = create("CanvasGroup", {
				Name = "Stain",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Parent = face,
			}, {
				create(
					"UICorner",
					{ CornerRadius = if faceCorner then faceCorner.CornerRadius else Theme.Radius.Button }
				),
				create("Frame", {
					Name = "Blot",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(0.7, 1.6),
					BackgroundColor3 = Color3.fromHex("#c4a676"),
					BorderSizePixel = 0,
				}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
			})
		end
		if stain then
			local blot = stain:FindFirstChild("Blot") :: Frame
			stain.Visible = worn
			blot.Position = UDim2.fromScale(look.stain.X, look.stain.Y)
			blot.BackgroundTransparency = if stage >= 4 then 0.74 else 0.85
		end
	end
	-- Play: awake and glowing warm in Chapter 05, dim and doing nothing otherwise (after the ending too).
	local playRoot = room.playButton.Parent :: Frame
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	if self.glowTween then
		self.glowTween:Cancel()
		self.glowTween = nil
	end
	self.glow.Visible = self.memory
	if self.memory then
		Clay.setStyle(playRoot, "primary")
		setLip(playRoot, Theme.Spacing.ButtonLip, 0)
		playRoot.Rotation = 0
		local stain = Clay.face(playRoot):FindFirstChild("Stain")
		if stain then
			(stain :: Frame).Visible = false
		end
		self.glow.BackgroundTransparency = 0.5
		if not GuiService.ReducedMotionEnabled then
			self.glowTween = TweenService:Create(self.glow, AWAKE_PULSE, { BackgroundTransparency = 0.1 });
			(self.glowTween :: Tween):Play()
		end
	end
	room.playButton.Text = (if not self.memory and worn and not self.ended then "Play..." else "Play")
		.. (if gamepad then "  [A]" else "")
	room.supportButton.Text = if gamepad then "[B]  Wake up" else "Wake up"

	-- The pills forget: part of the best, then all of it; the level's title.
	local digits = Format.withCommas(best)
	Clay.pillLabel(room.bestPill).Text = if stage >= 4
		then "Best ----"
		else `Best {string.sub(digits, 1, math.max(#digits - 2, 0))}██`
	Clay.pillLabel(room.levelPill).Text = if stage >= 4
		then `Lv ? · {if text then text.title else "..."}`
		else `Lv {level} · ...`
	local icon = room.bestPill:FindFirstChild("Icon")
	if icon then
		(icon :: ImageLabel).Visible = false
	end
	for index, pill in { room.bestPill, room.levelPill } do
		pill.BackgroundColor3 = Color3.fromHex(if worn then "#efe7d9" else "#fbf6ec")
		local stroke = pill:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.fromHex(if worn then "#94898f" else "#6d606a")
		end
		Clay.pillLabel(pill).TextColor3 = Color3.fromHex(
			if index == 1 then (if worn then "#7a6f77" else "#594a56") else (if worn then "#837896" else "#7d5fd4")
		)
	end
	local tagline = room.tagline
	if text then
		tagline.Text = text.taglines[if stage >= 4 then 2 else 1] or ""
	end
	tagline.TextTransparency = if worn then 0.55 else 0.3

	for _, letter in self.letters do
		letter.label.TextColor3 = Color3.fromHex(
			if letter.line == 1
				then (if stage <= 3 then "#685965" else "#736570")
				else (if stage <= 3 then "#e3a8bc" else "#d6a5b5")
		)
		if letter.stroke then
			letter.stroke.Transparency = 1 - (0.9 - stage * 0.09)
		end
	end
	self:slipLetters()
end

local function overlaps(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2): boolean
	return a0.X < b1.X and b0.X < a1.X and a0.Y < b1.Y and b0.Y < a1.Y
end

-- Lays the notes about the memory: on a grid of spots, never on its way out. A note keeps its spot as long as the
-- screen keeps its size.
function LiminalView.placeNotes(self: LiminalView)
	local area = self.board.AbsoluteSize
	if area.X <= 0 or area.Y <= 0 or #self.order == 0 then
		return
	end
	local origin = self.board.AbsolutePosition
	local height = math.clamp(math.min(area.X, area.Y) * 0.11, NOTE_HEIGHT[1], NOTE_HEIGHT[2])
	local width = height * 0.85
	local step = height * 1.12
	local margin = height * 0.3
	local function box(object: GuiObject): (Vector2, Vector2)
		local at = object.AbsolutePosition - origin
		return at - Vector2.one * margin, at + object.AbsoluteSize + Vector2.one * margin
	end
	local wakeFrom, wakeTo = box(self.memoryWake)
	local spots, all = {}, {}
	local columns, rows = math.max(1, math.floor(area.X / step)), math.max(1, math.floor(area.Y / step))
	local left, top = (area.X - columns * step) / 2, (area.Y - rows * step) / 2
	for row = 1, rows do
		for column = 1, columns do
			local center = Vector2.new(left + (column - 0.5) * step, top + (row - 0.5) * step)
			local half = Vector2.new(width, height) / 2
			local spot = { center = center, rank = (column * 7 + row * 13) % 17 + column * 0.01 + row * 0.0001 }
			table.insert(all, spot)
			if not overlaps(center - half, center + half, wakeFrom, wakeTo) then
				table.insert(spots, spot)
			end
		end
	end
	table.sort(spots, function(a: any, b: any): boolean
		return a.rank < b.rank
	end)
	if #spots == 0 then
		spots = all -- a screen too small for anything else
	end
	for index, id in self.order do
		local card = self.cards[id]
		local spot = spots[(index - 1) % #spots + 1]
		card.Size = UDim2.fromOffset(width, height)
		card.Position = UDim2.fromOffset(
			spot.center.X + ((index * 37) % 9 - 4) * height * 0.04, -- off the grid a little, the same every time
			spot.center.Y + ((index * 53) % 9 - 4) * height * 0.03
		)
		card.TextSize = math.floor(height * 0.3)
	end
end

-- placeNotes once the room has finished laying itself out this frame.
function LiminalView.placeNotesSoon(self: LiminalView)
	if self.placing or not self.memoryGui.Enabled then
		return
	end
	self.placing = true
	task.defer(function()
		self.placing = false
		self:placeNotes()
	end)
end

-- A button's quiet line (MOCKUP_CH05 B1), if the server sent it.
function LiminalView.say(self: LiminalView, title: string, key: string)
	local text = self.text
	local line = if text then (text :: any)[key] else nil
	if typeof(line) ~= "string" or self.reading or not self.gui.Enabled then
		return
	end
	self.dialogTitle.Text = string.upper(title)
	self.dialogText.Text = line
	self.dialogGui.Enabled = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.dialogClose
	end
end

function LiminalView.hush(self: LiminalView)
	if not self.dialogGui.Enabled then
		return
	end
	self.dialogGui.Enabled = false
	if GuiService.SelectedObject == self.dialogClose then
		GuiService.SelectedObject = if self.gui.Enabled then self.room.playButton else nil
	end
end

-- A pale block falling from the top; about half break up on the way and vanish. `from` starts it lower (0..1).
local function fall(self: LiminalView, token: number, from: number)
	local area = self.falling.AbsoluteSize
	if area.X <= 72 or area.Y <= 0 then
		return
	end
	local colors = FALLING[math.random(#FALLING)]
	local size = math.random(18, 28)
	local x = 36 + math.random() * (area.X - 72)
	local y = -28 + from * area.Y
	local block = create("Frame", {
		Name = "Block",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		Rotation = (math.random() - 0.5) * 23,
		BackgroundColor3 = Color3.fromHex(colors[1]),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = self.falling,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 5) }),
		create("UIStroke", { Color = Color3.fromHex(colors[2]), Thickness = 1.6, Transparency = 0.55 }),
	})
	local breaks = math.random() < 0.48
	local stop = if breaks then (0.26 + math.random() * 0.46) * area.Y else area.Y + 40
	if stop <= y then
		stop = area.Y + 40
		breaks = false
	end
	local speed = FALL_SPEED[1] + math.random() * (FALL_SPEED[2] - FALL_SPEED[1])
	local tween = TweenService:Create(
		block,
		TweenInfo.new((stop - y) / speed, Enum.EasingStyle.Linear),
		{ Position = UDim2.fromOffset(x, stop) }
	)
	tween.Completed:Connect(function()
		if not breaks or self.liveToken ~= token then
			block:Destroy()
			return
		end
		block.BackgroundTransparency = 1
		local stroke = block:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Enabled = false
		end
		for shard = 1, 3 do
			local piece = create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, (math.random() - 0.5) * 18, 0.5, (math.random() - 0.5) * 10),
				Size = UDim2.fromScale(0.55, 0.35),
				BackgroundColor3 = if shard == 1 then GLITCH else Color3.fromHex(colors[1]),
				BackgroundTransparency = 0.3,
				BorderSizePixel = 0,
				ZIndex = 7,
				Parent = block,
			})
			TweenService:Create(piece, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		end
		task.delay(0.3, function()
			block:Destroy()
		end)
	end)
	tween:Play()
end

-- The mascot blinks out for a frame, or a pink block keeps it company with "Waiting for ████" for a few frames.
local function moment(self: LiminalView)
	local stage, room = self.stage, self.room
	if stage >= 2 and math.random() < 0.45 then
		local before = room.mascot.ImageTransparency
		room.mascot.ImageTransparency = 1
		task.delay(0.075, function()
			room.mascot.ImageTransparency = before
		end)
	end
	if stage >= 3 and math.random() < 0.35 and not self.company.Visible then
		local company, stroke = self.company, self.company:FindFirstChildOfClass("UIStroke") :: UIStroke
		local fade = TweenInfo.new(0.5)
		company.Visible = true
		TweenService:Create(company, fade, { BackgroundTransparency = 0.08 }):Play()
		TweenService:Create(stroke, fade, { Transparency = 0.2 }):Play()
		task.delay(0.42, function()
			self.waiting.Visible = true
			task.wait(0.26)
			self.waiting.Visible = false
		end)
		task.delay(2.4, function()
			TweenService:Create(company, fade, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
			task.wait(0.5)
			company.Visible = false
		end)
	end
end

-- A second pointer drifts slowly toward the mascot or a button, then fades.
local function phantom(self: LiminalView)
	local cursor = self.phantom
	if cursor.Visible or cursor.Image == "" then
		return -- shortcut: nothing until the 3A-2 cursor image is uploaded (Theme.Images.CursorIdle)
	end
	local track = PHANTOM_TRACKS[math.random(#PHANTOM_TRACKS)]
	cursor.Position = UDim2.fromScale(track[1].X, track[1].Y)
	cursor.ImageTransparency = 1
	cursor.Visible = true
	TweenService:Create(cursor, TweenInfo.new(0.6), { ImageTransparency = 0.18 }):Play()
	TweenService:Create(cursor, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(track[2].X, track[2].Y),
	}):Play()
	task.delay(2.9, function()
		TweenService:Create(cursor, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()
		task.wait(0.65)
		cursor.Visible = false
	end)
end

-- The little things that happen while the Lobby is open, until it closes (none with Reduce Motion).
local function live(self: LiminalView)
	self.liveToken += 1
	local token = self.liveToken
	if GuiService.ReducedMotionEnabled then
		return
	end
	local function every(seconds: number, run: () -> ())
		task.spawn(function()
			while true do
				task.wait(seconds)
				if self.liveToken ~= token then
					return
				end
				run()
			end
		end)
	end
	for _ = 1, 3 do
		fall(self, token, math.random() * 0.8)
	end
	every(FALL_SPAWN_SECONDS, function()
		if #self.falling:GetChildren() < 3 + self.stage * 2 then
			fall(self, token, 0)
		end
	end)
	if not self.ended then
		every(MOMENT_SECONDS, function()
			moment(self)
		end)
		every(PHANTOM_SECONDS, function()
			if self.stage >= 3 and math.random() < 0.5 then
				phantom(self)
			end
		end)
	end
end

-- "?": asks whether to remember, in words that fade in over the darkening room.
function LiminalView.ask(self: LiminalView)
	local text = self.text
	if
		not text
		or self.reading
		or self.asking
		or self.remembering
		or self.dialogGui.Enabled
		or not self.gui.Enabled
	then
		return
	end
	self.asking = true
	self.askText.Text = text.help
	self.askDim.BackgroundTransparency = 1
	self.askGui.Enabled = true
	local fade = TweenInfo.new(0.6, Enum.EasingStyle.Sine)
	TweenService:Create(self.askDim, fade, { BackgroundTransparency = 0.15 }):Play()
	TweenService:Create(self.askText, fade, { TextTransparency = 0.05 }):Play()
	for _, button in { self.askYes, self.askNo } do
		button.TextTransparency = 1
		TweenService
			:Create(button, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, 0.3), {
				TextTransparency = 0.2,
			})
			:Play()
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.askYes
	end
end

-- Yes: the room goes black and the memory opens; No: the question fades and the room comes back.
function LiminalView.answer(self: LiminalView, yes: boolean)
	if not self.asking then
		return
	end
	self.asking = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.askGui) then
		GuiService.SelectedObject = nil
	end
	local fade = TweenInfo.new(if yes then 0.7 else 0.3, Enum.EasingStyle.Sine)
	for _, words in { self.askText :: GuiObject, self.askYes, self.askNo } do
		TweenService:Create(words, fade, { TextTransparency = 1 }):Play()
	end
	local dim = TweenService:Create(self.askDim, fade, { BackgroundTransparency = if yes then 0 else 1 })
	dim.Completed:Connect(function()
		if yes and self.gui.Enabled then
			self:remember()
		end
		if not self.asking then
			self.askGui.Enabled = false
		end
	end)
	dim:Play()
	if not yes and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.room.helpButton
	end
end

-- A spark off the ember: rises, drifts and goes out.
local function spark(self: LiminalView, at: Vector2)
	local dot = create("Frame", {
		Name = "Spark",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(at.X + (math.random() - 0.5) * 10, at.Y + (math.random() - 0.5) * 6),
		Size = UDim2.fromOffset(3, 3),
		BackgroundColor3 = EMBER_INNER,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = self.sparks,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local seconds = 0.9 + math.random() * 0.6
	local tween = TweenService:Create(dot, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = dot.Position + UDim2.fromOffset((math.random() - 0.5) * 26, -(26 + math.random() * 34)),
		BackgroundTransparency = 1,
	})
	tween.Completed:Connect(function()
		dot:Destroy()
	end)
	tween:Play()
end

-- Each frame in the memory: the ember follows the stick, flickers and leaves its trail; every note is as lit as the
-- light on it, darker on its side away from the ember.
local function shine(self: LiminalView, dt: number)
	local now = os.clock()
	local area = self.dark.AbsoluteSize
	local short = math.min(area.X, area.Y)
	local still = GuiService.ReducedMotionEnabled
	if self.stick.Magnitude > 0 then
		local origin = self.dark.AbsolutePosition
		local moved = self.light + self.stick * STICK_SPEED * short * dt
		self.light = Vector2.new(
			math.clamp(moved.X, origin.X, origin.X + area.X),
			math.clamp(moved.Y, origin.Y, origin.Y + area.Y)
		)
	end
	local flicker = if still then 1 else 1 + 0.05 * math.sin(now * 7.3) + 0.035 * math.sin(now * 12.7 + 1.3)
	local radius = short * EMBER_RADIUS * flicker
	self.radius = radius
	local light, trail = self.light, self.trail

	-- The light under the notes, and what it leaves behind.
	local darkAt = light - self.dark.AbsolutePosition
	self.emberGlow.Position = UDim2.fromOffset(darkAt.X, darkAt.Y)
	self.emberGlow.Size = UDim2.fromOffset(radius * 2, radius * 2)
	MemoryLight.step(trail, light.X, light.Y, short * EMBER_RADIUS, now)
	local alive = {}
	for _, point in trail.points do
		alive[point] = true
		local ghost = self.ghosts[point]
		if not ghost then
			ghost = create("Frame", {
				Name = "Spot",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(
					point.x - self.dark.AbsolutePosition.X,
					point.y - self.dark.AbsolutePosition.Y
				),
				Size = UDim2.fromOffset(
					short * EMBER_RADIUS * MemoryLight.TRAIL_REACH * 2,
					short * EMBER_RADIUS * MemoryLight.TRAIL_REACH * 2
				),
				BackgroundTransparency = 1,
				Parent = self.trailLayer,
			})
			for index, ring in TRAIL_RINGS do
				create("Frame", {
					Name = tostring(index),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(ring[1], ring[1]),
					BackgroundColor3 = EMBER_OUTER:Lerp(EMBER_INNER, (index - 1) / (#TRAIL_RINGS - 1)),
					BorderSizePixel = 0,
					Parent = ghost,
				}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
			end
			self.ghosts[point] = ghost
		end
		local strength = MemoryLight.fade(point, now) / MemoryLight.TRAIL_STRENGTH
		for index, ring in TRAIL_RINGS do
			(ghost:FindFirstChild(tostring(index)) :: Frame).BackgroundTransparency = 1 - ring[2] * strength
		end
	end
	for point, ghost in self.ghosts do
		if not alive[point] then
			ghost:Destroy()
			self.ghosts[point] = nil
		end
	end

	-- The core and its sparks, over the notes.
	local boardAt = light - self.board.AbsolutePosition
	self.ember.Position = UDim2.fromOffset(boardAt.X, boardAt.Y)
	if not still and now >= self.sparkAt then
		self.sparkAt = now + SPARK_SECONDS * (0.6 + math.random() * 0.8)
		spark(self, boardAt)
	end

	-- The notes.
	for id, card in self.cards do
		local size = card.AbsoluteSize
		local middle = card.AbsolutePosition + size / 2
		local toward = light - middle
		local along = if toward.Magnitude > 1 then toward.Unit else Vector2.new(0, -1)
		local reach = along * math.max(size.X, size.Y) / 2
		local function at(spot: Vector2): number
			return MemoryLight.at(trail, light.X, light.Y, radius, now, spot.X, spot.Y)
		end
		local lit = Vector3.new(at(middle - reach), at(middle), at(middle + reach)) -- far side, middle, near side
		self.lit[id] = lit.Y
		local shade = self.shades[id]
		if shade and (shade.last - lit).Magnitude > 0.004 then
			shade.last = lit
			shade.gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, lit.X),
				NumberSequenceKeypoint.new(0.5, lit.Y),
				NumberSequenceKeypoint.new(1, lit.Z),
			})
			local edge = card:FindFirstChild("Edge") :: UIStroke?
			if edge then
				edge.Transparency = 1 - 0.4 * lit.Y
			end
			-- In the full dark the paper goes too: the shade's soft edge would leave its outline.
			local paper = 1 - math.min(1, math.max(lit.X, lit.Y, lit.Z) * 5)
			card.BackgroundTransparency = paper
			card.TextTransparency = paper
		end
		if shade then
			shade.gradient.Rotation = math.deg(math.atan2(along.Y, along.X)) - card.Rotation
		end
		local glow = self.glows[id]
		if glow then
			local pulse = if still then 1 else 0.8 + 0.2 * math.sin(now * 3 + id)
			glow.Transparency = 1 - lit.Y * pulse
			local dot = card:FindFirstChild("Spark") :: Frame?
			if dot then -- faint in the dark, gone once the note is lit
				local twinkle = if still then 0.5 else 0.5 + 0.5 * math.sin(now * 2.1 + id * 1.7)
				dot.BackgroundTransparency = math.max(0.5 + 0.38 * twinkle, lit.Y * 2)
			end
		end
	end
end

-- Yes: into the memory. The notes are laid out in the dark and the ember starts where the pointer is.
function LiminalView.remember(self: LiminalView)
	if self.remembering then
		return
	end
	self.remembering = true
	self.liveToken += 1 -- the room's little things stop while it is hidden
	self.trail = MemoryLight.new()
	self.stick = Vector2.zero
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	self.memoryWake.Text = if gamepad then "[B]  Wake up" else "Wake up"
	self.darkGui.Enabled = true
	self.memoryGui.Enabled = true
	UserInputService.MouseIconEnabled = false
	GuiService.SelectedObject = nil
	local area, origin = self.dark.AbsoluteSize, self.dark.AbsolutePosition
	self.light = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		then UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		else origin + area / 2
	self:placeNotes()
	self:placeNotesSoon()
	local function follow(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			self.light = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local push = Vector2.new(input.Position.X, -input.Position.Y)
			self.stick = if push.Magnitude > STICK_DEADZONE then push else Vector2.zero
		end
	end
	self.memoryConnections = {
		RunService.RenderStepped:Connect(function(dt: number)
			shine(self, dt)
		end),
		UserInputService.InputChanged:Connect(follow),
		UserInputService.InputBegan:Connect(function(input: InputObject)
			follow(input)
			if input.KeyCode == Enum.KeyCode.ButtonA and not self.reading then
				self:pressNearest()
			end
		end),
	}
	shine(self, 0)
end

-- Out of the memory, back to the room.
function LiminalView.forget(self: LiminalView)
	if not self.remembering then
		return
	end
	self:closeNote()
	self.remembering = false
	for _, connection in self.memoryConnections do
		connection:Disconnect()
	end
	self.memoryConnections = {}
	self.darkGui.Enabled = false
	self.memoryGui.Enabled = false
	self.trailLayer:ClearAllChildren()
	self.sparks:ClearAllChildren()
	self.ghosts = {}
	self.stick = Vector2.zero
	UserInputService.MouseIconEnabled = true
	if self.gui.Enabled then
		live(self)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = self.room.helpButton
		end
	end
end

-- A gamepad's A in the memory: the lit note nearest the ember.
function LiminalView.pressNearest(self: LiminalView)
	local best, bestDistance = nil, math.huge
	for id, card in self.cards do
		local distance = (card.AbsolutePosition + card.AbsoluteSize / 2 - self.light).Magnitude
		if (self.lit[id] or 0) >= LIT and distance < bestDistance then
			best, bestDistance = id, distance
		end
	end
	if best then
		self:openNote(self.notes[best])
	end
end

-- Lays out `lobby`'s notes and opens the Lobby, worn for its chapter; `best` and `level` are what its pills forget.
function LiminalView.open(self: LiminalView, lobby: Lobby, best: number, level: number)
	self.board:ClearAllChildren()
	self.cards, self.notes, self.glows, self.order, self.lit, self.shades = {}, {}, {}, {}, {}, {}
	self.ended = lobby.ended
	self.stage = if lobby.ended then 2 else math.clamp(lobby.chapter or 2, 2, 5) -- after the ending: barely worn
	self.memory = lobby.memory == true
	self.text = lobby.text
	self.waiting.Text = if lobby.text then lobby.text.waiting else ""
	-- Fetch the papers and pictures now: the first note opened would otherwise wait for its paper.
	local images = {}
	for _, scrap in SCRAPS do
		table.insert(images, create("ImageLabel", { Image = Theme.Images[scrap] }))
	end
	for _, note in lobby.notes do
		if note.image and note.image ~= "" then
			table.insert(images, create("ImageLabel", { Image = note.image }))
		end
	end
	task.spawn(ContentProvider.PreloadAsync, ContentProvider, images)
	for index, note in lobby.notes do
		local card = create("TextButton", {
			Name = number(note.id),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = TILTS[(index - 1) % #TILTS + 1],
			BackgroundColor3 = Theme.Colors.Paper,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			FontFace = Theme.Fonts.Title,
			TextSize = 18,
			TextColor3 = Theme.Colors.Text,
			Text = number(note.id),
			Selectable = false, -- in the dark, A presses the lit note nearest the ember (pressNearest)
			Parent = self.board,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 4) }),
			create("UIStroke", {
				Name = "Edge",
				Color = Theme.Colors.Outline,
				Thickness = 1.5,
				Transparency = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		})
		-- The dark over the paper: black, see-through where the light reaches (shine sets its gradient).
		local gradient = create("UIGradient", { Transparency = NumberSequence.new(0) })
		create("Frame", {
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = card,
		}, { create("UICorner", { CornerRadius = UDim.new(0, 4) }), gradient })
		self.shades[note.id] = { gradient = gradient, last = -Vector3.one } -- set on the first frame
		card.Activated:Connect(function()
			if not self.reading and not self.dialogGui.Enabled and (self.lit[note.id] or 0) >= LIT then
				self:openNote(note)
			end
		end)
		self.cards[note.id] = card
		self.notes[note.id] = note
		table.insert(self.order, note.id)
		if note.chapter > lobby.seenChapter then -- new since the last visit: a faint spark, and a glow once lit
			self.glows[note.id] = create("UIStroke", {
				Name = "Glow",
				Color = Theme.Colors.Reward,
				Thickness = 4,
				Transparency = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = card,
			})
			create("Frame", {
				Name = "Spark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(6, 6),
				BackgroundColor3 = Color3.fromHex("#ffd27a"),
				BackgroundTransparency = 0.7,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = card,
			}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end
	end
	self.helpGlow.Visible = next(self.glows) ~= nil
	self:wear(best, level)
	self.room:show() -- selects Play for a gamepad
	for _, tween in self.room.floaters do
		tween:Cancel()
	end
	self.gui.Enabled = true
	live(self)
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or not BACK_KEYS[input.KeyCode] then
				return
			end
			if self.dialogGui.Enabled then
				self:hush()
			elseif self.asking then
				self:answer(false)
			elseif self.reading then
				self:closeNote()
			elseif self.remembering then
				self:forget()
			else
				self.onBack()
			end
		end)
	end
end

function LiminalView.close(self: LiminalView)
	self:forget()
	self.asking = false
	self.askGui.Enabled = false
	self.reading = nil
	self.blinkToken += 1
	self.liveToken += 1
	self.falling:ClearAllChildren()
	self.company.Visible = false
	self.company.BackgroundTransparency = 1
	self.waiting.Visible = false
	self.phantom.Visible = false
	if self.glowTween then
		self.glowTween:Cancel()
		self.glowTween = nil
	end
	self.sheetGui.Enabled = false
	self.dialogGui.Enabled = false
	self.gui.Enabled = false
	local selected = GuiService.SelectedObject
	if
		selected
		and (
			selected:IsDescendantOf(self.gui)
			or selected:IsDescendantOf(self.sheetGui)
			or selected:IsDescendantOf(self.dialogGui)
			or selected:IsDescendantOf(self.askGui)
		)
	then
		GuiService.SelectedObject = nil
	end
	self.room:hide()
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
	local lit = {}
	for id, amount in self.lit do
		if amount >= LIT then
			table.insert(lit, id)
		end
	end
	table.sort(lit)
	local reading = self.reading
	return `open={self:isOpen()} stage={self.stage} washed={self.wash.Visible} play={self.memory} notes={table.concat(
		notes,
		","
	)} new={table.concat(glowing, ",")} reading={if reading then reading.id else "none"} asking={self.asking} remembering={self.remembering} light={math.floor(
		self.light.X
	)},{math.floor(self.light.Y)} lit={table.concat(lit, ",")}`
end

-- For the Studio debug bridge: "?" then Yes, straight into the memory.
function LiminalView.debugRemember(self: LiminalView)
	self:ask()
	if self.asking then
		self.asking = false
		self.askGui.Enabled = false
		self:remember()
	end
end

-- For the Studio debug bridge: puts the ember at (x, y), as shares of the screen.
function LiminalView.debugLight(self: LiminalView, x: number, y: number)
	self.light = self.dark.AbsolutePosition + self.dark.AbsoluteSize * Vector2.new(x, y)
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
