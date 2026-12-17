--!strict
-- Draws the grid. render() only touches cells whose value changed since the last call.
-- While a piece is dragged, showPreview() draws a ghost where it would land and paints the lines it would
-- complete in its color; the ghost glides from cell to cell and the lines light up as they come in.
-- playMoveEffects() animates a placement; call it before rendering the new board.
-- setNoMoves() darkens the board with "No moves left" when the run ends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Board = require(ReplicatedStorage.Shared.Board)
local Config = require(ReplicatedStorage.Shared.Config)
local GameSession = require(ReplicatedStorage.Shared.GameSession)
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Block = require("./Block")
local Theme = require("./Theme")
local create = require("./Create")

type Piece = Pieces.Piece

local SIZE = Config.GRID_SIZE
local MAX_PIECE_CELLS = 9
local PLACE_START_SCALE = 0.72 -- a placed cell grows from this
local LINE_START_SCALE = 0.86 -- a line lighting up grows from this
local PUNCH_SCALE = 1.02 -- how far the board swells on a big clear
local ACCENT_THICKNESS = 5 -- the outline of a piece that was just placed by the partner
local PAPER_GRID = 856 / 1024 -- the grid's share of a board paper image (board-river-sketchbook-manifest.json)

local BoardView = {}
BoardView.__index = BoardView

export type BoardView = typeof(setmetatable(
	{} :: {
		frame: Frame,
		grid: Frame, -- the area the cells cover; drag and drop maps screen positions through it
		blocks: { Frame }, -- one per cell, indexed like Board cells
		scales: { UIScale },
		shown: { number }, -- cell values currently drawn
		ghosts: { Frame },
		ghostBlocks: { Frame },
		ghostGroup: Frame, -- holds the ghosts; moving it moves the whole ghost in one tween
		ghostTween: Tween?,
		ghostShown: boolean,
		aimGroup: Frame, -- the partner's shadow: holds its cells, moving it moves the whole shadow
		aimCells: { Frame },
		aimTween: Tween?,
		aimShown: boolean,
		effects: Frame,
		highlighted: { number }, -- cells the preview painted, to restore later
		punch: UIScale,
		noMoves: Frame,
		noMovesLabel: TextLabel,
		echo: CanvasGroup, -- the Echo's faded blocks (PHASE10): pictures only, never cells of the board
		echoToken: number,
		hint: Frame, -- a dashed outline where a piece goes (the match against ■■■)
	},
	BoardView
))

-- A transparent frame covering one grid cell, holding a block with the board's inset and corners.
local function cellWithBlock(name: string, x: number, y: number, blockProps: { [string]: any }): (Frame, Frame)
	local inset = Theme.Spacing.CellInset
	local props: { [string]: any } = {
		Name = "Block",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1 - inset, 1 - inset),
		BorderSizePixel = 0,
	}
	for key, value in blockProps do
		props[key] = value
	end
	local block = create("Frame", props, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
	Block.decorate(block)
	local cell = create("Frame", {
		Name = name,
		Position = UDim2.fromScale(x / SIZE, y / SIZE),
		Size = UDim2.fromScale(1 / SIZE, 1 / SIZE),
		BackgroundTransparency = 1,
	}, { block })
	return cell, block
end

local DASHES = 3 -- per side of a ghost cell
local DASH_THICKNESS = 2

-- A cell drawn as a ghost (MOCKUP_CH05 A4, A5): a see-through fill and a dashed edge.
local function ghostCell(x: number, y: number, fill: Color3, fillTransparency: number, edge: Color3): Frame
	local inset = Theme.Spacing.CellInset
	local dashes: { Instance } = { create("UICorner", { CornerRadius = Theme.Radius.Cell }) }
	local long = 0.6 / DASHES
	for i = 0, DASHES - 1 do
		local at = (i + 0.2) / DASHES
		for _, side in
			{
				{ Vector2.zero, UDim2.fromScale(at, 0), UDim2.new(long, 0, 0, DASH_THICKNESS) },
				{ Vector2.new(0, 1), UDim2.fromScale(at, 1), UDim2.new(long, 0, 0, DASH_THICKNESS) },
				{ Vector2.zero, UDim2.fromScale(0, at), UDim2.new(0, DASH_THICKNESS, long, 0) },
				{ Vector2.new(1, 0), UDim2.fromScale(1, at), UDim2.new(0, DASH_THICKNESS, long, 0) },
			}
		do
			table.insert(
				dashes,
				create("Frame", {
					AnchorPoint = side[1],
					Position = side[2],
					Size = side[3],
					BackgroundColor3 = edge,
					BorderSizePixel = 0,
				})
			)
		end
	end
	return create("Frame", {
		Name = "Ghost",
		Position = UDim2.fromScale(x / SIZE, y / SIZE),
		Size = UDim2.fromScale(1 / SIZE, 1 / SIZE),
		BackgroundTransparency = 1,
	}, {
		create("Frame", {
			Name = "Fill",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 - inset, 1 - inset),
			BackgroundColor3 = fill,
			BackgroundTransparency = fillTransparency,
			BorderSizePixel = 0,
		}, dashes),
	})
