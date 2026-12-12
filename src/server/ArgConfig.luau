--!strict
-- Numbers for the ARG (PHASE10): badge ids and when each phenomenon may happen. Server-only, so clients can't read
-- the conditions. The values are placeholders until the trigger session settles them (PHASE10 "Điều kiện kích hoạt").
-- Condition kinds and their fields are listed in Arg.Condition.
-- Plain data with no require: server modules can't reach Shared under Lune.

local config = {
	-- Badge per egg id (Arg.EGGS). 0 = not created yet: nothing is awarded, Studio logs it.
	BADGES = {
		rotate = 0,
		silence = 0,
		forgotten_move = 0,
		lobby = 0,
		missing_player = 0,
		giftcode = 0,
		wrong_piece = 0,
		third_player = 0,
		house_drawing = 0,
		board_remembers = 0,
		river = 0,
		pacifist = 0,
		ending = 0,
	},

	-- Per egg: its own thresholds (sent to the client for eggs the client runs) and the shared conditions, all of
	-- which must hold (Arg.check). The egg's chapter is always required on top of these.
	EGGS = {
		rotate = { turns = 20, stage2Chapter = 3, stage3Chapter = 5, conditions = {} },
		silence = { conditions = {} },
		forgotten_move = { idleSeconds = 75, shows = 5, conditions = { { kind = "mode", list = { "normal" } } } },
		-- ■■■'s invitation: on joining, on reaching Chapter 02 and after a solo run, while none is open; it runs out
		-- after inviteSeconds (shown like a Duel invitation).
		missing_player = { inviteSeconds = 30, conditions = {} },
		third_player = { idleSeconds = 30, conditions = {} },
		wrong_piece = {
			conditions = { { kind = "mode", list = { "normal" } }, { kind = "chance", p = 0.02, pityAfter = 50 } },
		},
		board_remembers = {
			conditions = { { kind = "mode", list = { "normal" } }, { kind = "chance", p = 0.2, pityAfter = 10 } },
		},
		block_rain = { noiseShare = 0.2, hintSeconds = 20 },
	},

	ENDING_REWARDS = { "memory", "promise" }, -- cosmetics granted with the ending (Cosmetics, source "secret")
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
