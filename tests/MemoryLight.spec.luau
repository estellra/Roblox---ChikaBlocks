--!strict
local MemoryLight = require("../src/client/Util/MemoryLight")
local TestKit = require("./TestKit")

return function(t: TestKit.TestKit)
	t.describe("MemoryLight", function()
		t.it("lights the middle fully and nothing past the radius", function()
			local trail = MemoryLight.new()
			t.expect(MemoryLight.at(trail, 100, 100, 50, 0, 100, 100)).toBe(1)
			t.expect(MemoryLight.at(trail, 100, 100, 50, 0, 160, 100)).toBe(0)
			local half = MemoryLight.at(trail, 100, 100, 50, 0, 125, 100)
			t.expect(half > 0 and half < 1).toBe(true)
		end)

		t.it("keeps a spot lit after the ember leaves, then lets it go dark", function()
			local trail = MemoryLight.new()
			MemoryLight.step(trail, 100, 100, 50, 0)
			MemoryLight.step(trail, 400, 100, 50, 0.1) -- moved away: a second spot
			t.expect(#trail.points).toBe(2)
			local soon = MemoryLight.at(trail, 400, 100, 50, 0.5, 100, 100)
			local later = MemoryLight.at(trail, 400, 100, 50, 2, 100, 100)
			t.expect(soon > later and later > 0).toBe(true)
			MemoryLight.step(trail, 400, 100, 50, MemoryLight.FADE + 0.2)
			t.expect(#trail.points).toBe(1) -- the first spot is forgotten
			t.expect(MemoryLight.at(trail, 400, 100, 50, MemoryLight.FADE + 0.2, 100, 100)).toBe(0)
		end)

		t.it("leaves no new spot while the ember stays put", function()
			local trail = MemoryLight.new()
			for i = 0, 10 do
				MemoryLight.step(trail, 100 + i, 100, 50, i * 0.01)
			end
			t.expect(#trail.points).toBe(1)
		end)
	end)
end
