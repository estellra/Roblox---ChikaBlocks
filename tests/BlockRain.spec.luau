--!strict
local ArgConfig = require("../src/server/ArgConfig")
local ArgPatterns = require("../src/server/ArgPatterns")
local BlockRain = require("../src/client/Util/BlockRain")
local Config = require("../src/shared/Config")
local Pieces = require("../src/shared/Pieces")
local TestKit = require("./TestKit")

local SIZE = Config.GRID_SIZE
local SHAPES: { [string]: BlockRain.Shape } = Pieces.BY_ID :: any

local function newRain(): BlockRain.Rain
	return BlockRain.new(ArgPatterns.PROMISE, SIZE, ArgConfig.EGGS.block_rain.noiseShare)
end

-- Where each piece of the house goes: the top-left of its box.
local function cornerOf(piece: BlockRain.Placement): (number, number)
	local x, y = math.huge, math.huge
	for _, cell in piece.cells do
		x, y = math.min(x, cell.x), math.min(y, cell.y)
	end
	return x, y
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
		t.it("is finished once every piece of the house is where it goes", function()
			local rain = newRain()
			for index, piece in ArgPatterns.PROMISE do
				t.expect(BlockRain.isComplete(rain)).toBe(false)
				local x, y = cornerOf(piece)
				t.expect(BlockRain.drop(rain, SHAPES[piece.id], x, y)).toEqual({ kind = "placed", x = x, y = y })
				t.expect(BlockRain.isComplete(rain)).toBe(index == #ArgPatterns.PROMISE)
			end
		end)

		t.it("takes a wrong piece to the nearest spot it fits, or off the board", function()
			local rain = newRain()
			local floor = ArgPatterns.FLOOR
			local wrong = BlockRain.drop(rain, SHAPES.I4_H, 0, 7)
			t.expect(wrong).toEqual({ kind = "moved", x = floor.x, y = floor.y })
			-- Any piece may fill the house: four in a row also fit across the walls.
			t.expect(BlockRain.drop(rain, SHAPES.I4_H, floor.x, floor.y)).toEqual({ kind = "moved", x = 2, y = 3 })
			t.expect(BlockRain.drop(rain, SHAPES.O3, 2, 2).kind).toBe("removed") -- fits nowhere in the house
			t.expect(BlockRain.drop(rain, SHAPES.Dot, 9, -3).kind).toBe("moved") -- off the board, still a cell left
			local done = newRain()
			for _, piece in ArgPatterns.PROMISE do
				local x, y = cornerOf(piece)
				BlockRain.drop(done, SHAPES[piece.id], x, y)
			end
			t.expect(BlockRain.drop(done, SHAPES.Dot, 3, 3).kind).toBe("removed") -- the house is whole
		end)

		t.it("mostly rains the house's pieces, some others, and only pieces that can still go", function()
			local rain = newRain()
			local houseIds = {}
			for _, piece in ArgPatterns.PROMISE do
				houseIds[piece.id] = true
			end
			t.expect(houseIds[BlockRain.nextId(rain, SHAPES, sequence({ 0.9, 0.5 }))]).toBe(true)
			t.expect(houseIds[BlockRain.nextId(rain, SHAPES, sequence({ 0.1, 0.5 }))]).toBe(nil) -- below noiseShare
			-- Nearly done: only one cell left, which only the single block fits.
			for _, piece in ArgPatterns.PROMISE do
				local x, y = cornerOf(piece)
				BlockRain.drop(rain, SHAPES[piece.id], x, y)
			end
			local last = ArgPatterns.PROMISE_CELLS[1]
			rain.filled[last.y * SIZE + last.x + 1] = nil
			t.expect(BlockRain.nextId(rain, SHAPES, sequence({ 0.9, 0.3 }))).toBe("Dot")
		end)
	end)
end
