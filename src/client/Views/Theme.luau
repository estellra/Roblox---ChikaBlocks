--!strict
-- Design tokens. Views read colors, fonts, text sizes, radii, spacing and image ids only from here, so a
-- purchasable theme (phase 4) changes these values without touching view code. The values follow the Figma
-- mockups (ChikaBlocks-UI, page Foundations): soft pastel surfaces, dark brown outlines, chunky buttons.

export type Theme = {
	Text: {
		GameTitle: string,
		LogoLines: { string }, -- the two lines of the logo, top to bottom
	},
	Colors: {
		Background: Color3, -- the sky behind everything, top (see SkyBottom)
		SkyBottom: Color3,
		Cloud: Color3,
		Outline: Color3, -- outlines of buttons, panels and the board
		Board: Color3,
		CellEmpty: Color3,
		TraySlot: Color3,
		Text: Color3,
		TextMuted: Color3,
		Overlay: Color3, -- scrim behind panels
		Panel: Color3,
		Button: Color3, -- primary button: face, lip underneath, text
		ButtonShadow: Color3,
		ButtonText: Color3,
		ButtonSecondary: Color3,
		ButtonSecondaryShadow: Color3,
		ButtonSecondaryText: Color3,
		ButtonDisabled: Color3, -- a button that can't be pressed right now: pale face and lip, grey text and outline
		ButtonDisabledShadow: Color3,
		ButtonDisabledText: Color3,
		ButtonDisabledOutline: Color3,
		RowBorder: Color3, -- the thin edge of a white list row
		Lavender: Color3, -- soft purple card (the Co-op room), edged with Title
		CoopArt: Color3, -- the Co-op screen's picture: pink, with a soft pink edge
		CoopArtEdge: Color3,
		FriendsButton: Color3, -- the Co-op screen's Invite friends: lavender face and lip
		FriendsButtonShadow: Color3,
		Online: Color3, -- the dot on an avatar of somebody in this server
		PartnerCard: Color3, -- the Co-op partner's side of the tray
		Reward: Color3, -- gold: revive, combo
		RewardShadow: Color3,
		RewardText: Color3,
		MedalSilver: Color3, -- second place on the leaderboard (first is Reward gold)
		MedalBronze: Color3,
		Selection: Color3, -- outline of the tray slot chosen with keyboard or gamepad
		Hand: Color3, -- tutorial hint pointer
		Gain: Color3, -- floating "+points" text
		Combo: Color3, -- floating "Combo xN" text
		Title: Color3, -- the player's title and newly unlocked titles
		ExpTrack: Color3, -- EXP bar background
		ExpFill: Color3,
		Pieces: { Color3 }, -- indexed by Piece.color (1..Config.COLOR_COUNT), then PVP garbage (Config.PVP.GARBAGE_COLOR)
		PieceOutlines: { Color3 }, -- the darker edge of each piece color
		Tiers: { [string]: Color3 }, -- the badge of each rank tier (Config.PVP.TIERS ids)
		RankUp: Color3, -- a rise in rank points
		RankDown: Color3, -- a fall in rank points
		Paper: Color3, -- a note in the Liminal Lobby (PHASE10)
		Faded: Color3, -- the old-photo wash over the Liminal Lobby
		HintFill: Color3, -- where the floor goes in the match against ■■■ (MOCKUP_CH05 A4)
		HintEdge: Color3,
	},
	Transparency: {
		Overlay: number,
		TraySlot: number,
		TraySlotEmpty: number, -- a slot whose piece is in hand or placed
		Ghost: number, -- where the dragged piece would land
		PartnerAim: number, -- where the Co-op partner's held piece would land
		Blocked: number, -- a piece held with keys over cells it can't land on
		NoMoves: number, -- board dimmer at game over
		Echo: number, -- the Third Player's faded blocks on the board (PHASE10)
		EchoGhost: number, -- the fill of a remembered piece's ghost (The Forgotten Move, The Board Remembers)
		Hint: number, -- the fill of the floor's dashed outline in the match against ■■■
		Faded: number, -- the Liminal Lobby's wash, before the ending
	},
	Motion: { -- durations in seconds
		Pickup: number,
		Return: number,
		PlacePop: number,
		PlaceStep: number, -- between one cell of a placed piece and the next
		Land: number, -- the dropped piece gliding into its cells
		Clear: number,
		ClearStep: number, -- per cell of distance, as a clear spreads out from the placed piece
		Punch: number, -- the board settling after a clear of two lines or more
		Accent: number, -- the partner's piece's outline fading back to normal
		GhostGlide: number, -- the landing ghost moving from one cell to the next
		LinePop: number, -- a line the held piece would complete lighting up
		Deal: number, -- a new piece popping into the tray
		DealStep: number, -- between one tray slot and the next
		Turn: number, -- a piece turning in the tray
		WaitDelay: number, -- how long the tray stays empty before it shows it is waiting for a new set
		WaitPulse: number, -- one breath of an empty slot while it waits
		WaitStep: number, -- between one waiting slot's breath and the next
		SlotFade: number,
		Gain: number,
		ScoreCount: number, -- the score counting up to its new value
		ScorePop: number,
		FinalScoreCount: number, -- the final score counting up on the game over panel
		Panel: number, -- a panel or screen arriving
		Dim: number, -- the dimmer under a panel fading
		NoMovesFade: number,
		GameOverDelay: number, -- from the losing move to the game over panel
		HandMove: number, -- tutorial pointer sliding from the tray to the board
		HandPause: number,
		LessonSwap: number, -- from the move that passes a tutorial lesson to the next board
		Tip: number, -- how long the tutorial's card praises a move
		ExpFill: number, -- EXP bar filling up on the game over panel (per segment)
		ButtonPress: number,
		ButtonRelease: number,
	},
	Fonts: {
		Title: Font, -- headings, score, buttons (Fredoka)
		Body: Font, -- body text (Nunito Bold)
		Label: Font, -- small labels (Nunito ExtraBold)
	},
	TextSize: {
		ScoreMin: number,
		ScoreMax: number,
		HudLabelMin: number,
		HudLabelMax: number,
		GainMin: number,
		GainMax: number,
		HintMin: number,
		HintMax: number,
		MenuTitle: number,
		Label: number,
		Title: number,
		Button: number,
	},
	Radius: {
		Board: UDim,
		Cell: UDim,
		TraySlot: UDim,
		Panel: UDim,
		Button: UDim,
	},
	Stroke: { -- outline thickness in pixels
		Button: number,
		Panel: number,
		Pill: number,
	},
	Spacing: {
		ScreenPadding: UDim, -- around the whole layout
		Gap: UDim, -- between the HUD, board and tray
		BoardPadding: UDim, -- inside the board frame, around the grid
		CellInset: number, -- fraction of a cell left empty around each block
		TrayGap: UDim,
		TraySlotPadding: UDim, -- inside each tray slot, so a 5-cell piece doesn't touch the edges
		ButtonLip: number, -- pixels of the colored edge under a button
	},
	Images: { [string]: string }, -- rbxassetid:// of the exported mockup images (assets/)
	-- Sound effects and music tracks (see Util/Audio): rbxassetid:// and the cue's own volume, under the player's
	-- slider. An empty id keeps the cue silent until its asset exists.
	Sounds: { [string]: SoundAsset },
	Music: { [string]: SoundAsset },
	Ambient: { [string]: SoundAsset }, -- looping background sounds under the SFX slider, apart from the music
	MinTouchTarget: Vector2,
}

