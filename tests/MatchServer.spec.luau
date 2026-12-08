--!strict
local MatchServer = require("../src/server/Matchmaking/MatchServer")
local TestKit = require("./TestKit")

local TIMEOUT = 30

local function harness(userIds: { number }): (MatchServer.MatchServer, { now: number })
	local clock = { now = 100 }
	local server = MatchServer.new({
		clock = function(): number
			return clock.now
		end,
		timeout = TIMEOUT,
	}, userIds)
	return server, clock
end

return function(t: TestKit.TestKit)
	t.describe("MatchServer", function()
		t.it("tells public, private and match servers apart", function()
			t.expect(MatchServer.role("", 0)).toBe("public")
			t.expect(MatchServer.role("abc", 12345)).toBe("private")
			t.expect(MatchServer.role("abc", 0)).toBe("match")
		end)

		t.it("admits only the players of its record", function()
			local server = harness({ 1, 2 })
			t.expect(server:admits(1)).toBe(true)
			t.expect(server:admits(3)).toBe(false)
			server:arrive(3)
			t.expect(server:present()).toEqual({})
		end)

		t.it("starts once everyone is in, and says so once", function()
			local server = harness({ 1, 2 })
			server:arrive(2)
			t.expect(server:check()).toBe("waiting")
			server:arrive(1)
			t.expect(server:check()).toBe("ready")
			t.expect(server:check()).toBe("started")
			t.expect(server:present()).toEqual({ 1, 2 })
		end)

		t.it("gives up after the timeout when someone never came, and says so once", function()
			local server, clock = harness({ 1, 2 })
			server:arrive(1)
			clock.now += TIMEOUT - 1
			t.expect(server:check()).toBe("waiting")
			clock.now += 1
			t.expect(server:check()).toBe("timeout")
			t.expect(server:present()).toEqual({ 1 })
			server:arrive(2) -- too late
			t.expect(server:check()).toBe("over")
		end)

		t.it("doesn't count a player who came and left", function()
			local server, clock = harness({ 1, 2 })
			server:arrive(1)
			server:arrive(2)
			server:leave(2)
			t.expect(server:present()).toEqual({ 1 })
			clock.now += TIMEOUT
			t.expect(server:check()).toBe("timeout")
		end)
	end)
end
