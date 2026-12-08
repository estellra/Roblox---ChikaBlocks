--!strict
-- The queue every server shares, for any mode (docs/PHASE9.md, M37). Pure Luau so Lune can test it; the store, the
-- clock and server reservation are passed in. In the game the store is MemoryStore (MatchmakingService, M38).
--
-- A player whose server couldn't match them in time gets an entry "MM_<mode>/<UserId>" = waiting. Their server keeps
-- it alive (heartbeat) and, once it says claimed, teleports them with the access code in it. One server per mode
-- holds the lock "MM_Lock/<mode>" and runs the passes: it reads the waiting entries, lets the mode group them,
-- reserves a server for each group, writes the match record "MM_Match/<PrivateServerId>", then claims the group's
-- entries one by one. Every change to an entry is an atomic update that checks its state, so a player is claimed at
-- most once even when two servers run a pass at the same time; a group whose claim fails part way is given back.
-- Nothing is ever removed: entries, records and the lock just expire.

-- The shared store. `update` changes `map/key` with `transform` (which may run again if another server changed it
-- meanwhile; returning nil leaves the value as it is) and keeps it `ttl` seconds; it returns the value written, nil
-- when the transform left it. `get` and `list` read. All return false first when the store can't be reached.
export type Store = {
	update: (map: string, key: string, transform: (old: any) -> any, ttl: number) -> (boolean, any),
	get: (map: string, key: string) -> (boolean, any),
	list: (map: string) -> (boolean, { any }),
}

export type State = "waiting" | "claimed" | "cancelled"

export type Entry = {
	userId: number,
	rating: number,
	since: number, -- clock time the player started waiting (in their server)
	jobId: string, -- the server the player waits in
	state: State,
	matchId: string?, -- the PrivateServerId, once claimed
	accessCode: string?, -- for TeleportAsync, once claimed
}

-- What the match server reads to know who to expect.
export type MatchRecord = { mode: string, userIds: { number }, createdAt: number }

-- What a mode tells the queue. `group` gets the waiting entries, longest waiting first, and returns the groups to
-- form now, each of `groupSize` of them; entries it leaves out keep waiting.
export type Mode = {
	name: string,
	groupSize: number,
	group: (entries: { Entry }, now: number) -> { { Entry } },
}

export type Settings = {
	ENTRY_TTL: number, -- a waiting entry lives this long without a heartbeat
	CLAIM_TTL: number, -- a claimed entry, long enough for its server to see it
	CANCEL_TTL: number, -- a cancelled entry, long enough for a pass that read it as waiting to fail its claim
	LOCK_TTL: number, -- the lock, so another server takes over this soon after its holder stops
	MATCH_TTL: number, -- the match record
}

export type Deps = {
	store: Store,
	clock: () -> number, -- Unix seconds (os.time in the game), shared by servers
	jobId: string, -- this server
	reserve: () -> (boolean, string?, string?), -- reserves a match server: ok, access code, PrivateServerId
	settings: Settings,
}

-- What a heartbeat or a cancel found: still waiting, claimed (teleport now), or nothing to act on.
export type Status = "waiting" | "claimed" | "cancelled" | "gone" | "error"

local LOCK_MAP = "MM_Lock"
local MATCH_MAP = "MM_Match"

local GlobalQueue = {}
GlobalQueue.__index = GlobalQueue

export type GlobalQueue = typeof(setmetatable({} :: { deps: Deps }, GlobalQueue))

function GlobalQueue.new(deps: Deps): GlobalQueue
	return setmetatable({ deps = deps }, GlobalQueue)
end

function GlobalQueue.queueMap(modeName: string): string
	return `MM_{modeName}`
end

function GlobalQueue.matchMap(): string
	return MATCH_MAP
end

-- Values come back from a store other servers write: take only well-formed ones.
local function asEntry(value: any): Entry?
	if
		type(value) == "table"
		and type(value.userId) == "number"
		and type(value.rating) == "number"
		and type(value.since) == "number"
		and type(value.jobId) == "string"
		and (value.state == "waiting" or value.state == "claimed" or value.state == "cancelled")
	then
		return value :: Entry
	end
	return nil
end

--- The match record as stored, or nil when the value isn't one.
function GlobalQueue.asRecord(value: any): MatchRecord?
	if type(value) ~= "table" or type(value.mode) ~= "string" or type(value.createdAt) ~= "number" then
		return nil
	end
	if type(value.userIds) ~= "table" or #value.userIds == 0 then
		return nil
	end
	for _, userId in value.userIds do
		if type(userId) ~= "number" then
			return nil
		end
	end
	return value :: MatchRecord
end

local function with(entry: Entry, changes: { [string]: any }): Entry
	local copy = table.clone(entry) :: any
	for key, value in changes do
		copy[key] = value
	end
	return copy
end

--- Puts the player in the mode's shared queue (replacing an entry of theirs from before). False when the store fails.
function GlobalQueue.publish(
	self: GlobalQueue,
	modeName: string,
	userId: number,
	rating: number,
	since: number
): boolean
	local entry: Entry = { userId = userId, rating = rating, since = since, jobId = self.deps.jobId, state = "waiting" }
	local ok = self.deps.store.update(GlobalQueue.queueMap(modeName), tostring(userId), function(): any
		return entry
	end, self.deps.settings.ENTRY_TTL)
	return ok
end

