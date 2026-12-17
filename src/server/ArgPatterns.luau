--!strict
-- The ARG's shapes (ARG_LORE 5 and 7.2), server-only: The Promise (the house), The Forgotten (the house without its
-- floor) and the picture the board turns into at the end. Cells are { x, y } with 0, 0 the top-left of the 8×8 board.
-- Plain data with no require: server modules can't reach Shared under Lune (a test checks the size matches Config).

local SIZE = 8

-- Letters are pieces, "." is empty. Each piece is a real orientation from Shared.Pieces, placed as it is dealt.
local PROMISE_ROWS = {
	"........",
	"...AB...",
	"..AABB..",
	".CCABDD.",
	"..C..D..",
	"..C..D..",
	"..EEEE..",
	"........",
}
local PIECE_OF = { A = "T4_4", B = "T4_3", C = "L4_3", D = "J4_3", E = "I4_H" }
local FLOOR = "E" -- the piece The Forgotten is missing: A's floor

-- The picture: s sky, c cloud, u sun, d door, g grass; house letters keep the house's colours.
local PICTURE_ROWS = {
	"ssccssuu",
	"sssABsuu",
	"ssAABBss",
	"sCCABDDs",
	"ssCddDss",
	"ssCddDss",
	"ggEEEEgg",
	"gggggggg",
}
local PICTURE_COLORS = {
	s = "#bfe3ff", -- sky
	c = "#ffffff", -- cloud
	u = "#ffe9a8", -- butter-yellow sun
	d = "#b98a6a", -- door
	g = "#a9dc9a", -- grass
	A = "#c9b6f2", -- lavender roof
	B = "#c9b6f2",
	C = "#f7b6cf", -- pink walls
	D = "#f7b6cf",
	E = "#8ccfff", -- sky-blue floor
}

export type Cell = { x: number, y: number }
export type PiecePlacement = { id: string, cells: { Cell } }

local function piecesOf(rows: { string }, skip: string?): { PiecePlacement }
	local byLetter: { [string]: PiecePlacement } = {}
	local order = {}
	for y, row in rows do
		for x = 1, #row do
			local letter = string.sub(row, x, x)
			if letter ~= "." and letter ~= skip then
				local piece = byLetter[letter]
				if not piece then
					piece = { id = PIECE_OF[letter], cells = {} }
					byLetter[letter] = piece
					table.insert(order, letter)
				end
				table.insert(piece.cells, { x = x - 1, y = y - 1 })
			end
		end
	end
	local list = {}
	for _, letter in order do
		table.insert(list, byLetter[letter])
	end
	return list
end

local function cellsOf(pieces: { PiecePlacement }): { Cell }
	local cells = {}
	for _, piece in pieces do
		for _, cell in piece.cells do
			table.insert(cells, cell)
		end
	end
	return cells
end

local ArgPatterns = {}

ArgPatterns.SIZE = SIZE
ArgPatterns.PROMISE = piecesOf(PROMISE_ROWS)
ArgPatterns.FORGOTTEN = piecesOf(PROMISE_ROWS, FLOOR)
ArgPatterns.PROMISE_CELLS = cellsOf(ArgPatterns.PROMISE)
ArgPatterns.FORGOTTEN_CELLS = cellsOf(ArgPatterns.FORGOTTEN)

-- The piece The Forgotten is missing, and where it goes: the top-left cell of its box, as GameSession.place takes it.
ArgPatterns.FLOOR = (function(): { id: string, x: number, y: number, cells: { Cell } }
	for _, piece in ArgPatterns.PROMISE do
		if piece.id == PIECE_OF[FLOOR] then
			local x, y = math.huge, math.huge
			for _, cell in piece.cells do
				x, y = math.min(x, cell.x), math.min(y, cell.y)
			end
			return { id = piece.id, x = x, y = y, cells = piece.cells }
		end
	end
	error("The Promise has no floor")
end)()

-- The picture as 64 hex colours, row by row (index y * SIZE + x + 1); "" where nothing is drawn.
ArgPatterns.PICTURE = (function(): { string }
	local colors = table.create(SIZE * SIZE, "")
	for y, row in PICTURE_ROWS do
		for x = 1, #row do
			colors[(y - 1) * SIZE + x] = (PICTURE_COLORS :: any)[string.sub(row, x, x)] or ""
		end
	end
	return colors
end)()

-- Whether every cell of The Promise is filled on a board of 64 cells (index y * SIZE + x + 1, 0 = empty). Other cells
-- don't matter: Block Rain takes wrong pieces off the board.
function ArgPatterns.isPromiseComplete(cells: { number }): boolean
	for _, cell in ArgPatterns.PROMISE_CELLS do
		if (cells[cell.y * SIZE + cell.x + 1] or 0) == 0 then
			return false
		end
	end
	return true
end

return table.freeze(ArgPatterns)