end

local function layer(name: string, zIndex: number): Frame
	return create("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
	})
end

function BoardView.new(parent: GuiObject): BoardView
	local padding = Theme.Spacing.BoardPadding
	local grid = layer("Grid", 1)
	local aimLayer = layer("PartnerAim", 2) -- drawn before the ghosts: the player's own ghost stays on top
	local ghostLayer = layer("Ghosts", 2)
	local effects = layer("Effects", 3)
	local echo = create("CanvasGroup", {
		Name = "Echo",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 2,
	})
	local hint = layer("Hint", 2)

	local blocks, scales = table.create(SIZE * SIZE), table.create(SIZE * SIZE)
	for y = 0, SIZE - 1 do
		for x = 0, SIZE - 1 do
			local cell, block = cellWithBlock(`Cell_{x}_{y}`, x, y, { BackgroundColor3 = Theme.Colors.CellEmpty })
			local scale = create("UIScale", { Parent = block }) -- place pops
			cell.Parent = grid
			blocks[Board.index(x, y)] = block
			scales[Board.index(x, y)] = scale
		end
	end

	local ghostGroup = create("Frame", {
		Name = "GhostGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = ghostLayer,
	})
	local ghosts, ghostBlocks = table.create(MAX_PIECE_CELLS), table.create(MAX_PIECE_CELLS)
	for i = 1, MAX_PIECE_CELLS do
		local ghost, block = cellWithBlock(`Ghost{i}`, 0, 0, {})
		Block.setTransparency(block, Theme.Transparency.Ghost)
		ghost.Visible = false
		ghost.Parent = ghostGroup
		ghosts[i], ghostBlocks[i] = ghost, block
	end

	-- The Co-op partner's shadow: the cells of the piece they hold, outlined in their color, where it would land.
	local aimGroup = create("Frame", {
		Name = "AimGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = aimLayer,
	})
	local aimCells: { Frame } = table.create(MAX_PIECE_CELLS)
	for i = 1, MAX_PIECE_CELLS do
		local cell, block = cellWithBlock(`Aim{i}`, 0, 0, {
			BackgroundColor3 = Theme.Colors.Title,
			BackgroundTransparency = Theme.Transparency.PartnerAim,
		})
		local edge = block:FindFirstChild("Edge") :: UIStroke
		edge.Color = Theme.Colors.Title
		edge.Thickness = 3
		edge.Enabled = true
		cell.Visible = false
		cell.Parent = aimGroup
		aimCells[i] = cell
	end

	local noMovesLabel = create("TextLabel", {
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.14),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Title,
		TextScaled = true,
		TextColor3 = Theme.Colors.Text,
		Text = "No moves left",
	}, {
		create("UITextSizeConstraint", { MinTextSize = Theme.TextSize.GainMin, MaxTextSize = Theme.TextSize.GainMax }),
	})
	local noMoves = create("Frame", {
		Name = "NoMoves",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Overlay,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
		Visible = false,
	}, { create("UICorner", { CornerRadius = Theme.Radius.Board }), noMovesLabel })

	local punch = create("UIScale", { Name = "Punch" })
	local frame = create("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5), -- the punch swells it from the middle
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Board,
		BorderSizePixel = 0,
	}, {
		punch,
		create("UICorner", { CornerRadius = Theme.Radius.Board }),
		create("UIStroke", { Color = Theme.Colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UIPadding", {
			PaddingTop = padding,
			PaddingBottom = padding,
			PaddingLeft = padding,
			PaddingRight = padding,
		}),
		grid,
		aimLayer,
		ghostLayer,
		echo,
		hint,
		effects,
		noMoves,
	})
	frame.Parent = parent

	return setmetatable({
		frame = frame,
		grid = grid,
		blocks = blocks,
		scales = scales,
		shown = table.create(SIZE * SIZE, 0),
		ghosts = ghosts,
		ghostBlocks = ghostBlocks,
		ghostGroup = ghostGroup,
		ghostTween = nil,
		ghostShown = false,
		aimGroup = aimGroup,
		aimCells = aimCells,
		aimTween = nil,
		aimShown = false,
		effects = effects,
		highlighted = {},
		punch = punch,
		noMoves = noMoves,
		noMovesLabel = noMovesLabel,
		echo = echo,
		echoToken = 0,
		hint = hint,
	}, BoardView)
