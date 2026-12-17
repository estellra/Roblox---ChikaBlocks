--!strict
local Config = require("../src/shared/Config")
local PvpMatchmaking = require("../src/server/PvpMatchmaking")
local TestKit = require("./TestKit")

local QUEUE = Config.PVP.QUEUE

type Entry = { userId: number, rating: number, since: number, jobId: string }

local function entry(userId: number, rating: number, since: number): Entry
	return { userId = userId, rating = rating, since = since, jobId = `job{userId}` }
end

local function ids(groups: { { Entry } }): { string }
	local out = {}
	for _, group in groups do
		table.insert(out, `{group[1].userId}+{group[2].userId}`)
	end
	return out
end

return function(t: TestKit.TestKit)
	t.describe("PvpMatchmaking", function()
		t.it("pairs entries whose windows, widened by their wait, cover each other", function()
			local now = 1000
			local groups = PvpMatchmaking.group({
				entry(1, 1000, now - 10), -- accepts 300
				entry(2, 1250, now), -- accepts 100: not yet
			}, now, QUEUE)
			t.expect(#groups).toBe(0)
			groups = PvpMatchmaking.group({ entry(1, 1000, now - 10), entry(2, 1250, now - 8) }, now, QUEUE)
			t.expect(ids(groups)).toEqual({ "1+2" })
			t.expect(groups[1][1].jobId).toBe("job1") -- the entries themselves come back
		end)

		t.it("serves the longest waiting first, whatever order the entries come in", function()
			local now = 1000
			local groups = PvpMatchmaking.group({
				entry(3, 1040, now - 1),
				entry(2, 1050, now - 5),
				entry(1, 1000, now - 6),
			}, now, QUEUE)
			t.expect(ids(groups)).toEqual({ "1+2" })
		end)

		t.it("leaves an odd one out", function()
			local groups = PvpMatchmaking.group({ entry(1, 1000, 0), entry(2, 1000, 0), entry(3, 1000, 0) }, 0, QUEUE)
			t.expect(#groups).toBe(1)
		end)
	end)
end
