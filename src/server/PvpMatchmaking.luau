--!strict
-- Ranked PVP in the shared queue (docs/PHASE9.md, M39): how the pass pairs waiting entries. It is the same Matchmaker
-- as the queue of one server, built afresh each pass from the entries with the time each started waiting, so windows
-- widen the same way; who met recently is not remembered across passes (PairLimits still caps a pair's rated matches).
-- Pure Luau so Lune can test it.
local Matchmaker = require("./Matchmaker")

local PvpMatchmaking = {}

PvpMatchmaking.MODE = "pvp_ranked"

export type Entry = { userId: number, rating: number, since: number }

--- Pairs the entries (longest waiting first) as Matchmaker would at `now`; returns the pairs of entries.
function PvpMatchmaking.group<E>(entries: { E & Entry }, now: number, settings: Matchmaker.Settings): { { E & Entry } }
	local queue = Matchmaker.new({
		clock = function(): number
			return now
		end,
		settings = settings,
	})
	local byUserId = {}
	for _, entry in entries do
		byUserId[entry.userId] = entry
		queue:enqueue(entry.userId, entry.rating, entry.since)
	end
	local groups = {}
	for _, pair in queue:tick() do
		table.insert(groups, { byUserId[pair[1]], byUserId[pair[2]] })
	end
	return groups
end

return PvpMatchmaking
