--!strict
-- Numbers for the ARG (PHASE10): badge ids and when each phenomenon may happen. Server-only, so clients can't read
-- the conditions. Settled 2026-12-12 (PHASE10 "Điều kiện kích hoạt"); which egg unlocks which is in Arg.EGGS.
-- Condition kinds and their fields are listed in Arg.Condition.
-- Plain data with no require: server modules can't reach Shared under Lune.

local config = {
	-- Badge per egg id (Arg.EGGS). 0 = not created yet: nothing is awarded, Studio logs it.
	BADGES = {
		rotate = 2271883278613426, -- An Old Habit...
		silence = 3306146683402730, -- A Silent Voice
		forgotten_move = 4163879428640962, -- Where Did It Go?
		lobby = 4433994742551649, -- The Other Side
		missing_player = 3391620043808971, -- BlankBlankBlank (■■■)
		giftcode = 1834036839623511, -- Is Anyone There?
		wrong_piece = 705133653180455, -- Not That One
		third_player = 3050423964022124, -- Plus One
		house_drawing = 1630480178114384, -- Pointy Roof
		board_remembers = 62872688572804, -- Afterimage
		river = 223196338840604, -- ???
		pacifist = 4214013303118383, -- Leave Them Be
		ending = 117259784683230, -- Reminiscence
	},

	-- Per egg: its own thresholds (sent to the client for eggs the client runs) and the shared conditions, all of
	-- which must hold (Arg.check). The egg's chapter is always required on top of these.
	EGGS = {
		rotate = { turns = 22, stage2Chapter = 3, stage3Chapter = 5, conditions = {} },
		silence = { conditions = {} },
		forgotten_move = { idleSeconds = 75, shows = 5, conditions = { { kind = "mode", list = { "normal" } } } },
		-- ■■■'s invitation: looked for on joining, on reaching Chapter 02 and after a solo run, while none is open; only
		-- from 7 to 10 in the morning (the player's clock), then by chance. It runs out after inviteSeconds (shown like a
		-- Duel invitation).
		missing_player = {
			inviteSeconds = 30,
			conditions = { { kind = "hours", from = 7, to = 10 }, { kind = "chance", p = 0.15, pityAfter = 15 } },
		},
		third_player = { idleSeconds = 30, conditions = {} },
		wrong_piece = {
			conditions = { { kind = "mode", list = { "normal" } }, { kind = "chance", p = 0.02, pityAfter = 50 } },
		},
		board_remembers = {
			conditions = { { kind = "mode", list = { "normal" } }, { kind = "chance", p = 0.2, pityAfter = 10 } },
		},
		block_rain = { noiseShare = 0.2, hintSeconds = 20 },
	},

	-- Cosmetics granted and worn with the ending (Cosmetics, source "secret"), one per slot (a test checks the slots).
	ENDING_REWARDS = {
		{ slot = "BlockSkin", id = "memory" },
		{ slot = "Wallpaper", id = "moonlit" },
		{ slot = "BoardTheme", id = "sketchbook" },
		{ slot = "ComboFx", id = "paperstars" },
		{ slot = "Sfx", id = "musicbox" },
	},
	-- The Moonlit Keepsake menu's images (docs/mockups/ch05/assets: wallpaper-moonlit-keepsake-{pc,mobile}.png and
	-- picture-keepsake-crayon-1024.png), sent only after the ending: they spoil it. "" until uploaded: the menu draws a
	-- night sky, and the Polaroid the house in blocks. `board` is River's Sketchbook board theme
	-- (board-river-sketchbook-frame-1024.png); "" draws the board as the default.
	KEEPSAKE_IMAGES = {
		pc = "rbxassetid://129642419979204",
		mobile = "rbxassetid://96484128033013",
		crayon = "rbxassetid://77882723675717",
		board = "rbxassetid://110871350748543",
	},
	-- They spoil the ending too (assets/audio/arg): the music box played as Block Rain's picture appears (sent with
	-- ArgEvent "ending"), and the Music Box Sfx set, Theme.Sounds cue -> id (sent with ArgState after the ending).
	ENDING_MUSIC = "rbxassetid://139852580478039",
	MUSIC_BOX_SFX = {
		pick = "rbxassetid://98777890200755",
		place = "rbxassetid://110534686670747",
		invalid = "rbxassetid://127441958134453",
		rotate = "rbxassetid://77157094861430",
		clear = "rbxassetid://109894141793967",
		combo = "rbxassetid://129559543012429",
		boardClear = "rbxassetid://115895940836192",
	},
	ENDING_MIN_SECONDS = 20, -- after Pacifist, the least time Block Rain can take; an earlier "ending" is refused
	REPORTS = { count = 4, seconds = 10 }, -- ArgReport per player (beyond this they are dropped)
	CLOCKS = { count = 3, seconds = 60 }, -- ArgClock per player
}

return table.freeze(config)
