--!strict
-- The rules of a match server (docs/PHASE9.md, M37): a reserved server of the same place that the shared queue sent
-- a group to. It takes only the players in its match record, and starts the match once all of them are in and loaded,
-- or gives up after `timeout` seconds. Pure Luau so Lune can test it; the clock is passed in.

local MatchServer = {}
MatchServer.__index = MatchServer

-- "public": a normal server. "private": a VIP server (has an owner). "match": reserved by the shared queue.
export type Role = "public" | "private" | "match"

--- The role of a server from game.PrivateServerId and game.PrivateServerOwnerId.
function MatchServer.role(privateServerId: string, privateServerOwnerId: number): Role
	if privateServerId == "" then
		return "public"
	elseif privateServerOwnerId ~= 0 then
		return "private"
	end
	return "match"
end

-- "waiting": not everyone is ready. "ready": start the match now (said once). "started": it was started.
-- "timeout": someone never came; send those here back (said once). "over": after a timeout.
export type Phase = "waiting" | "ready" | "started" | "timeout" | "over"

export type Deps = { clock: () -> number, timeout: number }

export type MatchServer = typeof(setmetatable(
	{} :: {
		deps: Deps,
		expected: { [number]: boolean },
		ready: { [number]: boolean },
		openedAt: number,
		phase: Phase,
	},
	MatchServer
))

--- A match server expecting these UserIds (from its match record), from now.
function MatchServer.new(deps: Deps, userIds: { number }): MatchServer
	local expected = {}
	for _, userId in userIds do
		expected[userId] = true
	end
	return setmetatable(
		{ deps = deps, expected = expected, ready = {}, openedAt = deps.clock(), phase = "waiting" :: Phase },
		MatchServer
	)
end

--- Whether this player belongs here. Anyone else is sent away.
function MatchServer.admits(self: MatchServer, userId: number): boolean
	return self.expected[userId] == true
end

--- The player is in and their data is loaded.
function MatchServer.arrive(self: MatchServer, userId: number)
	if self.expected[userId] then
		self.ready[userId] = true
	end
end

--- The player left (before the match: they are no longer ready).
function MatchServer.leave(self: MatchServer, userId: number)
	self.ready[userId] = nil
end

--- The UserIds that are in and ready now.
function MatchServer.present(self: MatchServer): { number }
	local out = {}
	for userId in self.ready do
		table.insert(out, userId)
	end
	table.sort(out)
	return out
end

--- Where the match stands; call it on each arrival and every second. "ready" and "timeout" are said once each.
function MatchServer.check(self: MatchServer): Phase
	if self.phase == "ready" then
		self.phase = "started"
	elseif self.phase == "timeout" then
		self.phase = "over"
	elseif self.phase == "waiting" then
		local all = true
		for userId in self.expected do
			all = all and self.ready[userId] == true
		end
		if all then
			self.phase = "ready"
		elseif self.deps.clock() - self.openedAt >= self.deps.timeout then
			self.phase = "timeout"
		end
	end
	return self.phase
end

return MatchServer
