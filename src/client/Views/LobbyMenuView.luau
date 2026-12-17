--!strict
-- The Liminal Lobby's room: the main menu as it was before its new art (MenuView at commit 27f5a3a), kept apart so
-- the Lobby keeps its first look while the real menu changes. Only LiminalView uses it.
-- shortcut: a whole copy of the old menu, Keepsake code included; trim it if the Lobby gets its own layout
-- (docs/MOCKUP_LIMINAL_LOBBY.md).
-- Main menu, as in the mockups: the two-line logo and the mascot, a Best pill and a level pill, Play and
-- Leaderboard (with Wardrobe beside it), Ranked and Co-op when those are on, a Tutorial button, small Support us and
-- Codes (redeem codes) buttons in the other top corner, and blocks floating on the sky behind. Landscape puts the logo
-- and mascot beside the buttons; portrait stacks them.
-- Play works by click/tap, Enter or Space, and the gamepad A button (Play is selected for gamepads).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local Format = require("./Format")
local Block = require("./Block")
local PieceView = require("./PieceView")
local Theme = require("./Theme")
local create = require("./Create")

-- Close the Keepsake Menu's Polaroid (Enter does too, rather than start a game behind it).
local PHOTO_CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
-- Enter that closed the screen before (Block Rain's "One more game?") also reaches the menu shown in its place: keys
-- this soon after showing don't press Play.
local SHOW_KEY_GRACE = 0.3
local PLAY_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.KeypadEnter] = true,
	[Enum.KeyCode.Space] = true,
}

local SHORT_HEIGHT = 420 -- a safe area lower than this puts the three mode buttons on one row
local LANDSCAPE_MIN_RATIO = 1.1 -- width / height of the safe area
local DECOR_CELL = 26 -- pixels per cell of the floating blocks
local OPEN_START_SCALE = 0.96 -- the menu grows from this as it opens
local CORNER_ROW = 12 + 44 + Theme.Spacing.ButtonLip + 8 -- Support us, Settings and Tutorial along the top, and a gap
local KEEPSAKE_MARGIN = 24 -- the Keepsake Menu's logo and buttons from the screen's sides
local CODES_ROW_MIN_WIDTH = 12 + 124 + 10 + 124 + 10 + 44 + 10 + 124 + 12 -- Codes fits in the top row
-- Floating blocks: piece, position (share of the screen), tilt in degrees. Kept near the edges, clear of the logo and
-- the buttons, in every block colour.
local DECOR = {
	{ id = "L3_2", x = 0.12, y = 0.44, tilt = -8 },
	{ id = "I3_H", x = 0.42, y = 0.19, tilt = 6 },
	{ id = "T4_2", x = 0.87, y = 0.34, tilt = -10 },
	{ id = "O2", x = 0.09, y = 0.93, tilt = 8 },
	{ id = "S_V", x = 0.05, y = 0.62, tilt = -6 },
	{ id = "Dot", x = 0.6, y = 0.09, tilt = 12 },
	{ id = "J4_1", x = 0.95, y = 0.64, tilt = 10 },
	{ id = "Z_H", x = 0.82, y = 0.95, tilt = -7 },
	{ id = "I2_V", x = 0.4, y = 0.9, tilt = 9 },
	{ id = "L4_2", x = 0.33, y = 0.1, tilt = -12 },
}
local DOOR = 3 -- the lavender block that keeps drifting when the menu goes quiet: the Liminal Lobby's door (PHASE10)
local DOOR_DRIFT = TweenInfo.new(7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local DOOR_REACH = Vector2.new(20, -11) -- pixels it drifts, back and forth, in place (MOCKUP_CH05 A2)
local DOOR_PAD = 16 -- the door's touch target reaches this far past the block

local MenuView = {}
MenuView.__index = MenuView

export type MenuView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		content: Frame,
		main: Frame,
		pop: UIScale,
		heroLayout: UIListLayout,
		logoLayout: UIListLayout,
		logoTop: TextLabel,
		logoBottom: TextLabel,
		mascot: ImageLabel,
		actions: Frame,
		bestPill: Frame,
		levelPill: Frame,
		playButton: TextButton,
		leaderboardButton: TextButton,
		coopButton: TextButton,
		rankedButton: TextButton,
		wardrobeButton: TextButton,
		rankedNote: TextLabel, -- why Ranked is locked, shown for a few seconds after pressing it
		rankedLock: string?,
		rankedLockedHandler: ((showNote: () -> ()) -> ())?, -- a locked Ranked pressed (see setRankedLockedHandler)
		noteToken: number,
		leaderboardRoot: Frame,
		coopRoot: Frame,
		rankedRoot: Frame,
		wardrobeRoot: Frame,
		modeRow: Frame,
		secondaryRow: Frame,
		showRanked: boolean,
		showCoop: boolean,
		short: boolean, -- a low landscape screen: Ranked, Co-op and Leaderboard share one row
		helpButton: TextButton,
		supportButton: TextButton,
		codesRoot: Frame,
		codesButton: TextButton,
		codesStacked: boolean,
		settingsButton: TextButton,
		floaters: { Tween },
		floaterFrames: { Frame },
		sky: Frame,
		tagline: TextLabel,
		ending: { Instance }, -- the Keepsake Menu's night, fireflies, little house and its pair of blocks
		endingTweens: { Tween },
		endingResize: RBXScriptConnection?, -- picks the wallpaper for the screen's shape
		house: { any }?, -- the Keepsake Menu's house (The Promise), drawn again in the Polaroid
		crayon: string, -- the Polaroid's picture ("" until uploaded: the house in blocks)
		photo: ScreenGui?, -- the Polaroid, built when first opened
		silent: boolean, -- the Silence Secret's look (PHASE10): the mascot sad, the blocks still
		doorButton: TextButton, -- over the DOOR block; only there while the door is open
		doorDrift: Tween?,
		onDoor: (() -> ())?,
		ready: boolean, -- false until the saved profile has arrived
		shownAt: number, -- os.clock() when last shown (see SHOW_KEY_GRACE)
		onPlay: () -> (),
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
	},
	MenuView
))

local function text(name: string, order: number, value: string, font: Font, size: number, color: Color3): TextLabel
	return create("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		Text = value,
	})
end