--- Keeps the player's entry alive. "claimed" comes with the entry (its accessCode and matchId): teleport them now.
--- "gone" means the entry expired or belongs to another server now: they are no longer in the shared queue.
function GlobalQueue.heartbeat(self: GlobalQueue, modeName: string, userId: number): (Status, Entry?)
	local seen: Entry? = nil
	local ok = self.deps.store.update(GlobalQueue.queueMap(modeName), tostring(userId), function(old: any): any
		local entry = asEntry(old)
		seen = entry
		if entry and entry.jobId == self.deps.jobId and entry.state == "waiting" then
			return entry -- written again: a new expiry
		end
		return nil
	end, self.deps.settings.ENTRY_TTL)
	if not ok then
		return "error", nil
	end
	local entry = seen
	if entry == nil or entry.jobId ~= self.deps.jobId then
		return "gone", nil
	end
	return entry.state, entry
end

--- Takes the player out of the shared queue, unless a pass has claimed them already: then "claimed" and the entry,
--- and the match goes ahead. "cancelled" also when there was nothing to cancel.
-- shortcut: on "error" the caller drops the player anyway; a pass may still claim the entry before it expires, and
-- their opponent then waits out the arrival timeout. Keep heartbeating cancelled players if that shows up.
function GlobalQueue.cancel(self: GlobalQueue, modeName: string, userId: number): (Status, Entry?)
	local seen: Entry? = nil
	local ok = self.deps.store.update(GlobalQueue.queueMap(modeName), tostring(userId), function(old: any): any
		local entry = asEntry(old)
		seen = entry
		if entry and entry.jobId == self.deps.jobId and entry.state == "waiting" then
			return with(entry, { state = "cancelled" })
		end
		return nil
	end, self.deps.settings.CANCEL_TTL)
	if not ok then
		return "error", nil
	end
	local entry = seen
	if entry and entry.jobId == self.deps.jobId and entry.state == "claimed" then
		return "claimed", entry
	end
	return "cancelled", nil
end

--- Takes or keeps the mode's lock for this server. True while this server is the one to run passes.
function GlobalQueue.lead(self: GlobalQueue, modeName: string): boolean
	local jobId = self.deps.jobId
	local ok, written = self.deps.store.update(LOCK_MAP, modeName, function(old: any): any
		if old == nil or old == jobId then
			return jobId
		end
		return nil
	end, self.deps.settings.LOCK_TTL)
	return ok and written == jobId
end

-- Claims every entry of the group for the match, or none: a failed claim gives back the ones made.
local function claimGroup(
	self: GlobalQueue,
	map: string,
	group: { Entry },
	matchId: string,
	accessCode: string
): boolean
	local claimed: { Entry } = {}
	for _, member in group do
		local ok, written = self.deps.store.update(map, tostring(member.userId), function(old: any): any
			local entry = asEntry(old)
			-- The same entry the pass read: a player who cancelled and queued again since is not taken.
			if entry and entry.state == "waiting" and entry.jobId == member.jobId and entry.since == member.since then
				return with(entry, { state = "claimed", matchId = matchId, accessCode = accessCode })
			end
			return nil
		end, self.deps.settings.CLAIM_TTL)
		if not (ok and written) then
			for _, done in claimed do
				self.deps.store.update(map, tostring(done.userId), function(old: any): any
					local entry = asEntry(old)
					if entry and entry.state == "claimed" and entry.matchId == matchId then
						local back = with(entry, { state = "waiting" })
						back.matchId, back.accessCode = nil, nil
						return back
					end
					return nil
				end, self.deps.settings.ENTRY_TTL)
			end
			return false
		end
		table.insert(claimed, member)
	end
	return true
end

--- One pass for the mode (call only while lead() holds): groups the waiting entries and forms a match for each group
--- it can claim whole. Returns the matches formed (PrivateServerId and the group). False when the store fails.
function GlobalQueue.pass(self: GlobalQueue, mode: Mode): (boolean, { { matchId: string, group: { Entry } } })
	local map = GlobalQueue.queueMap(mode.name)
	local formed = {}
	local ok, values = self.deps.store.list(map)
	if not ok then
		return false, formed
	end
	local waiting: { Entry } = {}
	for _, value in values do
		local entry = asEntry(value)
		if entry and entry.state == "waiting" then
			table.insert(waiting, entry)
		end
	end
	table.sort(waiting, function(a: Entry, b: Entry): boolean
		if a.since ~= b.since then
			return a.since < b.since
		end
		return a.userId < b.userId
	end)

	local now = self.deps.clock()
	local used: { [number]: boolean } = {}
	for _, group in mode.group(waiting, now) do
		-- Defend against a mode that returns a wrong-sized group or reuses a player.
		local valid = #group == mode.groupSize
		for _, member in group do
			valid = valid and not used[member.userId]
			used[member.userId] = true
		end
		if not valid then
			continue
		end
		local reserved, accessCode, matchId = self.deps.reserve()
		if not (reserved and accessCode and matchId) then
			continue -- try again next pass
		end
		local userIds = {}
		for _, member in group do
			table.insert(userIds, member.userId)
		end
		local record: MatchRecord = { mode = mode.name, userIds = userIds, createdAt = now }
		-- The record goes first, so a match server started by a claimed player always finds it.
		local wrote = self.deps.store.update(MATCH_MAP, matchId, function(): any
			return record
		end, self.deps.settings.MATCH_TTL)
		if wrote and claimGroup(self, map, group, matchId, accessCode) then
			table.insert(formed, { matchId = matchId, group = group })
		end
	end
	return true, formed
end

--- The match record of this reserved server, nil when there is none (yet) or the store fails.
function GlobalQueue.record(self: GlobalQueue, matchId: string): MatchRecord?
	local ok, value = self.deps.store.get(MATCH_MAP, matchId)
	return if ok then GlobalQueue.asRecord(value) else nil
end

return GlobalQueue
