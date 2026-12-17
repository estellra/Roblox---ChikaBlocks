--!strict
-- Every word of the ARG (ARG_LORE), server-only: clients get a line only when it is used, and a note only once its
-- chapter is open (Arg.stateFor). English only, never localized. Asset ids that would spoil the story (the house
-- drawing) live here too, not in the client's Theme; "" until uploaded.
-- Plain data with no require: server modules can't reach Shared under Lune.

local content = {
	-- Lobby notes: id (the number on the paper, gaps on purpose), the chapter that shows it, its words, and an image.
	NOTES = {
		{
			id = 1,
			chapter = 2,
			text = "We played the block game again today. She always grabbed all the pink and lavender pieces first. I never understood why she loved those colors so much.",
		},
		{
			id = 2,
			chapter = 2,
			text = "She said the shape we made looked like a house. I didn't think it looked like one at all.",
		},
		{
			id = 5,
			chapter = 2,
			text = "She turned every piece around ten times before putting it down. I told her turning it wouldn't make it fit. She said she was 'thinking'.",
		},
		{
			id = 6,
			chapter = 2,
			text = "She liked lavender. I liked blue. We argued about it for a whole afternoon, then forgot what we were arguing about.",
		},
		{
			id = 7,
			chapter = 2,
			text = "She gave every piece a name. The long one was 'Noodle'. I don't remember the others anymore.",
		},
		{ id = 3, chapter = 3, text = "She always said she'd beat me next time. I don't think I ever let her win." },
		{ id = 4, chapter = 3, text = "I can't remember the last time we played this." },
		{
			id = 9,
			chapter = 3,
			text = "We never cleared the board when we'd built something. She said the blocks would be sad.",
		},
		-- The hint to The Third Player, which unlocks #11: the players sitting still together.
		{
			id = 10,
			chapter = 3,
			text = "Sometimes we'd spend hours doing nothing but chatting. Time always flew by at those times.",
		},
		-- picture-keepsake-crayon-1024.png, the same picture as the Keepsake Menu's Polaroid. Only after The Third Player.
		{
			id = 11,
			chapter = 3,
			needs = "third_player",
			text = "Our house. She made the roof. I made the floor.",
			image = "rbxassetid://77882723675717",
			drawing = true,
		},
		{ id = 12, chapter = 3, text = "Sometimes I leave a space for her on the board. Then I remember." },
		{ id = 13, chapter = 3, text = "I still remember her. So why can't I remember more?" },
		{
			id = 14,
			chapter = 4,
			text = "River. Her name was River. I'm writing it here so I never have to look for it again.",
		},
		{
			id = 17,
			chapter = 4,
			title = "Development Note",
			text = "I added pink and lavender to the palette. I think River would like them.",
		},
		{
			id = 19,
			chapter = 4,
			title = "Development Note",
			text = "I saved how she used to play. The shapes she made. How many times she turned a piece. How long she waited before putting it down. The game plays a little like her now.",
		},
		{
			id = 21,
			chapter = 4,
			title = "Development Note",
			text = "It's been a long time since River left. I still set up the board for two.",
		},
		{
			id = 24,
			chapter = 4,
			title = "Development Note",
			text = "Sometimes I can't quite remember her voice anymore. But I still remember that we used to play this.",
		},
		{
			id = 28,
			chapter = 5,
			title = "Development Note",
			text = "The game built a house today. I didn't put it there.",
		},
		{
			id = 31,
			chapter = 5,
			title = "Unsaved",
			text = "I'm scared that one day I'll open this game and won't remember why I made it.",
		},
		{
			id = 33,
			chapter = 5,
			title = "Unsaved",
			text = "Play one more game with me. Here, where we used to play. And this time, don't clear anything.",
		},
		{ id = 34, chapter = 6, text = "It does look like a house. River was right." },
	},

	-- Rotate Secret, by rotateStage.
	ROTATE = { "Turning it won't make it fit...", "I remember it differently.", "Why can't I remember?" },

	LINES = {
		silenceHint = "It's quieter on the other side.",
		forgottenMove = "Do you remember where I put it?",
		wrongPiece = "Not there.",
		thirdPlaced = "■■■ placed a block.",
		thirdWaiting = "■■■ is waiting for someone...",
		thirdNoOne = "No one joined.",
		remembered = "You remembered.",
		missingLost = "...",
		pacifist = "You didn't want to break them?",
		invite = "■■■ invited you to play one last game.",
		rainWrong = "Not there, silly.",
		rainPause = "Won't you finish this last game with me?",
	},

	-- The Liminal Lobby's buttons that lost their use (MOCKUP_CH05 B1), its tagline as it fades (from Chapter 02, then
	-- from Chapter 04), its level title, and the line beside the mascot.
	LOBBY = {
		help = "Do you want to remember?", -- "?" asks it before the memory (the notes in the dark)
		ranked = "No one is waiting in the queue anymore.",
		coop = "Waiting for a second player... (Last seen a long time ago.)",
		leaderboard = "Only two names used to be written here.",
		taglines = { "Drag blocks. ... Stay cozy.", "Stay... cozy." },
		title = "Forgotten",
		waiting = "Waiting for ████",
	},

	MISSING_NAME = "■■■", -- the account that invites the player in Chapter 02, and the bot's name in that match

	-- What ■■■ says when the floor goes somewhere else, in turn; the last one repeats.
	MISSING_WRONG = {
		"I don't think it belongs there.",
		"That's not where it goes.",
		"Lower. It always went at the bottom.",
	},

	-- Block Rain hints, in turn, when the player makes no progress for a while.
	RAIN_HINTS = {
		"It was right in the middle.",
		"River always started with the roof.",
		"She said houses need pointy roofs.",
		"The walls went straight down.",
		"And the floor was mine. At the very bottom.",
	},

	-- The ending: a line as the picture comes, then the dialogue over it (MOCKUP_CH05 B6). The client puts the player's
	-- display name in place of [player_name].
	-- The menu's title after the ending (GameService profile). ★, not the mockup's ✦: no Roblox font draws ✦.
	TITLE = "★ Remembered",
	ENDING = {
		first = "Oh... that's how it looked.",
		lines = {
			"I remember now.",
			"The little house.",
			"How you always put the pink one by the window.",
			"How we would argue over the blocks.",
			"I was afraid I'd forget all of that.",
			"Maybe that doesn't matter anymore.",
			"Thank you [player_name], for helping me remember.",
		},
	},

	-- ARG codes for the Enter code screen: chapter -> answer. A code opens at its lowest chapter; from each chapter
	-- on, the answer of the highest chapter reached is used (6 is after the ending). Keys in upper-case letters only.
	CODES = {
		HELLO = { [2] = "Is anyone out there?", [6] = "Hi. Thank you for remembering." },
		WHO = { [2] = "I don't know.", [3] = "I... don't remember either.", [4] = "I used to play with you." },
		WHERE = { [2] = "Where we used to play." },
		FRIEND = { [3] = "She was my best friend.", [5] = "I just don't want her to disappear." },
		REMEMBER = { [3] = "I remember. I still remember.", [5] = "I don't need you to remember me." },
		NAME = { [4] = "Her name... I don't want to forget it." },
		STOP = { [4] = "Don't clear them anymore." },
		WAKEUP = { [4] = "I never slept." },
		RIVER = { [4] = "You know her name." },
		GOODBYE = { [5] = "Wait. Don't go yet." },
	},
}

return table.freeze(content)
