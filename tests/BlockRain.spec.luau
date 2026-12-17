--!strict
local ArgPatterns = require("../src/server/ArgPatterns")
local BlockRain = require("../src/client/Util/BlockRain")
local Config = require("../src/shared/Config")
local Pieces = require("../src/shared/Pieces")
local TestKit = require("./TestKit")

local SIZE = Config.GRID_SIZE

local function newRain(): BlockRain.Rain
	return BlockRain.new(ArgPatterns.PROMISE, SIZE, Pieces.BY_ID)
end

-- A `random` that gives these numbers in turn.
local function sequence(values: { number }): () -> number
	local i = 0
	return function()
		i += 1
		return values[(i - 1) % #values + 1]
	end
end

return function(t: TestKit.TestKit)
	t.describe("BlockRain", function()
		t.it("is finished once every cell of the house has a block, whatever its colour", function()
			local rain = newRain()
			local cells = ArgPatterns.PROMISE_CELLS
			for index, cell in cells do
				t.expect(BlockRain.isComplete(rain)).toBe(false)
				t.expect(BlockRain.drop(rain, 1, cell.x, cell.y)).toEqual({ kind = "placed", x = cell.x, y = cell.y })
				t.expect(BlockRain.isComplete(rain)).toBe(index == #cells)
			end
		end)

		t.it("takes a block dropped off the house to the nearest empty cell, or off the board", function()
			local rain = newRain()
			local first = ArgPatterns.PROMISE_CELLS[1]
			BlockRain.drop(rain, 1, first.x, first.y)
			local again = BlockRain.drop(rain, 2, first.x, first.y) -- that cell is taken now
			t.expect(again.kind).toBe("moved")
			t.expect(rain.filled[again.y * SIZE + again.x + 1]).toBe(2)
			t.expect(math.abs(again.x - first.x) + math.abs(again.y - first.y) <= 2).toBe(true)
			t.expect(BlockRain.drop(rain, 3, 0, 0).kind).toBe("moved") -- the corner is not the house
			local done = newRain()
			for _, cell in ArgPatterns.PROMISE_CELLS do
				BlockRain.drop(done, 1, cell.x, cell.y)
			end
			t.expect(BlockRain.drop(done, 1, 3, 3).kind).toBe("removed") -- the house is whole
		end)

		t.it("rains the colours of the cells still empty, and nothing once the house is whole", function()
			local rain = newRain()
			local colors = {}
			for _, piece in ArgPatterns.PROMISE do
				colors[Pieces.BY_ID[piece.id].color] = true
			end
			for _, value in { 0, 0.3, 0.6, 0.99 } do
				t.expect(colors[BlockRain.nextColor(rain, sequence({ value })) :: number]).toBe(true)
			end
			for index, cell in ArgPatterns.PROMISE_CELLS do -- all but the last
				if index > 1 then
					BlockRain.drop(rain, 1, cell.x, cell.y)
				end
			end
			local last = ArgPatterns.PROMISE_CELLS[1]
			local lastColor = rain.target[last.y * SIZE + last.x + 1]
			t.expect(BlockRain.nextColor(rain, sequence({ 0.7 }))).toBe(lastColor)
			BlockRain.drop(rain, 1, last.x, last.y)
			t.expect(BlockRain.nextColor(rain, sequence({ 0.7 }))).toBe(nil)
		end)
	end)
end
