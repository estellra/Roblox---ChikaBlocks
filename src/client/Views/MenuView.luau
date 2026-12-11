--!strict
-- Main menu, as in the mockups: the two-line logo and the mascot, a Best pill and a level pill, Play and
-- Leaderboard (with Wardrobe beside it), Ranked and Co-op when those are on, a Tutorial button, small Support us and
-- Codes (redeem codes) buttons in the other top corner, and blocks floating on the sky behind. Landscape puts the logo
-- and mascot beside the buttons; portrait stacks them.
-- Play works by click/tap, Enter or Space, and the gamepad A button (Play is selected for gamepads).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Clay = require("./Clay")
local Format = require("./Format")
local Block = require("./Block")
local PieceView = require("./PieceView")
local Theme = require("./Theme")
local create = require("./Create")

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
local DOOR = 1 -- the block that keeps drifting when the menu goes quiet: the Liminal Lobby's door (PHASE10)
local DOOR_DRIFT = TweenInfo.new(7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local DOOR_REACH = 36 -- pixels it drifts toward the mascot (further runs into the logo on a wide screen)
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
		ending: { Instance }, -- after the ARG's ending: the picture, the little house and its pair of blocks
		endingTweens: { Tween },
		endingResize: RBXScriptConnection?, -- keeps the picture covering the screen
		silent: boolean, -- the Silence Secret's look (PHASE10): the mascot sad, the blocks still
		doorButton: TextButton, -- over the DOOR block; only there while the door is open
		doorDrift: Tween?,
		onDoor: (() -> ())?,
		ready: boolean, -- false until the saved profile has arrived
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
	local wardrobeRoot = secondaryButton("Wardrobe", "Wardrobe", 4)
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
		actionsWidth = math.clamp(size.X * 0.34, 240, 380)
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
	self:placeMain()
end

-- Puts the main column under the corner buttons when the screen has the room for it, as low as it can otherwise
-- (centered as before when it fills the screen): the logo and the Level pill went under Settings on phones.
function MenuView.placeMain(self: MenuView)
	local height = self.content.AbsoluteSize.Y
	local mainHeight = self.main.AbsoluteSize.Y / math.max(self.pop.Scale, 0.01) -- the opening pop scales it
	if height <= 0 or mainHeight <= 0 then
		return
	end
	local free = height - mainHeight
	local cornerRow = if self.codesStacked then CORNER_ROW * 2 - 12 else CORNER_ROW -- Codes adds a row under Support us
	local top = math.max(free / 2, math.min(cornerRow, free))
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
-- screen all of them on one row (Leaderboard then reads "Top" and Wardrobe "Skins" to fit the narrower buttons). Each
-- takes an equal share of its row.
function MenuView.arrangeModes(self: MenuView)
	local short = self.short
	local leaderboardRoot = self.leaderboardRoot
	local wardrobeRoot = self.wardrobeRoot
	leaderboardRoot.Parent = if short then self.modeRow else self.secondaryRow
	wardrobeRoot.Parent = leaderboardRoot.Parent
	leaderboardRoot.LayoutOrder = 3
	self.leaderboardButton.Text = if short then "Top" else "Leaderboard"
	self.wardrobeButton.Text = if short then "Skins" else "Wardrobe"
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
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	self:playFloaters()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.playButton
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and PLAY_KEYS[input.KeyCode] and self.ready then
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

-- The Silence Secret's look: the mascot loses its smile and every floating block stops where it is. With `onDoor`
-- (the Liminal Lobby is open) the mascot turns toward one block that keeps drifting its way (Theme.Images.MascotAside;
-- until it exists the mascot is only sad: Rotation isn't drawn here), and pressing or selecting that block calls onDoor.
function MenuView.setSilent(self: MenuView, on: boolean, onDoor: (() -> ())?)
	local door = if on then onDoor else nil
	self.silent = on
	self.onDoor = door
	local aside = Theme.Images.MascotAside
	self.mascot.Image = if door and aside ~= ""
		then aside
		elseif on then Theme.Images.MascotSad
		else Theme.Images.MascotHappy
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
		local from = block.AbsolutePosition + block.AbsoluteSize / 2
		local to = self.mascot.AbsolutePosition + self.mascot.AbsoluteSize / 2
		local reach = (to - from).Unit * DOOR_REACH
		self.doorDrift = TweenService:Create(block, DOOR_DRIFT, {
			Position = UDim2.new(decor.x, reach.X, decor.y, reach.Y),
		})
	elseif GuiService.SelectedObject == self.doorButton then
		GuiService.SelectedObject = self.playButton
	end
	self:playFloaters()
end

local KEEPSAKE_CELL = 12 -- pixels per cell of the little house
local PAIR_FLOAT = TweenInfo.new(3.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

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

-- After the ARG's ending (ARG_LORE 7.4): the picture as the sky (when `picture` is given), and apart from it a little
-- house of blocks with a pink and a blue block floating side by side. Nil and nil take them away. Placeholder
-- placement until the menu's mockup (PHASE10 "Cần mockup UI").
function MenuView.setEnding(self: MenuView, house: { any }?, picture: { string }?)
	for _, tween in self.endingTweens do
		tween:Cancel()
	end
	for _, instance in self.ending do
		instance:Destroy()
	end
	if self.endingResize then
		self.endingResize:Disconnect()
	end
	self.ending, self.endingTweens, self.endingResize = {}, {}, nil
	-- The backdrop draws by global ZIndex: the picture (0) shows only through a see-through sky (1).
	self.sky.BackgroundTransparency = if picture then 1 else 0
	if picture then
		local size = math.sqrt(#picture)
		local wallpaper = create("Frame", {
			Name = "Wallpaper",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 0, -- under the clouds and the floating blocks
			Parent = self.sky,
		})
		-- Square, as wide as the screen's longer side: it covers the screen.
		local function cover()
			local size = self.sky.AbsoluteSize
			wallpaper.SizeConstraint = if size.X >= size.Y
				then Enum.SizeConstraint.RelativeXX
				else Enum.SizeConstraint.RelativeYY
		end
		cover()
		self.endingResize = self.sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(cover)
		for index, hex in picture do
			if hex ~= "" then
				create("Frame", {
					Position = UDim2.fromScale(((index - 1) % size) / size, math.floor((index - 1) / size) / size),
					Size = UDim2.fromScale(1 / size, 1 / size),
					BackgroundColor3 = Color3.fromHex(hex),
					BorderSizePixel = 0,
					ZIndex = 0,
					Parent = wallpaper,
				})
			end
		end
		table.insert(self.ending, wallpaper)
	end
	if house then
		local minX, minY, maxX, maxY = math.huge, math.huge, 0, 0
		for _, piece in house do
			for _, cell in piece.cells do
				minX, minY = math.min(minX, cell.x), math.min(minY, cell.y)
				maxX, maxY = math.max(maxX, cell.x), math.max(maxY, cell.y)
			end
		end
		local keepsake = create("Frame", {
			Name = "Keepsake",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.2, 0.97), -- under the mascot's corner, clear of the buttons
			Size = UDim2.fromOffset((maxX - minX + 1) * KEEPSAKE_CELL, (maxY - minY + 1) * KEEPSAKE_CELL),
			BackgroundTransparency = 1,
			Parent = self.sky,
		})
		for _, piece in house do
			local shape = Pieces.BY_ID[piece.id]
			for _, cell in piece.cells do
				block(keepsake, if shape then shape.color else 1, cell.x - minX, cell.y - minY, KEEPSAKE_CELL)
			end
		end
		local pair = create("Frame", {
			Name = "Pair",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.29, 0.95),
			Size = UDim2.fromOffset(DECOR_CELL * 2, DECOR_CELL),
			BackgroundTransparency = 1,
			Parent = self.sky,
		})
		block(pair, 5, 0, 0, DECOR_CELL) -- pink
		block(pair, 2, 1, 0, DECOR_CELL) -- blue
		table.insert(self.ending, keepsake)
		table.insert(self.ending, pair)
		if not GuiService.ReducedMotionEnabled then
			local float = TweenService:Create(pair, PAIR_FLOAT, { Position = UDim2.new(0.29, 0, 0.95, -18) })
			table.insert(self.endingTweens, float)
			float:Play()
		end
	end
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
	self:setEnding(nil, nil)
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