-- Blocks drifting and swaying behind the menu, each on its own rhythm, so one that stops (the Liminal Lobby's door,
-- PHASE10) stands out. Returns the tweens, two per block, so they can be paused while the menu is closed, and the
-- blocks.
local function addFloaters(parent: GuiObject): ({ Tween }, { Frame })
	local tweens, frames = {}, {}
	for index, decor in DECOR do
		local piece = Pieces.BY_ID[decor.id]
		local frame = PieceView.build(piece)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(piece.width * DECOR_CELL, piece.height * DECOR_CELL)
		frame.Position = UDim2.fromScale(decor.x, decor.y)
		frame.Rotation = decor.tilt
		frame.Parent = parent
		table.insert(frames, frame)
		-- Spread from the index so neighbours never move together: 18..31 px sideways, 26..45 px up, 8..12 degrees.
		local dx = (if index % 2 == 0 then 1 else -1) * (18 + (index * 7) % 14)
		local dy = -(26 + (index * 11) % 20)
		local sway = (if index % 3 == 0 then -1 else 1) * (8 + index % 5)
		local move =
			TweenInfo.new(2.6 + (index * 0.43) % 1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local turn =
			TweenInfo.new(3.1 + (index * 0.61) % 1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		table.insert(tweens, TweenService:Create(frame, move, { Position = UDim2.new(decor.x, dx, decor.y, dy) }))
		table.insert(tweens, TweenService:Create(frame, turn, { Rotation = decor.tilt + sway }))
	end
	return tweens, frames
end

function MenuView.new(
	playerGui: PlayerGui,
	onPlay: () -> (),
	onLeaderboard: () -> (),
	onHowToPlay: () -> (),
	onSupport: () -> (),
	onCoop: () -> (),
	onRanked: (() -> ())?,
	onWardrobe: () -> (),
	onSettings: () -> (),
	onCodes: () -> ()
): MenuView
	local colors, fonts = Theme.Colors, Theme.Fonts
	local lip = Theme.Spacing.ButtonLip

	-- Opaque full-screen sky under the notch and top bar; the content sits in the safe area above it.
	local sky = Clay.sky("Fill", true) -- swallows clicks meant for the game underneath
	local backdrop = create("ScreenGui", {
		Name = "MenuBackdrop",
		DisplayOrder = 10,
		ResetOnSpawn = false,
		Enabled = false,
	}, { sky })
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it
	local floaters, floaterFrames = addFloaters(sky)
	local doorButton = create("TextButton", {
		Name = "Door",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, DOOR_PAD * 2, 1, DOOR_PAD * 2),
		BackgroundTransparency = 1,
		Text = "",
		Visible = false,
		-- No hover look; with a gamepad the usual yellow ring while it is selected (MOCKUP_CH05 A2).
		SelectionImageObject = create("Frame", {
			Name = "Ring",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 8) }),
			create("UIStroke", { Color = Color3.fromHex("#ffd36e"), Thickness = 3.5 }),
		}),
		Parent = floaterFrames[DOOR],
	})

	-- Logo: two lines of chunky text, the second pink with an outline, slightly overlapping the first.
	local logoTop = text("Chika", 1, Theme.Text.LogoLines[1], fonts.Title, 72, colors.Text)
	local logoBottom = text("Blocks", 2, Theme.Text.LogoLines[2], fonts.Title, 72, colors.Button)
	create("UIStroke", {
		Color = colors.Outline,
		Thickness = 5,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = logoBottom,
	})
	local logoLayout = create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
	local logo = create("Frame", {
		Name = "Logo",
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, { logoLayout, logoTop, logoBottom })
	local mascot = create("ImageLabel", {
		Name = "Mascot",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(160, 160),
		BackgroundTransparency = 1,
		Image = Theme.Images.MascotHappy,
	})
	local heroLayout = create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 12),
	})
	local hero = create("Frame", {
		Name = "Hero",
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, { heroLayout, logo, mascot })

	-- Buttons side: the Best and level pills, Play, Leaderboard and the tagline.
	local bestPill = Clay.pill({ name = "Best", text = "Best —", icon = Theme.Images.Crown, order = 1 })
	local levelPill = Clay.pill({ name = "Level", text = "Lv 1", order = 2 })
	Clay.pillLabel(levelPill).TextColor3 = colors.Title
	local pills = create("Frame", {
		Name = "Pills",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Wraps = true,
			Padding = UDim.new(0, 8),
		}),
		bestPill,
		levelPill,
	})
	local playRoot = Clay.button({
		name = "Play",
		text = "Loading…",
		style = "primary",
		order = 2,
		size = UDim2.new(1, 0, 0, 72 + lip),
		textSize = 30,
	})
	-- Ranked (gold) and Co-op side by side once they are on (see setModes), and Leaderboard on its own row under them
	-- (mockup 06-menu-ranked-button). The wardrobe shares Leaderboard's row. The text shrinks to fit a half-width button.
	local function secondaryButton(name: string, label: string, order: number, style: Clay.ButtonStyle?): Frame
		local root = Clay.button({
			name = name,
			text = label,
			style = style or "secondary",
			order = order,
			size = UDim2.fromScale(1, 1),
		})
		local face = Clay.face(root)
		face.TextScaled = true
		create("UITextSizeConstraint", { MaxTextSize = Theme.TextSize.Button, MinTextSize = 12, Parent = face })
		return root
	end
	local leaderboardRoot = secondaryButton("Leaderboard", "Leaderboard", 1)
	local rankedRoot = secondaryButton("Ranked", "Ranked", 1, "reward")
	local coopRoot = secondaryButton("Coop", "Co-op", 2)
	local wardrobeRoot = secondaryButton("Wardrobe", "Cosmetic", 4) -- a word, not the shirt icon (MOCKUP_CH05)
	rankedRoot.Visible = false
	coopRoot.Visible = false
	local function row(name: string, order: number, children: { Instance }): Frame
		local frame = create("Frame", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 60 + lip),
			BackgroundTransparency = 1,
		}, {
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 10),
			}),
		})
		for _, child in children do
			child.Parent = frame
		end
		return frame
	end
	local modeRow = row("ModeRow", 3, { rankedRoot, coopRoot })
	modeRow.Visible = false
	local secondaryRow = row("SecondaryRow", 5, { leaderboardRoot, wardrobeRoot })
	local rankedNote = create("TextLabel", {
		Name = "RankedNote",
		LayoutOrder = 4,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = fonts.Body,
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = colors.TextMuted,
		Text = "",
		Visible = false,
	})
	local tagline = create("TextLabel", {
		Name = "Tagline",
		LayoutOrder = 6,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = fonts.Body,
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = colors.TextMuted,
		Text = "Drag blocks. Clear lines. Stay cozy.",
	})
	local actions = create("Frame", {
		Name = "Actions",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(320, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
		}),
		pills,
		playRoot,
		modeRow,
		rankedNote,
		secondaryRow,
		tagline,
	})

	local pop = create("UIScale", { Name = "Pop" })
	local main = create("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 24),
		}),
		pop,
		hero,
		actions,
	})

	-- Out of the main column, so a short phone screen has room for them: Tutorial in the top-right corner and Support
	-- us in the top-left one, small buttons of the same size.
	local helpRoot = Clay.button({
		name = "HowToPlay",
		text = "Tutorial",
		style = "secondary",
		size = UDim2.fromOffset(124, 44 + lip),
		textSize = Theme.TextSize.Label,
	})
	helpRoot.AnchorPoint = Vector2.new(1, 0)
	helpRoot.Position = UDim2.new(1, -12, 0, 12)
	local supportRoot = Clay.button({
		name = "Support",
		text = "Support us",
		style = "secondary",
		size = UDim2.fromOffset(124, 44 + lip),
		textSize = Theme.TextSize.Label,
	})
	supportRoot.Position = UDim2.fromOffset(12, 12)
	-- Codes (redeem codes) right of Support us; layout() moves it right of Settings on a short screen.
	local codesRoot = Clay.button({
		name = "Codes",
		text = "Codes",
		style = "reward",
		size = UDim2.fromOffset(124, 44 + lip),
		textSize = Theme.TextSize.Label,
	})
	codesRoot.Position = UDim2.fromOffset(12 + 124 + 10, 12)
	-- Settings: a round icon left of Tutorial, as tall as the button's face.
	local settingsButton = Clay.iconButton({ name = "Settings", image = Theme.Images.Settings })
	settingsButton.AnchorPoint = Vector2.new(1, 0)
	settingsButton.Position = UDim2.new(1, -12 - 124 - 10, 0, 12)
	settingsButton.Size = UDim2.fromOffset(44, 44)
	local content = create("Frame", {
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, { main, helpRoot, supportRoot, codesRoot, settingsButton })
	local gui = create("ScreenGui", {
		Name = "Menu",
		DisplayOrder = 11,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { content })

	local playButton, leaderboardButton = Clay.face(playRoot), Clay.face(leaderboardRoot)
	local coopButton = Clay.face(coopRoot)
	local rankedButton = Clay.face(rankedRoot)
	local supportButton = Clay.face(supportRoot)
	local codesButton = Clay.face(codesRoot)
	local wardrobeButton = Clay.face(wardrobeRoot)
	local helpButton = Clay.face(helpRoot)
	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		content = content,
		main = main,
		pop = pop,
		heroLayout = heroLayout,
		logoLayout = logoLayout,
		logoTop = logoTop,
		logoBottom = logoBottom,
		mascot = mascot,
		tagline = tagline,
		house = nil,
		shownAt = 0,
		crayon = "",
		photo = nil,
		actions = actions,
		bestPill = bestPill,
		levelPill = levelPill,
		playButton = playButton,
		leaderboardButton = leaderboardButton,
		coopButton = coopButton,
		rankedButton = rankedButton,
		wardrobeButton = wardrobeButton,
		rankedNote = rankedNote,
		rankedLock = nil,
		rankedLockedHandler = nil,
		noteToken = 0,
		leaderboardRoot = leaderboardRoot,
		coopRoot = coopRoot,
		rankedRoot = rankedRoot,
		wardrobeRoot = wardrobeRoot,
		modeRow = modeRow,
		secondaryRow = secondaryRow,
		showRanked = false,
		showCoop = false,
		short = false,
		helpButton = helpButton,
		supportButton = supportButton,
		codesRoot = codesRoot,
		codesButton = codesButton,
		codesStacked = false,
		settingsButton = settingsButton,
		floaters = floaters,
		floaterFrames = floaterFrames,
		sky = sky,
		ending = {},
		endingTweens = {},
		endingResize = nil,
		endingLoop = nil,
		silent = false,
		doorButton = doorButton,
		doorDrift = nil,
		onDoor = nil,
		ready = false,
		onPlay = onPlay,
		keyConnection = nil,
		connections = {},
	}, MenuView)
	table.insert(
		self.connections,
		playButton.Activated:Connect(function()
			if self.ready then
				onPlay()
			end
		end)
	)
	table.insert(
		self.connections,
		leaderboardButton.Activated:Connect(function()
			if self.ready then
				onLeaderboard()
			end
		end)
	)
	table.insert(
		self.connections,
		coopButton.Activated:Connect(function()
			if self.ready then
				onCoop()
			end
		end)
	)
	table.insert(
		self.connections,
		rankedButton.Activated:Connect(function()
			if not self.ready then
				return
			end
			local lock = self.rankedLock
			if lock then
				local function showNote()
					self:showRankedNote(lock)
				end
				local handler = self.rankedLockedHandler
				if handler then
					handler(showNote)
				else
					showNote()
				end
			elseif onRanked then
				onRanked()
			end
		end)
	)
	table.insert(
		self.connections,
		helpButton.Activated:Connect(function()
			if self.ready then
				onHowToPlay()
			end
		end)
	)
	table.insert(self.connections, supportButton.Activated:Connect(onSupport))
	table.insert(self.connections, codesButton.Activated:Connect(onCodes))
	table.insert(self.connections, settingsButton.Activated:Connect(onSettings))
	table.insert(
		self.connections,
		doorButton.Activated:Connect(function()
			local onDoor = self.onDoor
			if onDoor then
				onDoor()
			end
		end)
	)
	table.insert(
		self.connections,
		wardrobeButton.Activated:Connect(function()
			if self.ready then
				onWardrobe()
			end
		end)
	)
	table.insert(
		self.connections,
		content:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:layout()
		end)
	)
	-- Its height settles after layout() (automatic size), and follows the Ranked note.
	table.insert(
		self.connections,
		main:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:placeMain()
		end)
	)

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	self:arrangeModes() -- Leaderboard and the wardrobe share their row from the start
	self:layout()
	return self
