--!strict
-- The rules of Block Rain (ARG_LORE 7.1), the last game: pieces rain down, the player drops them on an 8×8 board, and
-- only the house (The Promise, sent by the server) is filled. A piece dropped where it doesn't belong is taken to a
-- spot of the house it fits, or off the board when it fits nowhere. No score, no losing.
-- Plain data with no require (pieces come in as cells), so Lune can check it.

export type Cell = { x: number, y: number }
export type Shape = { id: string, cells: { Cell }, color: number } -- cells: offsets from the piece's top-left
export type Placement = { id: string, cells: { Cell } } -- a piece of the house, cells on the board

export type Rain = {
	size: number,
	target: { [number]: boolean }, -- board index (y * size + x + 1) -> part of the house
	filled: { [number]: number }, -- board index -> colour of the block there
	houseIds: { string }, -- the pieces the house is made of
	noiseShare: number, -- share of pieces that are not the house's
}

-- What happened to a dropped piece: "placed" where it was dropped, "moved" to (x, y), or "removed" off the board.
export type Drop = { kind: "placed" | "moved" | "removed", x: number, y: number }

local BlockRain = {}

function BlockRain.new(house: { Placement }, size: number, noiseShare: number): Rain
	local target, ids, seen = {}, {}, {}
	for _, piece in house do
		for _, cell in piece.cells do
			target[cell.y * size + cell.x + 1] = true
		end
		if not seen[piece.id] then
			seen[piece.id] = true
			table.insert(ids, piece.id)
		end
	end
	return { size = size, target = target, filled = {}, houseIds = ids, noiseShare = noiseShare }
end

-- Whether `shape` fits on the house anywhere.
local function fitsSomewhere(rain: Rain, shape: Shape): boolean
	for y = 0, rain.size - 1 do
		for x = 0, rain.size - 1 do
			if BlockRain.fits(rain, shape, x, y) then
				return true
			end
		end
	end
	return false
end

-- The next piece to fall, from `shapes` (id -> shape): mostly a piece of the house that still fits on it (or, when none
-- does, any piece that does, so the house can always be finished), else one of the rest. `random` gives 0..1.
function BlockRain.nextId(rain: Rain, shapes: { [string]: Shape }, random: () -> number): string
	local useful, others = {}, {}
	for _, id in rain.houseIds do
		local shape = shapes[id]
		if shape and fitsSomewhere(rain, shape) then
			table.insert(useful, id)
		end
	end
	local ids = {}
	for id in shapes do
		table.insert(ids, id)
	end
	table.sort(ids) -- the same `random` gives the same piece
	local fallback = #useful == 0 -- no piece of the house fits what is left: any piece that does
	for _, id in ids do
		if fallback and fitsSomewhere(rain, shapes[id]) then
			table.insert(useful, id)
		elseif not table.find(useful, id) then
			table.insert(others, id)
		end
	end
	local pool = if (random() < rain.noiseShare and #others > 0) or #useful == 0 then others else useful
	return pool[math.clamp(math.floor(random() * #pool) + 1, 1, #pool)]
end

-- Whether `shape` with its top-left at (x, y) covers only empty cells of the house.
function BlockRain.fits(rain: Rain, shape: Shape, x: number, y: number): boolean
	for _, cell in shape.cells do
		local cx, cy = x + cell.x, y + cell.y
		if cx < 0 or cy < 0 or cx >= rain.size or cy >= rain.size then
			return false
		end
		local index = cy * rain.size + cx + 1
		if not rain.target[index] or rain.filled[index] then
			return false
		end
	end
	return true
end

local function fill(rain: Rain, shape: Shape, x: number, y: number)
	for _, cell in shape.cells do
		rain.filled[(y + cell.y) * rain.size + x + cell.x + 1] = shape.color
	end
end

-- Drops `shape` with its top-left at (x, y): where it fits there, else on the nearest spot of the house it fits.
function BlockRain.drop(rain: Rain, shape: Shape, x: number, y: number): Drop
	if BlockRain.fits(rain, shape, x, y) then
		fill(rain, shape, x, y)
		return { kind = "placed", x = x, y = y }
	end
	local best, bestX, bestY = math.huge, 0, 0
	for ty = 0, rain.size - 1 do
		for tx = 0, rain.size - 1 do
			local distance = (tx - x) ^ 2 + (ty - y) ^ 2
			if distance < best and BlockRain.fits(rain, shape, tx, ty) then
				best, bestX, bestY = distance, tx, ty
			end
		end
	end
	if best == math.huge then
		return { kind = "removed", x = x, y = y }
	end
	fill(rain, shape, bestX, bestY)
	return { kind = "moved", x = bestX, y = bestY }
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