end

-- The whole board swells into place: a new board has arrived (the next tutorial lesson).
function BoardView.popIn(self: BoardView)
	if GuiService.ReducedMotionEnabled then -- the player's Reduce Motion setting
		return
	end
	local info = TweenInfo.new(Theme.Motion.Panel, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	self.punch.Scale = 0.9
	TweenService:Create(self.punch, info, { Scale = 1 }):Play()
end

function BoardView.render(self: BoardView, board: Board.Board)
	for index, value in board.cells do
		if self.shown[index] ~= value then
			Block.paint(self.blocks[index], value)
			self.shown[index] = value
		end
	end
end

-- Ghost of `piece` at cell (x, y) plus the rows and columns it would complete, painted in its color.
function BoardView.showPreview(self: BoardView, board: Board.Board, piece: Piece, x: number, y: number)
	local wasShown = self.ghostShown
	local lit: { [number]: boolean } = {}
	for _, index in self.highlighted do
		lit[index] = true
	end
	self:clearPreview()
	for i, cell in piece.cells do
		local ghost = self.ghosts[i]
		ghost.Position = UDim2.fromScale(cell.x / SIZE, cell.y / SIZE)
		Block.paint(self.ghostBlocks[i], piece.color)
		ghost.Visible = true
	end
	-- A ghost already on the board glides to the new cell; a new one starts where it belongs.
	local target = UDim2.fromScale(x / SIZE, y / SIZE)
	if wasShown then
		local glide = TweenInfo.new(Theme.Motion.GhostGlide, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local tween = TweenService:Create(self.ghostGroup, glide, { Position = target })
		self.ghostTween = tween
		tween:Play()
	else
		self.ghostGroup.Position = target
	end
	self.ghostShown = true

	local lines = Board.previewLines(board, piece, x, y)
	local popInfo = TweenInfo.new(Theme.Motion.LinePop, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local function paint(index: number)
		Block.paint(self.blocks[index], piece.color)
		table.insert(self.highlighted, index)
		if not lit[index] then -- only the cells that have just joined a line
			lit[index] = true
			local scale = self.scales[index]
			scale.Scale = LINE_START_SCALE
			TweenService:Create(scale, popInfo, { Scale = 1 }):Play()
		end
	end
	for _, row in lines.rows do
		for col = 0, SIZE - 1 do
			paint(Board.index(col, row))
		end
	end
	for _, col in lines.cols do
		for row = 0, SIZE - 1 do
			paint(Board.index(col, row))
		end
	end
end

function BoardView.clearPreview(self: BoardView)
	for _, ghost in self.ghosts do
		ghost.Visible = false
	end
	if self.ghostTween then
		self.ghostTween:Cancel()
		self.ghostTween = nil
	end
	self.ghostShown = false
	for _, index in self.highlighted do
		Block.paint(self.blocks[index], self.shown[index])
	end
	table.clear(self.highlighted)
end

-- Shows where the Co-op partner is holding `piece` over the board: its cells outlined in their color at (x, y), the
-- piece's top left. Calling it again moves the shadow.
function BoardView.showPartnerAim(self: BoardView, piece: Piece, x: number, y: number)
	for i, cell in self.aimCells do
		local source = piece.cells[i]
		cell.Visible = source ~= nil
		if source then
			cell.Position = UDim2.fromScale(source.x / SIZE, source.y / SIZE)
		end
	end
	if self.aimTween then
		self.aimTween:Cancel()
		self.aimTween = nil
	end
	local target = UDim2.fromScale(x / SIZE, y / SIZE)
	if self.aimShown then
		local glide = TweenInfo.new(Theme.Motion.GhostGlide, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local tween = TweenService:Create(self.aimGroup, glide, { Position = target })
		self.aimTween = tween
		tween:Play()
	else
		self.aimGroup.Position = target
	end
	self.aimShown = true
end

function BoardView.clearPartnerAim(self: BoardView)
	for _, cell in self.aimCells do
		cell.Visible = false
	end
	if self.aimTween then
		self.aimTween:Cancel()
		self.aimTween = nil
	end
	self.aimShown = false
end

-- Cleared cells go in a wave spreading out from where the piece landed: each one brightens, swells a little and
-- shrinks away. The placed piece's surviving cells pop in one after the other, and a clear of two lines or more
-- swells the whole board for a moment. Call before render(), while the board still shows the cells that are about
-- to clear.
function BoardView.playMoveEffects(self: BoardView, result: GameSession.PlaceResult)
	local cleared: { [number]: boolean } = {}
	for _, row in result.clearedRows do
		for col = 0, SIZE - 1 do
			cleared[Board.index(col, row)] = true
		end
	end
	for _, col in result.clearedCols do
		for row = 0, SIZE - 1 do
			cleared[Board.index(col, row)] = true
		end
	end

	local centerX = result.x + (result.piece.width - 1) / 2
	local centerY = result.y + (result.piece.height - 1) / 2
	for index in cleared do
		-- Cells of the piece just placed aren't drawn yet, so they take the piece's color.
		local value = self.shown[index]
		local x, y = (index - 1) % SIZE, (index - 1) // SIZE
		local cell, block = cellWithBlock("Clearing", x, y, {})
		Block.paint(block, if value ~= 0 then value else result.piece.color)
		local scale = create("UIScale", { Parent = block })
		cell.Parent = self.effects

		local delay = math.max(math.abs(x - centerX), math.abs(y - centerY)) * Theme.Motion.ClearStep
		local shrinkInfo =
			TweenInfo.new(Theme.Motion.Clear, Enum.EasingStyle.Back, Enum.EasingDirection.In, 0, false, delay)
		local fadeInfo =
			TweenInfo.new(Theme.Motion.Clear, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, delay)
		Block.flash(block, fadeInfo)
		local shrink = TweenService:Create(scale, shrinkInfo, { Scale = 0 })
		shrink.Completed:Once(function()
			cell:Destroy()
		end)
		shrink:Play()
	end

	for order, cell in result.piece.cells do
		local index = Board.index(result.x + cell.x, result.y + cell.y)
		if not cleared[index] then
			local scale = self.scales[index]
			scale.Scale = PLACE_START_SCALE
			local delay = (order - 1) * Theme.Motion.PlaceStep
			local popInfo =
				TweenInfo.new(Theme.Motion.PlacePop, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay)
			TweenService:Create(scale, popInfo, { Scale = 1 }):Play()
		end
	end

	if #result.clearedRows + #result.clearedCols >= 2 and not GuiService.ReducedMotionEnabled then
		self.punch.Scale = PUNCH_SCALE
		local settle = TweenInfo.new(Theme.Motion.Punch, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(self.punch, settle, { Scale = 1 }):Play()
	end
end

-- Outlines the cells of the piece just placed in `color` for a moment, so the player can tell who placed it (the
-- partner's pieces in Co-op). Call after render(), when the board shows the piece; cells that were cleared are gone.
function BoardView.accent(self: BoardView, result: GameSession.PlaceResult, color: Color3)
	for _, cell in result.piece.cells do
		local index = Board.index(result.x + cell.x, result.y + cell.y)
		local value = self.shown[index]
		if value ~= 0 and value ~= nil then
			local info = TweenInfo.new(Theme.Motion.Accent, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			Block.accent(self.blocks[index], color, ACCENT_THICKNESS, info)
		end
	end
end

-- Darkens the board with "No moves left" (fading in), or removes that.
-- A ghost of a piece of colour `color` over `cells` ({ x, y } board cells): a see-through pastel fill with a dashed
-- edge of the same colour (MOCKUP_CH05 A5); fades in, stays `seconds`, fades out. Only a picture: the board's cells
-- don't change. A new one replaces the one showing; clearEcho() takes it away at once.
function BoardView.flashEcho(self: BoardView, cells: { { x: number, y: number } }, color: number, seconds: number)
	self:clearEcho()
	local token = self.echoToken
	local tone = Theme.Colors.Pieces[color] or Theme.Colors.Pieces[1]
	for _, cell in cells do
		ghostCell(cell.x, cell.y, tone, Theme.Transparency.EchoGhost, tone).Parent = self.echo
	end
	local fade = TweenInfo.new(0.9, Enum.EasingStyle.Sine)
	TweenService:Create(self.echo, fade, { GroupTransparency = 0 }):Play()
	task.delay(0.9 + seconds, function()
		if self.echoToken == token then
			TweenService:Create(self.echo, fade, { GroupTransparency = 1 }):Play()
		end
	end)
end

-- Adds faded blocks that stay (the Third Player places them one piece at a time) until fadeEcho or clearEcho.
function BoardView.addEcho(self: BoardView, cells: { { x: number, y: number } }, color: number)
	for _, cell in cells do
		local frame, block = cellWithBlock("Echo", cell.x, cell.y, {})
		Block.paint(block, color)
		frame.Parent = self.echo
	end
	local fade = TweenInfo.new(0.9, Enum.EasingStyle.Sine)
	TweenService:Create(self.echo, fade, { GroupTransparency = Theme.Transparency.Echo }):Play()
end

-- Fades the Echo's blocks out, then takes them away.
function BoardView.fadeEcho(self: BoardView)
	self.echoToken += 1
	local token = self.echoToken
	local fade = TweenService:Create(self.echo, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
	fade.Completed:Once(function()
		if self.echoToken == token then
			self.echo:ClearAllChildren()
		end
	end)
	fade:Play()
end

-- A dashed sky-blue outline over `cells` where a piece goes, until setHint(nil).
function BoardView.setHint(self: BoardView, cells: { { x: number, y: number } }?)
	self.hint:ClearAllChildren()
	for _, cell in cells or {} do
		ghostCell(cell.x, cell.y, Theme.Colors.HintFill, Theme.Transparency.Hint, Theme.Colors.HintEdge).Parent =
			self.hint
	end
end

function BoardView.clearEcho(self: BoardView)
	self.echoToken += 1
	self.echo.GroupTransparency = 1
	self.echo:ClearAllChildren()
end

function BoardView.setNoMoves(self: BoardView, visible: boolean)
	local frame, label = self.noMoves, self.noMovesLabel
	if not visible then
		frame.Visible = false
		return
	end
	if frame.Visible then
		return
	end
	frame.BackgroundTransparency = 1
	label.TextTransparency = 1
	frame.Visible = true
	local info = TweenInfo.new(Theme.Motion.NoMovesFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(frame, info, { BackgroundTransparency = Theme.Transparency.NoMoves }):Play()
	TweenService:Create(label, info, { TextTransparency = 0 }):Play()
end

-- Board theme paper (River's Sketchbook): `image` behind see-through cells, in place of the board's fill and outline.
-- The image's 8×8 grid spans GRID_RECT of its width, so it is sized to put that grid on the cells. "" is the default.
function BoardView.setPaper(self: BoardView, image: string)
	local paper = self.frame:FindFirstChild("Paper") :: ImageLabel?
	if (if paper then paper.Image else "") == image then
		return
	end
	if paper then
		paper:Destroy()
	end
	if image ~= "" then
		create("ImageLabel", {
			Name = "Paper",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 / PAPER_GRID, 1 / PAPER_GRID), -- of the padded area, which is the grid
			BackgroundTransparency = 1,
			Image = image,
			ZIndex = 0,
			Parent = self.frame,
		})
	end
	self.frame.BackgroundTransparency = if image ~= "" then 1 else 0
	(self.frame:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = image == ""
	for _, block in self.blocks do
		block:SetAttribute("Paper", if image ~= "" then true else nil)
		Block.paint(block, block:GetAttribute("Color") :: number? or 0, block:GetAttribute("Skin") :: string?)
	end
end

function BoardView.destroy(self: BoardView)
	self.frame:Destroy()
end

BoardView.ghostCell = ghostCell -- Block Rain draws the house's outline with it

return BoardView