end

-- Sizes the logo, mascot and button column for the screen: beside each other in landscape, stacked in portrait.
function MenuView.layout(self: MenuView)
	local size = self.content.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local landscape = size.X / size.Y >= LANDSCAPE_MIN_RATIO
	local logoSize, mascotSize, actionsWidth, gap
	if landscape then
		logoSize = math.clamp(size.Y * 0.17, 34, 96)
		mascotSize = math.clamp(size.Y * 0.28, 72, 200)
		-- Narrower on the Keepsake Menu, so the moon and the two friends in the middle of its picture stay clear.
		actionsWidth = math.clamp(size.X * (if self.house then 0.3 else 0.34), 240, if self.house then 330 else 380)
		gap = size.X * 0.06
	else
		logoSize = math.clamp(size.X * 0.16, 34, 80)
		mascotSize = math.clamp(math.min(size.X * 0.4, size.Y * 0.2), 72, 170)
		actionsWidth = math.clamp(size.X * 0.9, 240, 380)
		gap = size.Y * 0.04
	end
	self.logoTop.TextSize = logoSize
	self.logoBottom.TextSize = logoSize
	self.logoLayout.Padding = UDim.new(0, -math.floor(logoSize * 0.14)) -- the second line tucks under the first
	self.mascot.Size = UDim2.fromOffset(mascotSize, mascotSize)
	self.actions.Size = UDim2.fromOffset(actionsWidth, 0)
	local short = landscape and size.Y < SHORT_HEIGHT
	if short ~= self.short then
		self.short = short
		self:arrangeModes()
	end
	-- Settings sits left of Tutorial, over the button column's top (the Level pill) on a short landscape screen: there
	-- it goes right of Support us, above the logo, which leaves the top-left corner free.
	self.settingsButton.AnchorPoint = if short then Vector2.zero else Vector2.new(1, 0)
	self.settingsButton.Position = if short
		then UDim2.fromOffset(12 + 124 + 10, 12)
		else UDim2.new(1, -12 - 124 - 10, 0, 12)
	-- Codes goes right of Support us, right of Settings on a short screen, and under Support us when the top row has
	-- no room for it (a phone held upright).
	self.codesStacked = size.X < CODES_ROW_MIN_WIDTH
	self.codesRoot.Position = if self.codesStacked
		then UDim2.fromOffset(12, CORNER_ROW)
		elseif short then UDim2.fromOffset(12 + 124 + 10 + 44 + 10, 12)
		else UDim2.fromOffset(12 + 124 + 10, 12)
	local layout = self.main:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	layout.FillDirection = if landscape then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, math.floor(gap))
	-- The Keepsake Menu (MOCKUP_CH05 B8) keeps the moon and the two friends clear: logo left and buttons right at the
	-- top in landscape; upright, both at the bottom (above the little house), under the square picture.
	local keepsake = self.house ~= nil
	layout.HorizontalFlex = if keepsake and landscape
		then Enum.UIFlexAlignment.SpaceBetween
		else Enum.UIFlexAlignment.None
	layout.VerticalAlignment = if not keepsake
		then Enum.VerticalAlignment.Center
		elseif landscape then Enum.VerticalAlignment.Top
		else Enum.VerticalAlignment.Bottom
	self.main.AutomaticSize = if keepsake then Enum.AutomaticSize.None else Enum.AutomaticSize.XY
	if keepsake then
		local house = self.sky:FindFirstChild("Keepsake") :: GuiObject?
		local top = self:cornerRow()
		local bottom = if landscape or not house then KEEPSAKE_MARGIN else house.AbsoluteSize.Y + KEEPSAKE_MARGIN * 2
		self.main.Size = UDim2.new(1, -KEEPSAKE_MARGIN * 2, 1, -(top + bottom))
		self.main.Position = UDim2.new(0.5, 0, 0.5, math.floor((top - bottom) / 2))
	else
		self.main.Size = UDim2.fromScale(0, 0)
		self:placeMain()
	end
