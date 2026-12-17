--!strict
local GlobalQueue = require("../src/server/Matchmaking/GlobalQueue")
local Rng = require("../src/shared/Rng")
local TestKit = require("./TestKit")

type Entry = GlobalQueue.Entry

local SETTINGS: GlobalQueue.Settings = {
	ENTRY_TTL = 30,
	CLAIM_TTL = 60,
	CANCEL_TTL = 15,
	LOCK_TTL = 10,
	MATCH_TTL = 600,
}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = deepCopy(inner)
	end
	return copy
end

type World = {
	clock: { now: number },
	data: { [string]: { [string]: { value: any, expires: number } } },
	broken: { on: boolean },
	reserved: { n: number },
	server: (jobId: string, onReserve: (() -> ())?) -> GlobalQueue.GlobalQueue,
	entry: (mode: string, userId: number) -> any,
}

-- A store shared by every fake server: values copied in and out, expiring on the shared clock.
local function world(): World
	local clock = { now = 1_800_000_000 }
	local data: { [string]: { [string]: { value: any, expires: number } } } = {}
	local broken = { on = false }
	local reserved = { n = 0 }

	local function read(map: string, key: string): any
		local slot = data[map] and data[map][key]
		if slot and slot.expires > clock.now then
			return deepCopy(slot.value)
		end
		return nil
	end

	local store: GlobalQueue.Store = {
		update = function(map: string, key: string, transform: (any) -> any, ttl: number): (boolean, any)
			if broken.on then
				return false, nil
			end
			local written = transform(read(map, key))
			if written == nil then
				return true, nil
			end
			data[map] = data[map] or {}
			data[map][key] = { value = deepCopy(written), expires = clock.now + ttl }
			return true, deepCopy(written)
		end,
		get = function(map: string, key: string): (boolean, any)
			if broken.on then
				return false, nil
			end
			return true, read(map, key)
		end,
		list = function(map: string): (boolean, { any })
			if broken.on then
				return false, {}
			end
			local out = {}
			for key in data[map] or {} do
				local value = read(map, key)
				if value ~= nil then
					table.insert(out, value)
				end
			end
			return true, out
		end,
	}

	local function server(jobId: string, onReserve: (() -> ())?): GlobalQueue.GlobalQueue
		return GlobalQueue.new({
			store = store,
			clock = function(): number
				return clock.now
			end,
			jobId = jobId,
			reserve = function(): (boolean, string?, string?)
				if onReserve then
					onReserve() -- the real call yields: other servers act meanwhile
				end
				reserved.n += 1
				return true, `code{reserved.n}`, `ps{reserved.n}`
			end,
			settings = SETTINGS,
		})
	end

	return {
		clock = clock,
		data = data,
		broken = broken,
		reserved = reserved,
		server = server,
		entry = function(mode: string, userId: number): any
			return read(GlobalQueue.queueMap(mode), tostring(userId))
		end,
	}
end

-- A mode that pairs waiting entries in order.
local function pairsMode(name: string?): GlobalQueue.Mode
	return {
		name = name or "duel",
		groupSize = 2,
		group = function(entries: { Entry }, _now: number): { { Entry } }
			local groups = {}
			for i = 1, #entries - 1, 2 do
				table.insert(groups, { entries[i], entries[i + 1] })
			end
			return groups
		end,
	}
end

local function userIdsOf(group: { Entry }): { number }
	local out = {}
	for _, entry in group do
		table.insert(out, entry.userId)
	end
	return out
end

