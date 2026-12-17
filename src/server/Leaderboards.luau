--!strict
-- Leaderboard rules: which boards exist, the OrderedDataStore each one uses, the weekly stats behind the
-- "This week" boards, and how a stat and the player's title share one integer. Pure Luau so Lune can test
-- it; LeaderboardService makes the DataStore calls.
--
-- Boards are "<Board>_<period>": Highscore_all, Highscore_week, Level_all, Level_week. The weekly Level board
-- ranks the EXP earned this week (a level never resets). Weekly stores carry the ISO week in their name
-- ("Highscore_2026W45"), so a new week starts with empty boards on its own.
--
-- The Supporters board ("Supporters_all", store "RobuxDonated") is separate from these: its values are the Robux
-- a player has donated, as they are, without a title.
--
-- The Co-op board ("Coop_all", store "Coop") is by pair: a row is "<smaller id>_<larger id>" and its value is the
-- highest score that counted for that pair, as it is (no title). Both players of a pair are one row whichever of
-- them writes it.
--
-- The Rank board ("Rank_season") has a store per ranked season ("Rank_2026M12", see Seasons): a player's rank points
-- with their title, once they have played the season's minimum of ranked games. Points go down as well as up, so the
-- board is written with the current value, like the others. With seasons off there is one store, "Rank_all", and the
-- minimum counts every ranked game.
--
-- A stored value is (stat * LEVEL_SLOTS + level) * TITLE_SLOTS + title index (0 = no title; see
-- Progression.titleIndex): the level and title show next to the name without reading every player's profile, and the
-- order is still by stat. These boards' stores end in STORE_VERSION: the older stores without it hold
-- stat * TITLE_SLOTS + title, with no level, and are no longer read (Erasure still clears them).

export type Weekly = { week: string, bestScore: number, exp: number }

-- The parts of PlayerData this module reads and changes.
export type Stats = {
	bestScore: number,
	level: number,
	weekly: Weekly,
	robuxDonated: number,
	pvp: { rating: number, season: string, seasonGames: number, games: number? }?,
}

local TITLE_SLOTS = 100
local LEVEL_SLOTS = 1000 -- levels up to 999; stats stay exact up to 2^53 / 1e5, about 9e10
local STORE_VERSION = "_v2" -- since the level joined the stored value (2026-12-15)
local PLAIN_BOARDS: { [string]: boolean } = { Supporters = true, Coop = true } -- values stored as they are
local DAY = 86400
local STORE_NAMES: { [string]: string } = { Supporters = "RobuxDonated" } -- boards whose store is named otherwise

local Seasons = require("./Seasons")

local Leaderboards = {}

Leaderboards.BOARDS = table.freeze({ "Highscore", "Level" })
Leaderboards.PERIODS = table.freeze({ "all", "week" })
Leaderboards.TOP = 50 -- entries shown per board
Leaderboards.SUPPORTERS_KEY = "Supporters_all"
Leaderboards.SUPPORTERS_TOP = 10 -- entries on the Supporters board
Leaderboards.COOP_KEY = "Coop_all"
Leaderboards.COOP_TOP = 50 -- entries on the Co-op board
Leaderboards.RANK_KEY = "Rank_season"
Leaderboards.RANK_TOP = 50 -- entries on the Rank board
Leaderboards.TITLE_SLOTS = TITLE_SLOTS
Leaderboards.LEVEL_SLOTS = LEVEL_SLOTS
Leaderboards.STORE_VERSION = STORE_VERSION

-- ISO 8601 week of a UTC time, like "2026W45". Weeks start on Monday; week 1 holds the year's first Thursday.
function Leaderboards.weekKey(time: number): string
	local date = os.date("!*t", time) :: any
	local weekday = (date.wday + 5) % 7 + 1 -- 1 = Monday ... 7 = Sunday
	local thursday = os.date("!*t", time + (4 - weekday) * DAY) :: any
	return string.format("%dW%02d", thursday.year, math.floor((thursday.yday - 1) / 7) + 1)
end

-- The row of a Co-op pair: both user ids, the smaller first (at most 27 characters; a key can have 50).
function Leaderboards.pairKey(a: number, b: number): string
	return string.format("%d_%d", math.min(a, b), math.max(a, b))
end

-- The two user ids of a Co-op row, smaller first, or nil when the key isn't a pair of whole numbers.
function Leaderboards.pairIds(key: string): { low: number, high: number }?
	local first, second = string.match(key, "^(%-?%d+)_(%-?%d+)$")
	local low, high = tonumber(first), tonumber(second)
	if low == nil or high == nil then
		return nil
	end
	return { low = math.min(low, high), high = math.max(low, high) }