end

-- The height the corner buttons take at the top: Codes adds a row under Support us.
function MenuView.cornerRow(self: MenuView): number
	return if self.codesStacked then CORNER_ROW * 2 - 12 else CORNER_ROW
end

-- Puts the main column under the corner buttons when the screen has the room for it, as low as it can otherwise
-- (centered as before when it fills the screen): the logo and the Level pill went under Settings on phones.
function MenuView.placeMain(self: MenuView)
	local height = self.content.AbsoluteSize.Y
	local mainHeight = self.main.AbsoluteSize.Y / math.max(self.pop.Scale, 0.01) -- the opening pop scales it
	if height <= 0 or mainHeight <= 0 or self.house then -- the Keepsake Menu fills the screen (layout)
		return
	end
	local free = height - mainHeight
	local top = math.max(free / 2, math.min(self:cornerRow(), free))
	self.main.Position = UDim2.new(0.5, 0, 0, math.floor(top + mainHeight / 2))
end

-- Called once the saved profile is known; until then Play shows "Loading…" and does nothing.
function MenuView.setReady(self: MenuView, best: number, level: number, title: string?)
	self.ready = true
	self.playButton.Text = "Play"
	Clay.pillLabel(self.bestPill).Text = `Best {Format.withCommas(best)}`
	Clay.pillLabel(self.levelPill).Text = if title then `Lv {level} · {title}` else `Lv {level}`
end

-- Shows the Ranked and Co-op buttons that are on, side by side on their row (one alone fills it; with neither the row
-- goes). Leaderboard keeps its own row.
function MenuView.setModes(self: MenuView, ranked: boolean, coop: boolean)
	self.showRanked = ranked
	self.showCoop = coop
	self:arrangeModes()
end

-- Lays the mode buttons out: Ranked and Co-op on their row and Leaderboard and the wardrobe under them, or on a short
-- screen all of them on one row (Leaderboard then reads "Top" to fit the narrower buttons). Each
-- takes an equal share of its row.
function MenuView.arrangeModes(self: MenuView)
	local short = self.short
	local leaderboardRoot = self.leaderboardRoot
	local wardrobeRoot = self.wardrobeRoot
	leaderboardRoot.Parent = if short then self.modeRow else self.secondaryRow
	wardrobeRoot.Parent = leaderboardRoot.Parent
	leaderboardRoot.LayoutOrder = 3
	self.leaderboardButton.Text = if short then "Top" else "Leaderboard"
	self.wardrobeButton.Text = "Cosmetic"
	self.rankedRoot.Visible = self.showRanked
	self.coopRoot.Visible = self.showCoop
	self.modeRow.Visible = short or self.showRanked or self.showCoop
	self.secondaryRow.Visible = not short
	local function share(count: number): UDim2
		return if count > 1
			then UDim2.new(1 / count, -math.floor(10 * (count - 1) / count), 1, 0)
			else UDim2.fromScale(1, 1)
	end
	local size = share((if self.showRanked then 1 else 0) + (if self.showCoop then 1 else 0) + (if short then 2 else 0))
	self.rankedRoot.Size = size
	self.coopRoot.Size = size
	leaderboardRoot.Size = if short then size else share(2)
	wardrobeRoot.Size = leaderboardRoot.Size
end

-- Paints the Ranked button locked (pale, like the other unavailable buttons) with `reason`, or normal again (nil).
-- A locked button still takes the press, to tell the player why.
function MenuView.setRankedLock(self: MenuView, reason: string?)
	self.rankedLock = reason
	Clay.setEnabled(self.rankedRoot, reason == nil)
	self.rankedButton.Active = true
	self.rankedButton.Selectable = true
	if reason == nil then
		self.noteToken += 1
		self.rankedNote.Visible = false
	end
end

-- Shows `text` under the mode buttons for a few seconds.
-- What a press on the locked Ranked button does instead of showing why it is locked: `handler` gets the note to show
-- (the PVP tutorial may be offered first, M33). Nil goes back to the note alone.
function MenuView.setRankedLockedHandler(self: MenuView, handler: ((showNote: () -> ()) -> ())?)
	self.rankedLockedHandler = handler
end

function MenuView.showRankedNote(self: MenuView, note: string)
	self.noteToken += 1
	local token = self.noteToken
	self.rankedNote.Text = note
	self.rankedNote.Visible = true
	task.delay(4, function()
		if token == self.noteToken then
			self.rankedNote.Visible = false
		end
	end)
end

-- The Co-op button on its own (Ranked off); see setModes.
function MenuView.setCoopVisible(self: MenuView, visible: boolean)
	self:setModes(self.showRanked, visible)
