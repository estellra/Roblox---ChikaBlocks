--!strict
-- What is saved per player and the rules for changing it. Pure Luau so Lune can test it; DataService keeps
-- the live copy in a ProfileStore profile.
local Arg = require("./Arg")

export type PlayerData = {
	version: number,
	bestScore: number,
	gamesPlayed: number, -- runs that ended in game over
	tutorialDone: boolean, -- completed or skipped
	tutorialRewarded: boolean, -- got the EXP for completing it (skipping doesn't set this)
	onboardingStep: number, -- last onboarding funnel step logged (see Telemetry)
	level: number,
	exp: number, -- progress toward the next level (see Progression)
	milestonesClaimed: { [string]: boolean }, -- milestone id -> true
	badgesAwarded: { [string]: boolean }, -- milestone id -> true once its badge is awarded
	-- This week's best score and EXP for the weekly leaderboards; reset when the week changes (see Leaderboards).
	weekly: { week: string, bestScore: number, exp: number },
	reviveTokens: { number }, -- paid revives not used yet, counted per price tier 1..3 (see Purchases)
	rotations: number, -- bought rotations not used yet
	robuxDonated: number, -- Robux given through donation products, for the Supporters board
	purchaseIds: { string }, -- receipts already handled, the latest 100, newest last
	-- Co-op (see CoopProgress). Never the partner's id: the pair's board row is the only place two players meet.
	coopBest: number, -- the highest score that counted for Co-op, with any partner
	coopGamesPlayed: number, -- Co-op runs that ended in game over or had their score fixed by a partner leaving
	-- The Co-op tutorial. Read "done" through coopTutorialDone(): having played Co-op counts too.
	coopTutorialDone: boolean, -- completed, skipped or "Don't ask again"
	coopTutorialRewarded: boolean, -- got the EXP for completing it (skipping doesn't set this)
	-- The PVP tutorial (M33). Read "done" through pvpTutorialDone(): having played a ranked match counts too.
	pvpTutorialDone: boolean, -- completed, skipped or "Don't ask again"
	pvpTutorialRewarded: boolean, -- got the EXP for completing it (skipping doesn't set this)
	pvpHintsOff: boolean, -- no tips during matches (they show until the tutorial is completed)
	-- Ranked PVP (see PvpRating). Never the opponent's id and no match history.
	pvp: PvpData,
	-- Cosmetics (see Shared.Cosmetics): ids owned among the items that aren't free, slot -> id worn, and the items the
	-- wardrobe has shown (not in TEMPLATE: CosmeticService fills it with everything visible when it is missing, so only
	-- items that turn up later are new).
	cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string }, seen: { [string]: boolean }? },
	volume: Volume, -- the Settings panel's sliders
	redeemed: { [string]: number }, -- redeem codes claimed: code -> os.time() of the claim (see Shared.RedeemCodes)
	arg: Arg.State, -- the ARG's progress (see Arg, PHASE10)
}

-- How loud each sound channel plays, 0..1 in steps of VOLUME_STEP.
export type Volume = { music: number, sfx: number }

-- A ranked match in progress, written when it starts with the change each result would bring, so leaving can't dodge
-- a loss (see PvpRating).
export type PvpPending = { id: string, win: number, draw: number, loss: number, at: number }

-- The numbers of a season that has ended.
export type PvpSeasonRecord = { id: string, rating: number, peak: number, games: number, tier: string }

-- A season medal: the highest tier reached that season, and the place on the Rank board for the top players.
export type PvpMedal = { tier: string, top: number? }

export type PvpData = {
	rating: number,
	peak: number, -- highest points this season
	games: number, -- ranked games ever, counting all three results
	wins: number,
	losses: number,
	draws: number,
	season: string, -- the season the numbers above belong to (Seasons.id), "" before the first ranked game
	seasonGames: number,
	pending: PvpPending | false,
	lastSeason: PvpSeasonRecord | false,
	medals: { [string]: PvpMedal }, -- season id -> medal
}

-- MIGRATIONS[n] upgrades version n data to version n + 1. Never delete a field in the same release that
-- stops writing it, and never reuse a field name for a different meaning.
local MIGRATIONS: { (data: { [string]: any }) -> () } = {
	-- v1 -> v2: onboarding funnel progress. Players from before it have already been through what they played;
	-- anyone with a finished run counts as past all six steps, so they don't enter the funnel late.
	[1] = function(data)
		if (data.gamesPlayed or 0) > 0 then
			data.onboardingStep = 6
		elseif data.tutorialDone then
			data.onboardingStep = 3
		else
			data.onboardingStep = 0
		end
	end,
}
-- v2 -> v3: paid revives are counted per price tier. Before, one number counted them all; those go to the
-- highest tier, which can be used for any revive.
MIGRATIONS[2] = function(data)
	local old = data.reviveTokens
	data.reviveTokens = { 0, 0, if type(old) == "number" then old else 0 }
end
-- v3 -> v4: the ending's picture wallpaper "promise" became "Moonlit Keepsake" ("moonlit"); whoever had it has the
-- new one, and wears it if they wore the old.
MIGRATIONS[3] = function(data)
	local cosmetics = data.cosmetics
	if type(cosmetics) ~= "table" then
		return
	end
	if type(cosmetics.owned) == "table" and cosmetics.owned.promise then
		cosmetics.owned.promise = nil
		cosmetics.owned.moonlit = true
	end
	if type(cosmetics.equipped) == "table" and cosmetics.equipped.Wallpaper == "promise" then
		cosmetics.equipped.Wallpaper = "moonlit"
	end
end
local CURRENT_VERSION = #MIGRATIONS + 1

local MAX_REMEMBERED_PURCHASES = 100
local MAX_DONATED = 1e9 -- far beyond any real total; keeps the board's integer safe
local VOLUME_STEP = 0.1 -- Config.AUDIO.STEP

local PlayerData = {}

PlayerData.VERSION = CURRENT_VERSION

-- Defaults for a new player. ProfileStore's Reconcile also copies fields added here later into old profiles
-- (deep-copying the tables), so a field whose default fits old players needs no migration.
PlayerData.TEMPLATE = table.freeze({
	version = CURRENT_VERSION,
	bestScore = 0,
	gamesPlayed = 0,
	tutorialDone = false,
	tutorialRewarded = false, -- no migration: false is right for old players, who haven't completed this tutorial
	onboardingStep = 0,
	level = 1,
	exp = 0,
	milestonesClaimed = table.freeze({}),
	badgesAwarded = table.freeze({}),
	weekly = table.freeze({ week = "", bestScore = 0, exp = 0 }),
	reviveTokens = table.freeze({ 0, 0, 0 }),
	rotations = 0,
	robuxDonated = 0,
	purchaseIds = table.freeze({}),
	coopBest = 0,
	coopGamesPlayed = 0,
	coopTutorialDone = false, -- no migration: coopTutorialDone() counts players who have a Co-op game
	coopTutorialRewarded = false,
	pvpTutorialDone = false, -- no migration: pvpTutorialDone() counts players who have played ranked
	pvpTutorialRewarded = false,
	pvpHintsOff = false,
	pvp = table.freeze({
		rating = 1000, -- Config.PVP.RATING.START (shared code can't be required from here; a test checks they match)
		peak = 1000,
		games = 0,
		wins = 0,
		losses = 0,
		draws = 0,
		season = "",
		seasonGames = 0,
		pending = false,
		lastSeason = false,
		medals = table.freeze({}),
	}),
	cosmetics = table.freeze({ owned = table.freeze({}), equipped = table.freeze({}) }), -- no migration: empty is right
	-- Config.AUDIO.MUSIC and SFX (a test checks they match). No migration: old players get the defaults.
	volume = table.freeze({ music = 0.5, sfx = 0.8 }),
	redeemed = table.freeze({}), -- no migration: empty is right
	-- Arg.newState; no migration: old players start the ARG at the beginning like new ones.
	arg = table.freeze({
		chapter = 1,
		found = table.freeze({}),
		rotateStage = 1,
		chapterAt = 0,
		runsInChapter = 0,
		tries = table.freeze({}),
		seenChapter = 1,
	}),
})

-- Brings saved data up to the current version in place. Run before Reconcile.
function PlayerData.migrate(data: { [string]: any }): PlayerData
	local version = data.version or 1
	while version < CURRENT_VERSION do
		MIGRATIONS[version](data)
		version += 1
	end
	data.version = version -- data from a newer version (after a rollback) keeps its number
	return data :: any
end

-- Keeps the higher of the saved best and `score`. Returns whether the best went up.
function PlayerData.recordScore(data: PlayerData, score: number): boolean
	if score > data.bestScore then
		data.bestScore = score
		return true
	end
	return false
end

function PlayerData.recordRunEnd(data: PlayerData, finalScore: number)
	PlayerData.recordScore(data, finalScore)
	data.gamesPlayed += 1
end

-- Keeps the higher of the saved Co-op best and the score that counts for Co-op. Returns whether it went up.
function PlayerData.recordCoopScore(data: PlayerData, countedScore: number): boolean
	if countedScore > data.coopBest then
		data.coopBest = countedScore
		return true
	end
	return false
end

-- A Co-op run has ended for this player (game over, or a partner leaving fixed its score).
function PlayerData.recordCoopGame(data: PlayerData)
	data.coopGamesPlayed += 1
end

-- Whether the player is past the Co-op tutorial, so they aren't asked about it again: they completed or dismissed it,
-- or they have played a Co-op game.
function PlayerData.coopTutorialDone(data: PlayerData): boolean
	return data.coopTutorialDone or data.coopGamesPlayed > 0
end

-- Completed, skipped or "Don't ask again". Returns whether this changed anything.
function PlayerData.markCoopTutorialDone(data: PlayerData): boolean
	if data.coopTutorialDone then
		return false
	end
	data.coopTutorialDone = true
	return true
end

-- Claims the reward for completing the Co-op tutorial; true only the first time, when the caller grants it.
function PlayerData.claimCoopTutorialReward(data: PlayerData): boolean
	if data.coopTutorialRewarded then
		return false
	end
	data.coopTutorialRewarded = true
	return true
end

-- Whether the player is past the PVP tutorial, so they aren't asked about it again: they completed or dismissed it,
-- or they have played a ranked match.
function PlayerData.pvpTutorialDone(data: PlayerData): boolean
	return data.pvpTutorialDone or data.pvp.games > 0
end

-- Completed, skipped or "Don't ask again". Returns whether this changed anything.
function PlayerData.markPvpTutorialDone(data: PlayerData): boolean
	if data.pvpTutorialDone then
		return false
	end
	data.pvpTutorialDone = true
	return true
end

-- Claims the reward for completing the PVP tutorial; true only the first time, when the caller grants it.
function PlayerData.claimPvpTutorialReward(data: PlayerData): boolean
	if data.pvpTutorialRewarded then
		return false
	end
	data.pvpTutorialRewarded = true
	return true
end

-- Returns whether this changed anything (false when the tutorial was already done).
function PlayerData.markTutorialDone(data: PlayerData): boolean
	if data.tutorialDone then
		return false
	end
	data.tutorialDone = true
	return true
end

-- Claims the reward for completing the tutorial; true only the first time, when the caller grants it. Having
-- skipped before doesn't count as claimed.
function PlayerData.claimTutorialReward(data: PlayerData): boolean
	if data.tutorialRewarded then
		return false
	end
	data.tutorialRewarded = true
	return true
end

-- Whether this receipt has been handled already.
function PlayerData.hasPurchase(data: PlayerData, purchaseId: string): boolean
	return table.find(data.purchaseIds, purchaseId) ~= nil
end

-- Remembers a handled receipt, forgetting the oldest beyond the latest 100.
function PlayerData.rememberPurchase(data: PlayerData, purchaseId: string)
	table.insert(data.purchaseIds, purchaseId)
	while #data.purchaseIds > MAX_REMEMBERED_PURCHASES do
		table.remove(data.purchaseIds, 1)
	end
end

-- Adds a revive bought at price tier `tier` (1 is the cheapest product).
function PlayerData.addReviveToken(data: PlayerData, tier: number)
	data.reviveTokens[tier] = (data.reviveTokens[tier] or 0) + 1
end

-- How many paid revives can be used for a revive that costs tier `required`: those bought at that tier or a
-- higher one. A cheaper revive can't be used for a dearer one, or buying the cheapest product again and again
-- would get every revive at its price.
function PlayerData.reviveTokenCount(data: PlayerData, required: number): number
	local count = 0
	for tier = required, #data.reviveTokens do
		count += data.reviveTokens[tier]
	end
	return count
end

-- Spends a paid revive for a revive that costs tier `required`: the lowest tier that is allowed. False when
-- there is none.
function PlayerData.useReviveToken(data: PlayerData, required: number): boolean
	for tier = required, #data.reviveTokens do
		if data.reviveTokens[tier] > 0 then
			data.reviveTokens[tier] -= 1
			return true
		end
	end
	return false
end

-- Adds bought rotations.
function PlayerData.addRotations(data: PlayerData, count: number)
	data.rotations += count
end

-- Adds Robux the player gave through a donation product.
function PlayerData.addDonation(data: PlayerData, robux: number)
	data.robuxDonated = math.min(data.robuxDonated + math.max(robux, 0), MAX_DONATED)
end

-- Spends one bought rotation. False when there is none.
function PlayerData.useRotation(data: PlayerData): boolean
	if data.rotations <= 0 then
		return false
	end
	data.rotations -= 1
	return true
end

-- Sets a channel's volume from a client's slider: `channel` must be "music" or "sfx" and `value` a finite number,
-- which is clamped to 0..1 and rounded to the slider's step. Returns whether anything changed.
function PlayerData.setVolume(data: PlayerData, channel: unknown, value: unknown): boolean
	if (channel ~= "music" and channel ~= "sfx") or typeof(value) ~= "number" then
		return false
	end
	local n = value :: number
	if n ~= n or math.abs(n) == math.huge then
		return false
	end
	local steps = math.round(1 / VOLUME_STEP) -- dividing by a whole number keeps 0.3 equal to the literal 0.3
	local level = math.round(math.clamp(n, 0, 1) * steps) / steps
	local key = channel :: "music" | "sfx"
	if data.volume[key] == level then
		return false
	end
	data.volume[key] = level
	return true
end

return PlayerData