end

-- The store behind a board key at `time`. Studio uses separate stores so tests never reach live boards.
function Leaderboards.storeName(key: string, time: number, isStudio: boolean, seasons: boolean?): string
	local board, period = string.match(key, "^(%a+)_(%a+)$")
	assert(board and period, `bad board key {key}`)
	local name = if period == "week"
		then `{board}_{Leaderboards.weekKey(time)}`
		elseif period == "season" then `{board}_{if seasons == false then "all" else Seasons.id(time)}`
		else (STORE_NAMES[board] or board)
	if not PLAIN_BOARDS[board] then
		name ..= STORE_VERSION
	end
	return if isStudio then `{name}_Dev` else name
end

function Leaderboards.encode(stat: number, titleIndex: number, level: number): number
	local low = math.clamp(math.floor(level), 0, LEVEL_SLOTS - 1) * TITLE_SLOTS
		+ math.clamp(titleIndex, 0, TITLE_SLOTS - 1)
	return math.floor(stat) * LEVEL_SLOTS * TITLE_SLOTS + low
end

-- Returns the stat, the title index and the level.
function Leaderboards.decode(value: number): (number, number, number)
	return value // (LEVEL_SLOTS * TITLE_SLOTS), value % TITLE_SLOTS, value // TITLE_SLOTS % LEVEL_SLOTS
end

-- Starts the weekly stats over when the week has changed.
function Leaderboards.rollWeek(weekly: Weekly, time: number)
	local week = Leaderboards.weekKey(time)
	if weekly.week ~= week then
		weekly.week = week
		weekly.bestScore = 0
		weekly.exp = 0
	end
end

-- Counts a run's current score and newly earned EXP toward this week.
function Leaderboards.recordRun(weekly: Weekly, time: number, score: number, expGained: number)
	Leaderboards.rollWeek(weekly, time)
	weekly.bestScore = math.max(weekly.bestScore, score)
	weekly.exp += math.max(expGained, 0)
end

-- What each board should hold for this player now, by board key. Boards where the player has nothing to
-- show (no score, still level 1, nothing this week, fewer than `rankMinGames` ranked games this season, or ever when
-- `seasons` is false) are left out so they don't fill up with zeros.
function Leaderboards.values(
	stats: Stats,
	titleIndex: number,
	time: number,
	rankMinGames: number?,
	seasons: boolean?
): { [string]: number }
	local values: { [string]: number } = {}
	if stats.bestScore > 0 then
		values.Highscore_all = Leaderboards.encode(stats.bestScore, titleIndex, stats.level)
	end
	if stats.level > 1 then
		values.Level_all = Leaderboards.encode(stats.level, titleIndex, stats.level)
	end
	local weekly = stats.weekly
	if weekly.week == Leaderboards.weekKey(time) then
		if weekly.bestScore > 0 then
			values.Highscore_week = Leaderboards.encode(weekly.bestScore, titleIndex, stats.level)
		end
		if weekly.exp > 0 then
			values.Level_week = Leaderboards.encode(weekly.exp, titleIndex, stats.level)
		end
	end
	if stats.robuxDonated > 0 then
		values[Leaderboards.SUPPORTERS_KEY] = math.floor(stats.robuxDonated)
	end
	local pvp = stats.pvp
	local ranked = false
	if pvp and rankMinGames then
		if seasons == false then
			ranked = (pvp.games or 0) >= rankMinGames
		else
			ranked = pvp.season == Seasons.id(time) and pvp.seasonGames >= rankMinGames
		end
	end
	if pvp and ranked then
		values[Leaderboards.RANK_KEY] = Leaderboards.encode(pvp.rating, titleIndex, stats.level)
	end
	return values
end

-- The values that differ from what was last written, i.e. the writes to make.
function Leaderboards.changes(values: { [string]: number }, written: { [string]: number }): { [string]: number }
	local changes: { [string]: number } = {}
	for key, value in values do
		if written[key] ~= value then
			changes[key] = value
		end
	end
	return changes
end

-- The user ids worth asking Roblox for names: each one once, real ids only, none already `known`, at most `limit`
-- (UserService answers 250 ids a minute; the rest wait for the next refresh), in the order given.
function Leaderboards.namesToFetch(userIds: { number }, known: { [number]: any }, limit: number): { number }
	local fetch: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, userId in userIds do
		if #fetch >= limit then
			break
		end
		if userId > 0 and userId % 1 == 0 and not known[userId] and not seen[userId] then
			seen[userId] = true
			table.insert(fetch, userId)
		end
	end
	return fetch
end

return Leaderboards