end

function MenuView.show(self: MenuView)
	self.shownAt = os.clock()
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	self:playFloaters()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.playButton
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed then
				return
			elseif self.photo and self.photo.Enabled then
				if PHOTO_CLOSE_KEYS[input.KeyCode] or PLAY_KEYS[input.KeyCode] then
					self:closePhoto()
				end
			elseif input.KeyCode == Enum.KeyCode.ButtonY and self.house then
				self:openPhoto()
			elseif PLAY_KEYS[input.KeyCode] and self.ready and os.clock() - self.shownAt > SHOW_KEY_GRACE then
				self.onPlay()
			end
		end)
	end
end

-- Starts the floating blocks, unless the menu is closed, silent, or the player asked for less motion. While the door
-- is open its block drifts on its own.
function MenuView.playFloaters(self: MenuView)
	local still = GuiService.ReducedMotionEnabled -- the player's Reduce Motion setting: the blocks stay still
	for _, tween in self.floaters do
		if still then
			tween:Cancel()
		elseif self.silent or not self.gui.Enabled then
			tween:Pause()
		else
			tween:Play()
		end
	end
	local drift = self.doorDrift
	if drift then
		if still then
			drift:Cancel()
		elseif self.gui.Enabled then
			drift:Play()
		else
			drift:Pause()
		end
	end
end

-- The Silence Secret's look (MOCKUP_CH05 A2): the menu stays as it is, mascot and all, but every floating block stops
-- where it is. With `onDoor` (the Liminal Lobby is open) one lavender block keeps drifting slowly, and pressing or
-- selecting that block calls onDoor.
function MenuView.setSilent(self: MenuView, on: boolean, onDoor: (() -> ())?)
	local door = if on then onDoor else nil
	self.silent = on
	self.onDoor = door
	local block = self.floaterFrames[DOOR]
	if self.doorDrift then
		self.doorDrift:Cancel()
		self.doorDrift:Destroy()
		self.doorDrift = nil
	end
	self.doorButton.Visible = door ~= nil
	self.playButton.NextSelectionLeft = if door then self.doorButton else nil
	self.doorButton.NextSelectionRight = self.playButton
	if door then
		local decor = DECOR[DOOR]
		local reach = DOOR_REACH
		self.doorDrift = TweenService:Create(block, DOOR_DRIFT, {
			Position = UDim2.new(decor.x, reach.X, decor.y, reach.Y),
		})
	elseif GuiService.SelectedObject == self.doorButton then
		GuiService.SelectedObject = self.playButton
	end
	self:playFloaters()
end

