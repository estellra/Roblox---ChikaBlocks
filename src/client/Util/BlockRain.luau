--!strict
-- The rules of Block Rain (ARG_LORE 7.1), the last game: single blocks rain down (as the preview, MOCKUP_CH05 B3), the
-- player drops them on an 8×8 board, and only the house (The Promise, sent by the server) is filled. Any block fills
-- any empty cell of the house; one dropped elsewhere is taken to the nearest empty cell, or off the board once the
-- house is whole. No score, no losing.
-- Plain data with no require (pieces come in as cells), so Lune can check it.

export type Cell = { x: number, y: number }
export type Placement = { id: string, cells: { Cell } } -- a piece of the house, cells on the board

export type Rain = {
	size: number,
	target: { [number]: number }, -- board index (y * size + x + 1) -> colour of the house there
	filled: { [number]: number }, -- board index -> colour of the block there
}

-- What happened to a dropped block: "placed" where it was dropped, "moved" to (x, y), or "removed" off the board.
export type Drop = { kind: "placed" | "moved" | "removed", x: number, y: number }

local BlockRain = {}

-- `colors` gives each piece id of the house its colour (Pieces.BY_ID).
function BlockRain.new(house: { Placement }, size: number, colors: { [string]: { color: number } }): Rain
	local target = {}
	for _, piece in house do
		local color = colors[piece.id] and colors[piece.id].color or 1
		for _, cell in piece.cells do
			target[cell.y * size + cell.x + 1] = color
		end
	end
	return { size = size, target = target, filled = {} }
end

-- The next block's colour: that of an empty cell of the house, so the rain is mostly the colours still missing; nil
-- once the house is whole. `random` gives 0..1.
function BlockRain.nextColor(rain: Rain, random: () -> number): number?
	local empty = {}
	for index, color in rain.target do
		if not rain.filled[index] then
			table.insert(empty, { index, color })
		end
	end
	if #empty == 0 then
		return nil
	end
	table.sort(empty, function(a, b)
		return a[1] < b[1]
	end) -- the same `random` gives the same colour
	return empty[math.clamp(math.floor(random() * #empty) + 1, 1, #empty)][2]
end

local function isEmpty(rain: Rain, x: number, y: number): boolean
	if x < 0 or y < 0 or x >= rain.size or y >= rain.size then
		return false
	end
	local index = y * rain.size + x + 1
	return rain.target[index] ~= nil and rain.filled[index] == nil
end

-- Drops a block of `color` on (x, y): there when it is an empty cell of the house, else on the nearest one.
function BlockRain.drop(rain: Rain, color: number, x: number, y: number): Drop
	local kind, bestX, bestY = "placed", x, y
	if not isEmpty(rain, x, y) then
		local best = math.huge
		for ty = 0, rain.size - 1 do
			for tx = 0, rain.size - 1 do
				local distance = (tx - x) ^ 2 + (ty - y) ^ 2
				if distance < best and isEmpty(rain, tx, ty) then
					best, bestX, bestY = distance, tx, ty
				end
			end
		end
		if best == math.huge then
			return { kind = "removed", x = x, y = y }
		end
		kind = "moved"
	end
	rain.filled[bestY * rain.size + bestX + 1] = color
	return { kind = kind :: any, x = bestX, y = bestY }
end

function BlockRain.isComplete(rain: Rain): boolean
	for index in rain.target do
		if not rain.filled[index] then
			return false
		end
	end
	return true
end

return BlockRain