return function(t: TestKit.TestKit)
	t.describe("GlobalQueue", function()
		t.it("pairs players of two servers and tells each server to teleport its own", function()
			local w = world()
			local a, b = w.server("A"), w.server("B")
			t.expect(a:publish("duel", 1, 1000, w.clock.now - 10)).toBe(true)
			t.expect(b:publish("duel", 2, 1020, w.clock.now - 5)).toBe(true)
			t.expect(a:lead("duel")).toBe(true)
			local ok, formed = a:pass(pairsMode())
			t.expect(ok).toBe(true)
			t.expect(#formed).toBe(1)
			t.expect(userIdsOf(formed[1].group)).toEqual({ 1, 2 }) -- longest waiting first
			t.expect(a:record(formed[1].matchId))
				.toEqual({ mode = "duel", userIds = { 1, 2 }, createdAt = w.clock.now })

			local status, entry = b:heartbeat("duel", 2)
			t.expect(status).toBe("claimed")
			t.expect((entry :: Entry).accessCode).toBe("code1")
			t.expect((entry :: Entry).matchId).toBe("ps1")
			t.expect((a:heartbeat("duel", 1))).toBe("claimed")
		end)

		t.it("lets one server lead a mode at a time, and another take over once it stops", function()
			local w = world()
			local a, b = w.server("A"), w.server("B")
			t.expect(a:lead("duel")).toBe(true)
			t.expect(b:lead("duel")).toBe(false)
			t.expect(b:lead("other")).toBe(true) -- modes don't share the lock
			w.clock.now += SETTINGS.LOCK_TTL - 1
			t.expect(a:lead("duel")).toBe(true) -- renewed
			w.clock.now += SETTINGS.LOCK_TTL - 1
			t.expect(b:lead("duel")).toBe(false)
			w.clock.now += 1 -- A stopped renewing
			t.expect(b:lead("duel")).toBe(true)
			t.expect(a:lead("duel")).toBe(false)
		end)

		t.it("claims a player once when two passes run at the same time", function()
			local w = world()
			local mode = pairsMode()
			local b = w.server("B")
			local a = w.server("A", function()
				b:pass(mode) -- B's whole pass runs while A waits for its reservation
			end)
			a:publish("duel", 1, 1000, 1)
			a:publish("duel", 2, 1000, 2)
			local _, formedA = a:pass(mode)
			t.expect(#formedA).toBe(0)
			t.expect(w.entry("duel", 1).matchId).toBe("ps1") -- B's match; A's reservation (ps2) is left unused
			t.expect(w.entry("duel", 2).matchId).toBe("ps1")
			t.expect(w.reserved.n).toBe(2)
		end)

		t.it("gives the group back when a member cancels during the pass", function()
			local w = world()
			local home: GlobalQueue.GlobalQueue
			local leader = w.server("L", function()
				t.expect((home:cancel("duel", 2))).toBe("cancelled")
			end)
			home = w.server("H")
			home:publish("duel", 1, 1000, 1)
			home:publish("duel", 2, 1000, 2)
			local _, formed = leader:pass(pairsMode())
			t.expect(#formed).toBe(0)
			local first = w.entry("duel", 1)
			t.expect(first.state).toBe("waiting")
			t.expect(first.matchId).toBe(nil)
			t.expect(first.accessCode).toBe(nil)
			t.expect(w.entry("duel", 2).state).toBe("cancelled")
			t.expect((home:heartbeat("duel", 1))).toBe("waiting")
		end)

		t.it("says too late to a cancel after the claim, with what to teleport to", function()
			local w = world()
			local home = w.server("H")
			home:publish("duel", 1, 1000, 1)
			home:publish("duel", 2, 1000, 2)
			w.server("L"):pass(pairsMode())
			local status, entry = home:cancel("duel", 1)
			t.expect(status).toBe("claimed")
			t.expect((entry :: Entry).accessCode).toBe("code1")
			t.expect(w.entry("duel", 1).state).toBe("claimed")
		end)

		t.it("doesn't claim a player who cancelled and queued again since the pass read them", function()
			local w = world()
			local home: GlobalQueue.GlobalQueue
			local leader = w.server("L", function()
				home:cancel("duel", 2)
				w.clock.now += 1
				home:publish("duel", 2, 1000, w.clock.now) -- a new wait: the pair read before is stale
			end)
			home = w.server("H")
			home:publish("duel", 1, 1000, w.clock.now - 5)
			home:publish("duel", 2, 1000, w.clock.now - 4)
			local _, formed = leader:pass(pairsMode())
			t.expect(#formed).toBe(0)
			t.expect(w.entry("duel", 2).state).toBe("waiting")
			t.expect(w.entry("duel", 1).state).toBe("waiting")
		end)

		t.it("lets entries expire without a heartbeat, and keeps them with one", function()
			local w = world()
			local home = w.server("H")
			home:publish("duel", 1, 1000, 1)
			home:publish("duel", 2, 1000, 1)
			w.clock.now += SETTINGS.ENTRY_TTL - 1
			t.expect((home:heartbeat("duel", 1))).toBe("waiting")
			w.clock.now += SETTINGS.ENTRY_TTL - 1
			t.expect((home:heartbeat("duel", 1))).toBe("waiting")
			t.expect((home:heartbeat("duel", 2))).toBe("gone")
			local _, formed = w.server("L"):pass(pairsMode())
			t.expect(#formed).toBe(0)
		end)

		t.it("leaves an entry alone once its player waits in another server", function()
			local w = world()
			local old, new = w.server("OLD"), w.server("NEW")
			old:publish("duel", 1, 1000, 1)
			new:publish("duel", 1, 1000, 5) -- rejoined elsewhere
			t.expect((old:heartbeat("duel", 1))).toBe("gone")
			t.expect((old:cancel("duel", 1))).toBe("cancelled")
			t.expect(w.entry("duel", 1).state).toBe("waiting") -- the old server's cancel didn't touch it
			t.expect((new:heartbeat("duel", 1))).toBe("waiting")
		end)

		t.it("keeps modes apart", function()
			local w = world()
			local home = w.server("H")
			home:publish("duel", 1, 1000, 1)
			home:publish("other", 2, 1000, 1)
			local _, formed = w.server("L"):pass(pairsMode())
			t.expect(#formed).toBe(0)
			local _, formedOther = w.server("L"):pass(pairsMode("other"))
			t.expect(#formedOther).toBe(0)
		end)

		t.it("skips a group of the wrong size or with a player twice", function()
			local w = world()
			local home = w.server("H")
			for userId = 1, 3 do
				home:publish("duel", userId, 1000, userId)
			end
			local bad: GlobalQueue.Mode = {
				name = "duel",
				groupSize = 2,
				group = function(entries: { Entry }): { { Entry } }
					return { { entries[1] }, { entries[2], entries[2] }, { entries[2], entries[3] } }
				end,
			}
			local _, formed = w.server("L"):pass(bad)
			t.expect(#formed).toBe(0) -- the third group reuses player 2 from the second
			t.expect(w.reserved.n).toBe(0)
		end)

		t.it("does nothing when reserving fails, and tries again next pass", function()
			local w = world()
			local home = w.server("H")
			home:publish("duel", 1, 1000, 1)
			home:publish("duel", 2, 1000, 2)
			local failing = GlobalQueue.new({
				store = (w.server("X") :: any).deps.store,
				clock = function(): number
					return w.clock.now
				end,
				jobId = "L",
				reserve = function(): (boolean, string?, string?)
					return false, nil, nil
				end,
				settings = SETTINGS,
			})
			local _, formed = failing:pass(pairsMode())
			t.expect(#formed).toBe(0)
			t.expect(w.entry("duel", 1).state).toBe("waiting")
			local _, again = w.server("L"):pass(pairsMode())
			t.expect(#again).toBe(1)
		end)

		t.it("reports a store that can't be reached", function()
			local w = world()
			local home = w.server("H")
			w.broken.on = true
			t.expect(home:publish("duel", 1, 1000, 1)).toBe(false)
			t.expect((home:heartbeat("duel", 1))).toBe("error")
			t.expect((home:cancel("duel", 1))).toBe("error")
			t.expect(home:lead("duel")).toBe(false)
			t.expect((home:pass(pairsMode()))).toBe(false)
			t.expect(home:record("ps1")).toBe(nil)
		end)

		t.it("ignores malformed values in the store", function()
			t.expect(GlobalQueue.asRecord({ mode = "duel", userIds = { 1, "2" }, createdAt = 1 })).toBe(nil)
			t.expect(GlobalQueue.asRecord({ mode = "duel", userIds = {}, createdAt = 1 })).toBe(nil)
			t.expect(GlobalQueue.asRecord("x")).toBe(nil)
			local w = world()
			local home = w.server("H")
			home:publish("duel", 1, 1000, 1)
			w.data["MM_duel"]["2"] = { value = { userId = 2, state = "waiting" }, expires = math.huge }
			local _, formed = w.server("L"):pass(pairsMode())
			t.expect(#formed).toBe(0)
		end)

		t.it("never claims a player twice, whatever servers do in between (300 random steps)", function()
			local w = world()
			local rng = Rng.new(29)
			local servers = { w.server("S1"), w.server("S2"), w.server("S3") }
			local mode = pairsMode()
			local members: { [string]: { number } } = {}
			for _ = 1, 300 do
				local server = servers[rng:nextInt(1, #servers)]
				local userId = rng:nextInt(1, 8)
				local roll = rng:nextInt(1, 6)
				if roll == 1 then
					local entry = w.entry("duel", userId)
					if entry == nil or entry.state ~= "claimed" then
						server:publish("duel", userId, 1000, w.clock.now)
					end
				elseif roll == 2 then
					server:cancel("duel", userId)
				elseif roll == 3 then
					server:heartbeat("duel", userId)
				elseif roll == 4 then
					local _, formed = server:pass(mode)
					for _, match in formed do
						local ids = userIdsOf(match.group)
						t.expect(#ids).toBe(2)
						t.expect(ids[1] ~= ids[2]).toBe(true)
						members[match.matchId] = ids
						for _, id in ids do -- a formed match holds both its players
							t.expect(w.entry("duel", id).matchId).toBe(match.matchId)
						end
					end
				else
					w.clock.now += rng:nextInt(1, 20)
				end
				-- Every claim in the store belongs to a match that was formed whole, with this player in it.
				for id = 1, 8 do
					local entry = w.entry("duel", id)
					if entry and entry.state == "claimed" then
						local ids = members[entry.matchId]
						t.expect(ids ~= nil and table.find(ids, id) ~= nil).toBe(true)
					end
				end
			end
			t.expect(next(members) ~= nil).toBe(true) -- the walk did form matches
		end)
	end)
end