local KEEPSAKE_CELL = 12 -- pixels per cell of the little house
local PHOTO_CELL = 34 -- pixels per cell of the house in the Polaroid, until the crayon picture is uploaded
local PAIR_FLOAT = TweenInfo.new(3.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local PAIR_BOUNCE = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
local CORNER = 24 -- the keepsakes' distance from the screen's bottom-left corner
-- The Keepsake Menu's night palette (MOCKUP_CH05 B8).
local NIGHT_SKY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#0b1e4d")),
	ColorSequenceKeypoint.new(0.6, Color3.fromHex("#1d3570")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#22324a")),
})
local NIGHT_OUTLINE = Color3.fromHex("#0b1e4d")
local NIGHT_GROUND = Color3.fromHex("#0e231e") -- the mobile wallpaper's bottom edge, under it on a tall screen
local GROUND_FADE = 0.12 -- the part of the square wallpaper that fades into the ground
local NIGHT_LOGO = { Color3.fromHex("#fffbe6"), Color3.fromHex("#ffbe78") }
local NIGHT_BUTTONS: { [string]: { string } } = { -- button name -> face, lip, text
	Play = { "#f7ab7e", "#c4774c", "#1c1829" },
	Ranked = { "#f5e296", "#c2ae5c", "#1c1829" },
	Codes = { "#f5e296", "#c2ae5c", "#1c1829" },
	Coop = { "#82bcf7", "#4c86c4", "#0f2242" },
	Leaderboard = { "#a4d68c", "#6ea356", "#152e16" },
	Wardrobe = { "#b5c2f7", "#7b8ac7", "#131d40" },
	Support = { "#163068", "#091a45", "#eef7e6" },
	HowToPlay = { "#163068", "#091a45", "#fffbe6" },
}
local NIGHT_PILLS = { -- pill name -> background, outline, text
	Best = { "#0f2560", "#e2efcc", "#fffbe8" },
	Level = { "#14306a", "#f5e296", "#fff2ba" },
}
-- Fireflies from the preview (ch05_revised_preview.html): x and y as fractions of the picture, radius (px), color,
-- phase and speed. Wide screens use the PC list over the whole screen; upright ones the mobile list over the square
-- picture at the top, clear of the buttons below.
type Firefly = { x: number, y: number, r: number, color: string, phase: number, speed: number }
local PC_FIREFLIES: { Firefly } = {
	{ x = 0.14, y = 0.72, r = 3.4, color = "#fff9d6", phase = 0.0, speed = 1.0 },
	{ x = 0.28, y = 0.84, r = 2.8, color = "#d8f09c", phase = 1.2, speed = 0.85 },
	{ x = 0.42, y = 0.78, r = 3.6, color = "#fff4bd", phase = 2.1, speed = 0.9 },
	{ x = 0.57, y = 0.75, r = 3.0, color = "#a8e6ff", phase = 3.3, speed = 1.1 },
	{ x = 0.72, y = 0.86, r = 2.6, color = "#fff9d6", phase = 4.1, speed = 0.8 },
	{ x = 0.86, y = 0.76, r = 3.2, color = "#d8f09c", phase = 5.0, speed = 0.95 },
	{ x = 0.36, y = 0.30, r = 2.4, color = "#eef9ff", phase = 1.8, speed = 0.7 },
	{ x = 0.64, y = 0.24, r = 2.5, color = "#fff9d6", phase = 2.9, speed = 0.75 },
	{ x = 0.49, y = 0.56, r = 2.8, color = "#ffe9a8", phase = 0.7, speed = 0.9 },
}
local MOBILE_FIREFLIES: { Firefly } = {
	{ x = 0.16, y = 0.16, r = 2.8, color = "#fff9d6", phase = 0.2, speed = 0.85 },
	{ x = 0.82, y = 0.22, r = 3.1, color = "#eef9ff", phase = 1.5, speed = 0.9 },
	{ x = 0.22, y = 0.34, r = 2.6, color = "#a8e6ff", phase = 2.4, speed = 0.75 },
	{ x = 0.76, y = 0.41, r = 3.4, color = "#fff4bd", phase = 0.9, speed = 1.0 },
	{ x = 0.32, y = 0.47, r = 3.0, color = "#d8f09c", phase = 3.1, speed = 0.95 },
	{ x = 0.64, y = 0.50, r = 2.8, color = "#fff9d6", phase = 4.2, speed = 0.8 },
	{ x = 0.08, y = 0.62, r = 2.8, color = "#ffe9a8", phase = 1.9, speed = 0.9 },
	{ x = 0.92, y = 0.68, r = 3.0, color = "#d8f09c", phase = 5.1, speed = 0.85 },
	{ x = 0.48, y = 0.90, r = 3.4, color = "#fff9d6", phase = 0.5, speed = 1.0 },
	{ x = 0.74, y = 0.88, r = 3.2, color = "#d8f09c", phase = 2.7, speed = 0.9 },
	{ x = 0.86, y = 0.94, r = 2.6, color = "#fff4bd", phase = 3.8, speed = 0.8 },
}
-- The glow, as rings from the outside in (diameter as a fraction of the glow's, opacity), stacked so it fades out
-- from the middle like the preview's radial gradient; a small white core on top.
local FIREFLY_RINGS = { { 1, 0.06 }, { 0.82, 0.085 }, { 0.64, 0.14 }, { 0.48, 0.19 }, { 0.34, 0.27 }, { 0.22, 0.36 } }
local FIREFLY_GLOW = 8.4 -- the glow's diameter, in radii
local FIREFLY_CORE = 1.1 / FIREFLY_GLOW -- the white core's diameter, as a fraction of the glow's
local FIREFLY_UNIT = 461 -- the preview's sizes and drift are in pixels of a picture this tall
-- The night wind from the preview: faint wavy ribbons drifting left to right across the picture, one at a time-ish.
-- y as a fraction of the picture; wave height, length and step in the preview's pixels; speed in pictures a second;
-- phase; opacity at the ribbon's middle.
local WIND_WISPS = {
	{ y = 0.36, amp = 14, len = 110, speed = 0.032, phase = 0.0, opacity = 0.14 },
	{ y = 0.54, amp = 10, len = 90, speed = 0.026, phase = 2.4, opacity = 0.12 },
	{ y = 0.86, amp = 8, len = 120, speed = 0.038, phase = 4.1, opacity = 0.18 },
}
local WIND_STEP = 8 -- pixels between the ribbon's points
local WIND_COLOR = Color3.fromRGB(238, 252, 232)

export type Keepsake = { pc: string, mobile: string, crayon: string }

local function block(parent: Instance, color: number, x: number, y: number, cell: number): Frame
	local frame = create("Frame", {
		Name = "Block",
		Position = UDim2.fromOffset(x * cell, y * cell),
		Size = UDim2.fromOffset(cell * (1 - Theme.Spacing.CellInset), cell * (1 - Theme.Spacing.CellInset)),
		BorderSizePixel = 0,
		Parent = parent,
	}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
	Block.decorate(frame)
	Block.paint(frame, color)
	return frame
end

-- Draws the house's pieces into `parent` at `cell` pixels a cell, from its top-left; returns its size in pixels.
local function drawHouse(parent: Instance, house: { any }, cell: number): Vector2
	local minX, minY, maxX, maxY = math.huge, math.huge, 0, 0
	for _, piece in house do
		for _, at in piece.cells do
			minX, minY = math.min(minX, at.x), math.min(minY, at.y)
			maxX, maxY = math.max(maxX, at.x), math.max(maxY, at.y)
		end
	end
	for _, piece in house do
		local shape = Pieces.BY_ID[piece.id]
		for _, at in piece.cells do
			block(parent, if shape then shape.color else 1, at.x - minX, at.y - minY, cell)
		end
	end
	return Vector2.new((maxX - minX + 1) * cell, (maxY - minY + 1) * cell)
end

local function dot(parent: Instance, x: number, y: number, side: number, color: Color3, transparency: number): Frame
	return create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromOffset(side, side),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = parent,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end

-- The logo, pills and buttons in the night palette (`on`), or back in their own colors.
function MenuView.paintNight(self: MenuView, on: boolean)
	local colors = Theme.Colors
	self.logoTop.TextColor3 = if on then NIGHT_LOGO[1] else colors.Text
	self.logoBottom.TextColor3 = if on then NIGHT_LOGO[2] else colors.Button
	local topStroke = self.logoTop:FindFirstChildOfClass("UIStroke")
		or create("UIStroke", { Thickness = 5, LineJoinMode = Enum.LineJoinMode.Round, Parent = self.logoTop })
	topStroke.Color = NIGHT_OUTLINE
	topStroke.Enabled = on;
	(self.logoBottom:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = if on then NIGHT_OUTLINE else colors.Outline
	for name, pill in { Best = self.bestPill, Level = self.levelPill } do
		local night = NIGHT_PILLS[name]
		pill.BackgroundColor3 = if on then Color3.fromHex(night[1]) else colors.Panel;
		(pill:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = if on
			then Color3.fromHex(night[2])
			else colors.Outline
		Clay.pillLabel(pill).TextColor3 = if on
			then Color3.fromHex(night[3])
			elseif name == "Level" then colors.Title
			else colors.Text
	end
	for _, face in
		{
			self.playButton,
			self.rankedButton,
			self.coopButton,
			self.leaderboardButton,
			self.wardrobeButton,
			self.helpButton,
			self.supportButton,
			self.codesButton,
		}
	do
		local root = face.Parent :: Frame
		local night = NIGHT_BUTTONS[root.Name]
		Clay.setColors(
			root,
			if on and night
				then {
					face = Color3.fromHex(night[1]),
					lip = Color3.fromHex(night[2]),
					text = Color3.fromHex(night[3]),
					outline = NIGHT_OUTLINE,
				}
				else nil
		)
	end
	self.rankedNote.TextColor3 = if on then Color3.fromHex("#dfe6ff") else colors.TextMuted
end

-- The Keepsake Menu (MOCKUP_CH05 B8), worn with the Moonlit Keepsake wallpaper after the ARG's ending: a night sky (its
-- picture once uploaded, else a gradient with a moon) with fireflies, no mascot or tagline, the night palette, and in
-- the bottom-left corner the little house of The Promise, which opens a Polaroid, beside a floating pink and blue pair
-- that bounces when pressed. Nil and nil: the usual Sky menu.
function MenuView.setKeepsake(self: MenuView, keepsake: Keepsake?, house: { any }?)
	for _, tween in self.endingTweens do
		tween:Cancel()
	end
	for _, instance in self.ending do
		instance:Destroy()
	end
	if self.endingResize then
		self.endingResize:Disconnect()
	end
	if self.endingLoop then
		self.endingLoop:Disconnect()
	end
	self.ending, self.endingTweens, self.endingResize, self.endingLoop = {}, {}, nil, nil
	local on = keepsake ~= nil and house ~= nil
	self.house = if on then house else nil
	self.crayon = if keepsake then keepsake.crayon else ""
	if not on then
		self:closePhoto()
	end
	self.mascot.Visible = not on
	self.tagline.Visible = not on
	for _, child in self.sky:GetChildren() do
		if child.Name == "Cloud" then
			(child :: Frame).Visible = not on
		end
	end
	for _, frame in self.floaterFrames do
		frame.Visible = not on
	end
	self:paintNight(on)
	-- The backdrop draws by global ZIndex: the night (0) shows only through a see-through sky (1).
	self.sky.BackgroundTransparency = if on then 1 else 0
	if not keepsake or not house then
		self:layout()
		return
	end
	local still = GuiService.ReducedMotionEnabled

	local night = create("Frame", {
		Name = "Night",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = self.sky,
	}, { create("UIGradient", { Rotation = 90, Color = NIGHT_SKY }) })
	table.insert(self.ending, night)
	if keepsake.pc ~= "" or keepsake.mobile ~= "" then
		local picture = create("ImageLabel", {
			Name = "Wallpaper",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop,
			ZIndex = 1,
			Parent = night,
		})
		-- Upright, the square picture keeps its shape at the top (MOCKUP_CH05 B8) and fades into the grass below, so the
		-- buttons at the bottom stay under the two friends instead of over them.
		local ground = create("Frame", {
			Name = "Ground",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			BackgroundColor3 = NIGHT_GROUND,
			BorderSizePixel = 0,
			ZIndex = 0,
			Parent = night,
		})
		local fade = create("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1 - GROUND_FADE, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = picture,
		})
		local function fit()
			local size = self.sky.AbsoluteSize
			local wide = size.X >= size.Y
			picture.Image = if (wide and keepsake.pc ~= "") or keepsake.mobile == ""
				then keepsake.pc
				else keepsake.mobile
			local square = not wide and keepsake.mobile ~= ""
			picture.SizeConstraint = if square then Enum.SizeConstraint.RelativeXX else Enum.SizeConstraint.RelativeXY
			fade.Enabled = square
			ground.Visible = square
			ground.Size = UDim2.new(1, 0, 1, -math.floor(size.X * (1 - GROUND_FADE)))
		end
		fit()
		self.endingResize = self.sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	else
		-- Until the wallpaper is uploaded: a full moon with a soft halo, and a few stars.
		local moon = create("Frame", {
			Name = "Moon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.2),
			Size = UDim2.fromScale(0.13, 0.13),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			BackgroundColor3 = Color3.fromHex("#fff6d6"),
			BorderSizePixel = 0,
			ZIndex = 1,
			Parent = night,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		create("Frame", {
			Name = "Halo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1.8, 1.8),
			BackgroundColor3 = Color3.fromHex("#fff6d6"),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			ZIndex = 0,
			Parent = moon,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local random = Random.new(7) -- the same stars every time
		for _ = 1, 16 do
			dot(
				night,
				random:NextNumber(0.03, 0.97),
				random:NextNumber(0.03, 0.5),
				random:NextInteger(2, 3),
				Color3.new(1, 1, 1),
				random:NextNumber(0.1, 0.5)
			)
		end
	end

	-- Fireflies (as in the preview): each drifts on its own slow loop and glows on and off, moved every frame while the
	-- menu shows. Rebuilt when the screen turns, since wide and upright screens use different lists.
	local flies: { { fly: Frame, firefly: Firefly, rings: { Frame } } } = {}
	local upright: boolean? = nil
	local function build()
		local size = self.sky.AbsoluteSize
		local nowUpright = size.X < size.Y
		if nowUpright == upright then
			return
		end
		upright = nowUpright
		for _, entry in flies do
			entry.fly:Destroy()
		end
		table.clear(flies)
		for _, firefly in if nowUpright then MOBILE_FIREFLIES else PC_FIREFLIES do
			local fly = create("Frame", {
				Name = "Firefly",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 2,
				Parent = night,
			})
			local rings = {}
			for _, ring in FIREFLY_RINGS do
				local layer = dot(fly, 0.5, 0.5, 0, Color3.fromHex(firefly.color), 1)
				layer.Size = UDim2.fromScale(ring[1], ring[1])
				layer.ZIndex = 2 -- over the wallpaper (1); the backdrop draws by global ZIndex
				table.insert(rings, layer)
			end
			local core = dot(fly, 0.5, 0.5, 0, Color3.new(1, 1, 1), 1)
			core.Size = UDim2.fromScale(FIREFLY_CORE, FIREFLY_CORE)
			core.ZIndex = 3
			table.insert(rings, core)
			table.insert(flies, { fly = fly, firefly = firefly, rings = rings })
		end
	end
	-- Each ribbon is a chain of thin rounded bars between the points of its wave, brightest in the middle.
	local wisps: { { segments: { Frame } } } = {}
	for _, wisp in WIND_WISPS do
		local segments = {}
		for _ = 1, wisp.len // WIND_STEP do
			table.insert(
				segments,
				create("Frame", {
					Name = "Wind",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = WIND_COLOR,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ZIndex = 2,
					Parent = night,
				}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
			)
		end
		table.insert(wisps, { segments = segments })
	end
	local function step(t: number)
		local size = self.sky.AbsoluteSize
		local area = if upright then Vector2.new(size.X, size.X) else size -- the square picture, upright
		local unit = math.min(area.X, area.Y) / FIREFLY_UNIT
		for index, wisp in WIND_WISPS do
			local progress = (t * wisp.speed + wisp.phase) % 1.35 - 0.18
			local fade = math.sin(math.clamp(progress, 0, 1) * math.pi)
			local segments = wisps[index].segments
			local function point(i: number): Vector2
				local x = progress * area.X + i * WIND_STEP * unit
				return Vector2.new(x, wisp.y * area.Y + math.sin(x / unit * 0.025 - t * 1.4) * wisp.amp * unit)
			end
			local from = point(0)
			for i, segment in segments do
				local to = point(i)
				local along = (i - 0.5) / #segments
				local delta = to - from
				segment.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
				segment.Size = UDim2.fromOffset(delta.Magnitude + 1, math.max(1, 2 * unit))
				segment.Rotation = math.deg(math.atan2(delta.Y, delta.X))
				segment.BackgroundTransparency = 1 - wisp.opacity * fade * (1 - math.abs(2 * along - 1))
				from = to
			end
		end
		for _, entry in flies do
			local f = entry.firefly
			local x = f.x * area.X + (math.sin(t * f.speed + f.phase) * 14 + math.cos(t * 0.4 + f.phase) * 6) * unit
			local y = f.y * area.Y + math.cos(t * f.speed * 0.8 + f.phase) * 11 * unit
			local glowSize = f.r * FIREFLY_GLOW * unit
			entry.fly.Position = UDim2.fromOffset(x, y)
			entry.fly.Size = UDim2.fromOffset(glowSize, glowSize)
			local glow = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2.1 + f.phase * 2))
			for index, ring in entry.rings do
				local opacity = if index <= #FIREFLY_RINGS then FIREFLY_RINGS[index][2] else 1
				ring.BackgroundTransparency = 1 - opacity * glow
			end
		end
	end
	build()
	step(1.2)
	if not still then
		local started = os.clock()
		self.endingLoop = RunService.RenderStepped:Connect(function()
			if self.backdrop.Enabled then
				build()
				step(os.clock() - started)
			end
		end)
	else
		self.endingLoop = self.sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			build()
			step(1.2)
		end)
	end

	local keepsakeButton = create("TextButton", {
		Name = "Keepsake",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, CORNER, 1, -CORNER),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false, -- the gamepad's Y opens it
		Text = "",
		ZIndex = 3,
		Parent = self.sky,
	})
	local size = drawHouse(keepsakeButton, house, KEEPSAKE_CELL)
	keepsakeButton.Size = UDim2.fromOffset(size.X, size.Y)
	keepsakeButton.Activated:Connect(function()
		self:openPhoto()
	end)
	local pairX = CORNER + size.X + 10
	local pair = create("TextButton", {
		Name = "Pair",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, pairX, 1, -CORNER),
		Size = UDim2.fromOffset(DECOR_CELL * 2, DECOR_CELL),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 3,
		Parent = self.sky,
	})
	local pink, blue = block(pair, 5, 0, 0, DECOR_CELL), block(pair, 2, 1, 0, DECOR_CELL)
	pair.Activated:Connect(function()
		Audio.play("place", nil, true) -- a note of the Music Box set, worn or not
		for index, piece in { pink, blue } do
			task.delay((index - 1) * 0.08, function()
				TweenService:Create(piece, PAIR_BOUNCE, { Position = piece.Position - UDim2.fromOffset(0, 12) }):Play()
			end)
		end
	end)
	table.insert(self.ending, keepsakeButton)
	table.insert(self.ending, pair)
	if not still then
		local float = TweenService:Create(pair, PAIR_FLOAT, { Position = UDim2.new(0, pairX, 1, -CORNER - 18) })
		table.insert(self.endingTweens, float)
		float:Play()
	end
	self:layout() -- after the house, whose height an upright screen keeps free
end

-- The Polaroid (MOCKUP_CH05 B8): River's crayon picture "★ The Promise", tilted, over a dim night. Closed by its X,
-- a press outside it, Escape/Backspace/Enter or the gamepad B.
function MenuView.openPhoto(self: MenuView)
	local house = self.house
	if not house or not self.gui.Enabled then
		return
	end
	if self.photo then
		self.photo:Destroy() -- built again: the crayon picture or the house may have changed
	end
	local ink = Color3.fromHex("#4e3d4a")
	local paper = Color3.fromHex("#fffbf3")
	local picture: GuiObject
	if self.crayon ~= "" then
		picture =
			create("ImageLabel", { Image = self.crayon, ScaleType = Enum.ScaleType.Crop, BackgroundColor3 = paper })
	else
		picture = create("Frame", { BackgroundColor3 = paper })
		local drawing = create("Frame", {
			Name = "House",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			BackgroundTransparency = 1,
			Parent = picture,
		})
		local size = drawHouse(drawing, house, PHOTO_CELL)
		drawing.Size = UDim2.fromOffset(size.X, size.Y)
	end
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(12, 12)
	picture.Size = UDim2.new(1, -24, 1, -24 - 40)
	picture.BorderSizePixel = 0
	create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = picture })
	create("UIStroke", { Color = Color3.fromHex("#e6dcd0"), Thickness = 2, Parent = picture })
	local close = Clay.iconButton({ name = "Close", image = Theme.Images.Close })
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -4, 0, 4)
	close.Size = UDim2.fromOffset(36, 36)
	close.ZIndex = 3
	local card = create("Frame", {
		Name = "Polaroid",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 352),
		Rotation = -1.2,
		BackgroundColor3 = paper,
		BorderSizePixel = 0,
		Active = true, -- a press on the photo itself doesn't close it
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 16) }),
		create("UIStroke", { Color = ink, Thickness = 3 }),
		create("UIScale", { Name = "Pop" }),
		create("Frame", { -- the lavender washi tape holding it
			Name = "Tape",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(64, 16),
			BackgroundColor3 = Color3.fromHex("#c9b6f2"),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 2,
		}),
		picture,
		create("TextLabel", {
			Name = "Caption",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -10),
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextSize = 18,
			TextColor3 = ink,
			Text = "★ The Promise",
		}),
		close,
	})
	local dim = create("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#0d1429"),
		BackgroundTransparency = 0.32,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	})
	local photo = create("ScreenGui", {
		Name = "KeepsakePhoto",
		DisplayOrder = 14,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, { dim, card })
	photo.IgnoreGuiInset = true
	photo.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it
	dim.Activated:Connect(function()
		self:closePhoto()
	end)
	close.Activated:Connect(function()
		self:closePhoto()
	end)
	photo.Parent = self.gui.Parent
	self.photo = photo
	Clay.popIn(card:FindFirstChild("Pop") :: UIScale, 0.9, Theme.Motion.Panel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = close
	end
end

function MenuView.closePhoto(self: MenuView)
	local photo = self.photo
	if not photo or not photo.Enabled then
		return
	end
	photo.Enabled = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(photo) then
		GuiService.SelectedObject = if self.gui.Enabled then self.playButton else nil
	end
end

-- For the Studio debug bridge: whether the Polaroid is showing.
function MenuView.isPhotoOpen(self: MenuView): boolean
	return self.photo ~= nil and self.photo.Enabled
end

-- For the Studio debug bridge: as if the door's block were pressed. False when there is no door.
function MenuView.pressDoor(self: MenuView): boolean
	local onDoor = self.onDoor
	if onDoor and self.gui.Enabled then
		onDoor()
		return true
	end
	return false
end

function MenuView.hide(self: MenuView)
	self:closePhoto()
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	for _, tween in self.floaters do
		tween:Pause()
	end
	if self.doorDrift then
		self.doorDrift:Pause()
	end
	local selected = GuiService.SelectedObject
	if
		selected == self.playButton
		or selected == self.leaderboardButton
		or selected == self.coopButton
		or selected == self.rankedButton
		or selected == self.helpButton
		or selected == self.supportButton
		or selected == self.codesButton
		or selected == self.settingsButton
		or selected == self.wardrobeButton
		or selected == self.doorButton
	then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

function MenuView.isOpen(self: MenuView): boolean
	return self.gui.Enabled
end

function MenuView.destroy(self: MenuView)
	self:hide()
	self:setKeepsake(nil, nil)
	if self.photo then
		self.photo:Destroy()
	end
	for _, connection in self.connections do
		connection:Disconnect()
	end
	for _, tween in self.floaters do
		tween:Destroy()
	end
	self.backdrop:Destroy()
	self.gui:Destroy()
end

return MenuView