export type SoundAsset = { id: string, volume: number }

local FREDOKA = "rbxasset://fonts/families/FredokaOne.json" -- one heavy weight, closest to Fredoka Bold
local NUNITO = "rbxasset://fonts/families/Nunito.json"

local Theme: Theme = {
	Text = {
		GameTitle = "ChikaBlocks",
		LogoLines = { "Chika", "Blocks" },
	},
	Colors = {
		Background = Color3.fromHex("#cfebff"),
		SkyBottom = Color3.fromHex("#fff1f6"),
		Cloud = Color3.fromHex("#f1f8ff"),
		Outline = Color3.fromHex("#4e3d4a"),
		Board = Color3.fromHex("#fffbf3"),
		CellEmpty = Color3.fromHex("#eaf4fb"),
		TraySlot = Color3.fromHex("#ffffff"),
		Text = Color3.fromHex("#4e3d4a"),
		TextMuted = Color3.fromHex("#7d6b78"),
		Overlay = Color3.fromHex("#4e3d4a"),
		Panel = Color3.fromHex("#fffbf3"),
		Button = Color3.fromHex("#ff9dbb"),
		ButtonShadow = Color3.fromHex("#e57fa0"),
		ButtonText = Color3.fromHex("#4e3d4a"),
		ButtonSecondary = Color3.fromHex("#a9dbff"),
		ButtonSecondaryShadow = Color3.fromHex("#62b2e8"),
		ButtonSecondaryText = Color3.fromHex("#2f4a66"),
		ButtonDisabled = Color3.fromHex("#d6eeff"),
		ButtonDisabledShadow = Color3.fromHex("#bddcf3"),
		ButtonDisabledText = Color3.fromHex("#9aa6b6"),
		ButtonDisabledOutline = Color3.fromHex("#a9a6b0"),
		RowBorder = Color3.fromHex("#ece2e8"),
		Lavender = Color3.fromHex("#f1ebfd"),
		CoopArt = Color3.fromHex("#fbdbe1"),
		CoopArtEdge = Color3.fromHex("#f3c9d1"),
		FriendsButton = Color3.fromHex("#c6c8fb"),
		FriendsButtonShadow = Color3.fromHex("#8f92e0"),
		Online = Color3.fromHex("#5cc46e"),
		PartnerCard = Color3.fromHex("#faf8ff"),
		Reward = Color3.fromHex("#ffd36e"),
		RewardShadow = Color3.fromHex("#e0a93a"),
		RewardText = Color3.fromHex("#4e3d4a"),
		MedalSilver = Color3.fromHex("#cfd8e3"),
		MedalBronze = Color3.fromHex("#e8956a"),
		Selection = Color3.fromHex("#ffd36e"),
		Hand = Color3.fromHex("#ffffff"),
		Gain = Color3.fromHex("#4e3d4a"),
		Combo = Color3.fromHex("#e0a93a"),
		Title = Color3.fromHex("#9f86e6"),
		ExpTrack = Color3.fromHex("#eaf4fb"),
		ExpFill = Color3.fromHex("#74c690"),
		Paper = Color3.fromHex("#fff4d6"),
		-- The "Tutorial complete!" panel (its mockup).
		ScoreCard = Color3.fromHex("#fff0e4"),
		ScoreCardEdge = Color3.fromHex("#f8ddd0"),
		LevelPill = Color3.fromHex("#ffe9b0"),
		ReviveTile = Color3.fromHex("#ffe3da"),
		-- The end screens (their mockup): the Revive button's price or item count, and the PVP score cards.
		PriceTag = Color3.fromHex("#ffefbc"),
		PriceTagEdge = Color3.fromHex("#e3b95c"),
		CountTag = Color3.fromHex("#cff0d6"),
		CountTagEdge = Color3.fromHex("#74c690"),
		YouCard = Color3.fromHex("#ffecbd"),
		YouCardEdge = Color3.fromHex("#e8c274"),
		RivalCard = Color3.fromHex("#d8ecfb"),
		RivalCardEdge = Color3.fromHex("#93bcdc"),
		Faded = Color3.fromHex("#efe4d2"),
		HintFill = Color3.fromHex("#8ccfff"),
		HintEdge = Color3.fromHex("#4c96cc"),
		Stray = Color3.fromHex("#8b8196"), -- the Wrong Piece (PHASE10, MOCKUP_CH05 A5): a colour no skin has
		Pieces = {
			Color3.fromHex("#ffe08a"), -- 1 butter (Dot)
			Color3.fromHex("#9fd8ff"), -- 2 sky (Bar)
			Color3.fromHex("#ffc4a0"), -- 3 peach (Corner)
			Color3.fromHex("#b4ebc4"), -- 4 mint (Block)
			Color3.fromHex("#ffb3c9"), -- 5 pink (L)
			Color3.fromHex("#cfbdff"), -- 6 lavender (T)
			Color3.fromHex("#9ee6e0"), -- 7 aqua (Zigzag)
			Color3.fromHex("#ff9e9e"), -- 8 coral (BigCorner)
			Color3.fromHex("#c9c3cd"), -- 9 garbage grey (PVP)
		},
		PieceOutlines = {
			Color3.fromHex("#e0b850"),
			Color3.fromHex("#62b2e8"),
			Color3.fromHex("#e8956a"),
			Color3.fromHex("#74c690"),
			Color3.fromHex("#e57fa0"),
			Color3.fromHex("#9f86e6"),
			Color3.fromHex("#5cc4bc"),
			Color3.fromHex("#e06a6a"),
			Color3.fromHex("#9d95a3"),
		},
		Tiers = {
			Bronze = Color3.fromHex("#e8956a"),
			Silver = Color3.fromHex("#cfd8e3"),
			Gold = Color3.fromHex("#ffd36e"),
			Platinum = Color3.fromHex("#9ee6e0"),
			Diamond = Color3.fromHex("#9fd8ff"),
			Master = Color3.fromHex("#cfbdff"),
		},
		RankUp = Color3.fromHex("#3f9a5c"),
		RankDown = Color3.fromHex("#c4566b"),
	},
	Transparency = {
		Overlay = 0.4,
		TraySlot = 0,
		TraySlotEmpty = 0.6,
		Ghost = 0.5,
		PartnerAim = 0.6,
		Blocked = 0.6,
		NoMoves = 0.45,
		Echo = 0.45, -- 55 % (MOCKUP_CH05 A5)
		EchoGhost = 0.65, -- 35 %
		Hint = 0.78, -- 22 %
		Faded = 0.45,
	},
	Motion = {
		Pickup = 0.14,
		Return = 0.18,
		PlacePop = 0.18,
		PlaceStep = 0.012,
		Land = 0.07,
		Clear = 0.22,
		ClearStep = 0.018,
		Punch = 0.22,
		Accent = 0.8,
		GhostGlide = 0.05,
		LinePop = 0.14,
		Deal = 0.22,
		DealStep = 0.05,
		Turn = 0.18,
		WaitDelay = 0.25, -- longer than a normal round trip, so a quick new set never flashes the effect
		WaitPulse = 0.5,
		WaitStep = 0.12,
		SlotFade = 0.12,
		Gain = 0.8,
		ScoreCount = 0.25,
		ScorePop = 0.2,
		FinalScoreCount = 0.6,
		Panel = 0.26,
		Dim = 0.16,
		NoMovesFade = 0.25,
		GameOverDelay = 0.8,
		HandMove = 1.0,
		HandPause = 0.5,
		LessonSwap = 1.1,
		Tip = 2.2,
		ExpFill = 0.6,
		ButtonPress = 0.06,
		ButtonRelease = 0.16,
	},
	Fonts = {
		Title = Font.new(FREDOKA),
		Body = Font.new(NUNITO, Enum.FontWeight.Bold),
		Label = Font.new(NUNITO, Enum.FontWeight.ExtraBold),
	},
	TextSize = {
		ScoreMin = 24,
		ScoreMax = 72,
		HudLabelMin = 14,
		HudLabelMax = 28,
		GainMin = 20,
		GainMax = 44,
		HintMin = 12,
		HintMax = 30,
		MenuTitle = 56,
		Label = 18,
		Title = 34,
		Button = 22,
	},
	Radius = {
		Board = UDim.new(0, 20),
		Cell = UDim.new(0.18, 0),
		TraySlot = UDim.new(0, 14),
		Panel = UDim.new(0, 24),
		Button = UDim.new(0, 18),
	},
	Stroke = {
		Button = 3,
		Panel = 3,
		Pill = 2,
	},
	Spacing = {
		ScreenPadding = UDim.new(0.02, 0),
		Gap = UDim.new(0.02, 0),
		BoardPadding = UDim.new(0.015, 0),
		CellInset = 0.08,
		TrayGap = UDim.new(0.03, 0),
		TraySlotPadding = UDim.new(0.08, 0),
		ButtonLip = 5,
	},
	Images = {
		Pause = "rbxassetid://106908472995505",
		Settings = "rbxassetid://122465849623180",
		Home = "rbxassetid://116096270975744",
		Replay = "rbxassetid://87647643240417",
		Trophy = "rbxassetid://95906368551480",
		Sound = "rbxassetid://124579777068793",
		Close = "rbxassetid://103108059044688",
		Crown = "rbxassetid://81606146791219",
		Rotate = "rbxassetid://109343890077056", -- assets/rotate.png
		Revive = "rbxassetid://74569385411903", -- assets/revive.png
		TutorialMascot = "rbxassetid://114142645840470", -- assets/tutorial_mascot.png, 480×300
		SparkleWhite = "rbxassetid://72787740105663", -- assets/sparkle_white.png, tinted with ImageColor3
		SadMascot = "rbxassetid://137636840278501", -- assets/sad_mascot_header.png, framed like TutorialMascot
		Exit = "rbxassetid://93995573972294", -- assets/exit.png: the Co-op partner left the room
		WifiOff = "rbxassetid://85641502714154", -- assets/wifi_off.png: the Co-op partner lost connection
		Hand = "rbxassetid://124249155588203",
		Sparkle = "rbxassetid://133617760185793",
		MascotHappy = "rbxassetid://118309270467534",
		MascotCheer = "rbxassetid://93948772498372",
		-- The Co-op screen (its landscape mockup; assets/coop/, cut by cut.py). An icon left "" shows its text alone.
		CoopArt = "rbxassetid://81448069903890", -- two buns building on one board, its "Team up on one board!" ribbon drawn in
		IconDuel = "rbxassetid://93446250391508", -- crossed swords: Duel, Duel with Blocky
		IconInvite = "rbxassetid://89421561153162", -- an envelope: Invite
		IconBot = "rbxassetid://97275457886262", -- a robot face: Co-op with Blocky
		IconTicket = "rbxassetid://95894233036726", -- a ticket: Invite friends
		IconPeople = "rbxassetid://108388407590851", -- three friends: In this server
		-- The Leaderboard screen (its landscape mockup; assets/leaderboard/, cut by cut.py).
		LeaderboardConfetti = "rbxassetid://111404283638814", -- confetti and stars over a pink wash, behind the podium
		LeaderboardBunting = "rbxassetid://88110607752325", -- a row of pastel pennants, hung under the podium's stage
		LeaderboardRibbon = "rbxassetid://102556036868829", -- a gold scroll ribbon (text drawn in code): "Your best: ..."
		LeaderboardBlockGold = "rbxassetid://114778261537066", -- the podium's blocks with their coins (blocks.py)
		LeaderboardBlockSilver = "rbxassetid://85896747254298",
		LeaderboardBlockBronze = "rbxassetid://82851368054981",
		-- The Cosmetic screen (its landscape mockups; assets/cosmetic, cut.py).
		CosmeticIconBlocks = "rbxassetid://118977925410258", -- the tabs' icons: three pink blocks
		CosmeticIconWallpaper = "rbxassetid://75325698555163", -- a cloud
		CosmeticIconBoard = "rbxassetid://121631776740179", -- a grid in a rounded square
		CosmeticIconComboFx = "rbxassetid://77161310612459", -- a burst of sparkles
		CosmeticIconSfx = "rbxassetid://130777958271062", -- two music notes
		CosmeticSparkle = "rbxassetid://72875929435421", -- a gold four-point star, around the title and on the cards
		CosmeticMascot = "rbxassetid://91659117218800", -- the bun waving from the block preview's bottom left corner
		CosmeticTape = "rbxassetid://129570654788324", -- beige plaid washi tape (about 4.2:1) on a card's corner
		CosmeticNote = "rbxassetid://108026669493668", -- a taped scrap of grid paper on the secret cards' edges
		-- The Main Menu (its landscape mockup; assets/menu/, cut by cut.py). An image left "" has a stand-in: the text
		-- logo, MascotHappy, the old gear, the drawn sky, no ribbon, or a button's text alone.
		MenuLogo = "rbxassetid://112006291864051", -- the two-line "Chika Blocks" logo with its crown and blocks (menu_logo.png, LOGO_RATIO wide)
		MenuMascot = "rbxassetid://129852823378132", -- the bun sitting with its puzzle cube (menu_mascot.png)
		MenuBackground = "rbxassetid://134474350820970", -- the sky with its clouds (menu_background.png)
		MenuRibbon = "rbxassetid://138961666651095", -- the Leaderboard's ribbon in pink, under the tagline (menu_ribbon.png)
		MenuIconPlay = "rbxassetid://127680494151558", -- a white play triangle
		MenuIconRanked = "rbxassetid://114839995362320", -- a gold star medal
		MenuIconCoop = "rbxassetid://100151690085159", -- the bun and its crowned purple friend
		MenuIconLeaderboard = "rbxassetid://70391181694007", -- a trophy on a podium
		MenuIconCosmetic = "rbxassetid://79269825279109", -- a hanger with the puzzle cube and a tag
		MenuIconSettings = "rbxassetid://98086854122991", -- a brown gear
		MenuIconTutorial = "rbxassetid://126235810558067", -- an open book
		MenuIconSupport = "rbxassetid://74061848181675", -- a heart (icon_heart.png; the "+♥" bubble is drawn)
		MenuIconCodes = "rbxassetid://126583381470100", -- a gift box
		-- Lobby note paper (docs/mockups/ch05/assets/note-scrap-{a,b,c}-512.png); "" is plain paper.
		NoteScrapA = "rbxassetid://91381352468251",
		NoteScrapB = "rbxassetid://119074266414993",
		NoteScrapC = "rbxassetid://103973890696863",
		-- The 3A-2 pointer (docs/mockups/ch05/assets/cursor-3a2-{idle,hold}-128.png, hotspot 35, 28): the Lobby's second
		-- pointer and Block Rain's. "" until uploaded: the Lobby shows no second pointer.
		CursorIdle = "rbxassetid://119097485393961",
		CursorHold = "rbxassetid://106893405095195",
		-- The ending's picture (docs/mockups/ch05/assets/picture-ending-tiles-1024.png: 8×8 tiles of 128 px). "" until
		-- uploaded: the tiles are drawn in ArgPatterns.PICTURE's colours.
		EndingPicture = "rbxassetid://107743645568512",
		-- Enter code screen (assets/redeem/, cut from the mockup by cut_layers.py; RedeemView places them).
		RedeemTitle = "rbxassetid://117765308589436",
		RedeemMascot = "rbxassetid://103878828437042",
		RedeemBar = "rbxassetid://115444822018050",
		RedeemSubmit = "rbxassetid://98681969485311",
		RedeemDecorLeft = "rbxassetid://78407209698331",
		RedeemDecorRight = "rbxassetid://128402219713109",
		-- Rank badges (Figma component set "RankBadge" 81:6639, exported to assets/rank/ at 256 px).
		RankBronze = "rbxassetid://76245593339217",
		RankSilver = "rbxassetid://135553059458816",
		RankGold = "rbxassetid://107946232986668",
		RankPlatinum = "rbxassetid://83934014688944",
		RankDiamond = "rbxassetid://107554837727005",
		RankMaster = "rbxassetid://88711728501403",
		RankTop10 = "rbxassetid://106595571953368",
		RankChampion = "rbxassetid://112100581145450",
	},
	-- Placeholders: the assets are made later (PHASE8.md). Cues for M35 are listed so they can be filled in one go.
	Sounds = {
		click = { id = "rbxassetid://135371842685220", volume = 0.5 }, -- any Clay button
		open = { id = "rbxassetid://117131709916745", volume = 0.5 }, -- a panel opens
		pick = { id = "rbxassetid://71322370744624", volume = 0.6 },
		place = { id = "rbxassetid://125476364500916", volume = 0.7 },
		invalid = { id = "rbxassetid://79660438882856", volume = 0.5 }, -- dropped where it doesn't fit: back to the tray
		rotate = { id = "rbxassetid://107870499380068", volume = 0.6 },
		clear = { id = "rbxassetid://97375425262076", volume = 0.8 }, -- higher with more lines at once
		combo = { id = "rbxassetid://119514590031111", volume = 0.8 }, -- higher with the combo
		boardClear = { id = "rbxassetid://113366877839365", volume = 0.9 },
		deal = { id = "rbxassetid://92381272353228", volume = 0.5 },
		gameOver = { id = "rbxassetid://134175596802218", volume = 0.8 },
		newBest = { id = "rbxassetid://107945063838793", volume = 0.9 },
		revive = { id = "rbxassetid://87902051859351", volume = 0.8 },
		levelUp = { id = "rbxassetid://133075540098205", volume = 0.8 },
		lessonDone = { id = "rbxassetid://116119625318429", volume = 0.7 },
		partnerPlace = { id = "rbxassetid://121802505688797", volume = 0.4 },
		invite = { id = "rbxassetid://105167140422154", volume = 0.7 },
		matchFound = { id = "rbxassetid://101219996688737", volume = 0.8 },
		countdown = { id = "rbxassetid://137239390904785", volume = 0.7 },
		go = { id = "rbxassetid://74306674273182", volume = 0.8 },
		tick = { id = "rbxassetid://114399969439273", volume = 0.5 },
		garbageSend = { id = "rbxassetid://70851900445783", volume = 0.7 },
		garbageHit = { id = "rbxassetid://114654372057475", volume = 0.8 },
		win = { id = "rbxassetid://109885434835802", volume = 0.9 },
		lose = { id = "rbxassetid://111074236354716", volume = 0.8 },
		knock = { id = "rbxassetid://90968282073528", volume = 0.5 }, -- a soft knock as an odd line or faded block appears (PHASE10)
	},
	-- Looping lo-fi tracks. A track without an asset falls back to `play`, then to silence.
	Music = {
		menu = { id = "rbxassetid://125228306769015", volume = 0.6 },
		play = { id = "rbxassetid://71485689502747", volume = 0.5 },
		pvp = { id = "rbxassetid://138290984247672", volume = 0.5 },
	},
	-- PHASE10: nothing that gives the story away lives here (those ids come from the server).
	Ambient = {
		whisper = { id = "rbxassetid://126379555075540", volume = 0.35 }, -- a soft whispered line in Japanese, 16 s loop
		wind = { id = "rbxassetid://85185751001332", volume = 0.3 }, -- a light wind, ~30 s loop (the Liminal Lobby)
	},
	MinTouchTarget = Vector2.new(44, 44),
}

return Theme
