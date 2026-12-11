--!strict
-- Block Rain, the last game (ARG_LORE 7.1 to 7.3): pieces rain down across the screen; the player catches one and
-- drops it on the board until the house is whole. A piece dropped where it doesn't belong: "Not there, silly.", then
-- a pointer drags it to a spot it fits, or off the board. Slow lets the rain crawl. Then the board turns into the
-- picture and the last words play. Placeholder look until Block Rain's mockup (PHASE10 "Cần mockup UI").
--
-- Mouse and touch: press a falling piece, drag it onto the board. Keys and gamepad: Tab / R1 picks the next falling
-- piece, Enter / A takes it, arrows / D-pad / stick move it on the board, Enter / A drops it, Esc / B lets it go;
-- Shift / X (or the Slow button) slows the rain. All words come from the server through the controller.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local Block = require("./Block")
local BlockRain = require("../Util/BlockRain")
local Clay = require("./Clay")
local PieceView = require("./PieceView")
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local Theme = require("./Theme")
local create = require("./Create")

local SIZE = 8
local FALL_SPEED = { 70, 130 } -- pixels a second, at full speed
local SLOW = 0.2 -- the rain's speed while slowed
local SPAWN_SECONDS = 0.8 -- between two pieces, at full speed
local MAX_FALLING = 14
local DRAG_SECONDS = 0.9 -- the pointer taking a wrong piece where it goes
local INVITE_SECONDS = 10 -- the invitation accepts itself
local STILL_SECONDS = 2.5 -- the finished board stands still before the ending
local PICTURE_STEP = 0.035 -- between two cells of the picture
local BACK_AFTER = 4 -- the last line shows this long before Back
local STICK_STEP_SECONDS = 0.18
local TOUCH_LIFT_CELLS = 1.2

export type Say = (text: string) -> number -- shows a line, returns how long it stays
export type Start = {
	house: { BlockRain.Placement },
	noiseShare: number,
	hintSeconds: number,
	hints: { string },
	wrong: string,
}
export type Ending = { first: string, lines: { string }, last: string, picture: { string } }

type Falling = { id: string, shape: Pieces.Piece, button: TextButton, x: number, y: number, speed: number }

local BlockRainView = {}
BlockRainView.__index = BlockRainView

export type BlockRainView = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		wash: Frame,
		board: Frame,
		cells: { Frame },
		layer: Frame,
		slowButton: Frame,
		cursor: ImageLabel,
		inviteCard: Frame,
		inviteText: TextLabel,
		lastPanel: Frame,
		lastText: TextLabel,
		backButton: Frame,
		say: Say,
		onComplete: () -> (),
		onDone: () -> (),
		rain: BlockRain.Rain?,
		data: Start?,
		falling: { Falling },
		held: Falling?,
		heldBy: "mouse" | "touch" | "keys", -- what holds the piece in hand
		target: Falling?, -- the piece Tab / R1 picked
		gx: number, -- where a piece held by keys or a gamepad sits on the board
		gy: number,
		slow: boolean,
		busy: boolean, -- the pointer is dragging a wrong piece
		spawnIn: number,
		lastProgress: number,
		hint: number,
		stick: Vector3,
		stickAt: number,
		phase: "closed" | "invite" | "rain" | "still" | "ending",
		token: number,
		connections: { RBXScriptConnection },
	},
	BlockRainView
))

local function face(parent: Instance, index: number): Frame
	local block = create("Frame", {
		Name = "Block",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1 - Theme.Spacing.CellInset, 1 - Theme.Spacing.CellInset),
		BorderSizePixel = 0,
	}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
	Block.decorate(block)
	Block.paint(block, 0)
	create("Frame", {
		Name = tostring(index),
		Position = UDim2.fromScale(((index - 1) % SIZE) / SIZE, math.floor((index - 1) / SIZE) / SIZE),
		Size = UDim2.fromScale(1 / SIZE, 1 / SIZE),
		BackgroundTransparency = 1,
		Parent = parent,
	}, { block })
	return block
end

local function label(name: string, size: number, color: Color3): TextLabel
	return create("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Body,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		Text = "",
	})
end

function BlockRainView.new(playerGui: PlayerGui, say: Say, onComplete: () -> (), onDone: () -> ()): BlockRainView
	local colors = Theme.Colors
	local sky = Clay.sky("Sky", true)
	local wash = create("Frame", {
		Name = "Wash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.Faded,
		BackgroundTransparency = Theme.Transparency.Faded,
		BorderSizePixel = 0,
	})
	local board = create("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.62),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }),
		create("UICorner", { CornerRadius = Theme.Radius.Board }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
	})
	local grid = create("Frame", {
		Name = "Grid",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
		Parent = board,
	})
	local cells = {}
	for index = 1, SIZE * SIZE do
		cells[index] = face(grid, index)
	end
	local layer = create("Frame", { Name = "Rain", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local slowButton = Clay.button({
		name = "Slow",
		text = "Slow",
		style = "secondary",
		size = UDim2.fromOffset(120, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip),
		textSize = Theme.TextSize.Label,
	})
	slowButton.AnchorPoint = Vector2.new(1, 1)
	slowButton.Position = UDim2.new(1, -16, 1, -16)
	local cursor = create("ImageLabel", {
		Name = "Cursor",
		Size = UDim2.fromOffset(56, 56),
		BackgroundTransparency = 1,
		Image = Theme.Images.Hand,
		ImageColor3 = colors.Hand,
		ImageTransparency = 0.25,
		Visible = false,
		ZIndex = 5,
	})

	local inviteText = label("Text", Theme.TextSize.Label, colors.Text)
	inviteText.Size = UDim2.new(1, 0, 0, 60)
	local accept = Clay.button({
		name = "Play",
		text = "Play",
		style = "primary",
		size = UDim2.fromOffset(160, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip),
		textSize = Theme.TextSize.Button,
	})
	accept.LayoutOrder = 2
	local inviteCard = create("Frame", {
		Name = "Invite",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 150),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 14),
			PaddingBottom = UDim.new(0, 14),
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 14),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
		inviteText,
		accept,
	})

	local lastText = label("Text", Theme.TextSize.Title * 0.75, Color3.new(1, 1, 1))
	lastText.AnchorPoint = Vector2.new(0.5, 0.5)
	lastText.Position = UDim2.fromScale(0.5, 0.45)
	lastText.Size = UDim2.new(0.8, 0, 0, 120)
	lastText.FontFace = Theme.Fonts.Title
	lastText.TextTransparency = 1
	local backButton = Clay.button({
		name = "Back",
		text = "Back",
		style = "secondary",
		size = UDim2.fromOffset(140, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip),
		textSize = Theme.TextSize.Label,
	})
	backButton.AnchorPoint = Vector2.new(0.5, 0)
	backButton.Position = UDim2.fromScale(0.5, 0.7)
	backButton.Visible = false
	local lastPanel = create("Frame", {
		Name = "Last",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 8,
	}, { lastText, backButton })

	local gui = create("ScreenGui", {
		Name = "BlockRain",
		DisplayOrder = 15, -- over the game and the menu, under The Echo's lines
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, { sky, wash, board, layer, slowButton, cursor, inviteCard, lastPanel })

	local self = setmetatable({
		gui = gui,
		wash = wash,
		board = grid,
		cells = cells,
		layer = layer,
		slowButton = slowButton,
		cursor = cursor,
		inviteCard = inviteCard,
		inviteText = inviteText,
		lastPanel = lastPanel,
		lastText = lastText,
		backButton = backButton,
		say = say,
		onComplete = onComplete,
		onDone = onDone,
		rain = nil,
		data = nil,
		falling = {},
		held = nil,
		heldBy = "keys",
		target = nil,
		gx = 2,
		gy = 2,
		slow = false,
		busy = false,
		spawnIn = 0,
		lastProgress = 0,
		hint = 1,
		stick = Vector3.zero,
		stickAt = 0,
		phase = "closed",
		token = 0,
		connections = {},
	}, BlockRainView)

	Clay.face(slowButton).Activated:Connect(function()
		self:setSlow(not self.slow)
	end)
	Clay.face(accept).Activated:Connect(function()
		self:acceptInvite()
	end)
	Clay.face(backButton).Activated:Connect(function()
		if self.backButton.Visible then
			self.onDone()
		end
	end)
	gui.Parent = playerGui
	return self
end

-- Board cell size and top-left, in the rain layer's pixels.
function BlockRainView.grid(self: BlockRainView): (number, Vector2)
	return self.board.AbsoluteSize.X / SIZE, self.board.AbsolutePosition - self.layer.AbsolutePosition
end

function BlockRainView.setSlow(self: BlockRainView, on: boolean)
	self.slow = on
	Clay.setStyle(self.slowButton, if on then "primary" else "secondary")
end

local function paintCell(self: BlockRainView, index: number, color: number)
	Block.paint(self.cells[index], color)
end

function BlockRainView.removeFalling(self: BlockRainView, drop: Falling)
	local at = table.find(self.falling, drop)
	if at then
		table.remove(self.falling, at)
	end
	if self.target == drop then
		self.target = nil
	end
	drop.button:Destroy()
end

function BlockRainView.spawn(self: BlockRainView)
	local rain = self.rain
	if not rain or #self.falling >= MAX_FALLING then
		return
	end
	local id = BlockRain.nextId(rain, Pieces.BY_ID :: any, math.random)
	local shape = Pieces.BY_ID[id]
	local cell = self:grid()
	local width = self.layer.AbsoluteSize.X
	local button = create("TextButton", {
		Name = id,
		Size = UDim2.fromOffset(shape.width * cell, shape.height * cell),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Parent = self.layer,
	})
	local piece = PieceView.build(shape)
	piece.Size = UDim2.fromScale(1, 1)
	piece.Parent = button
	local drop: Falling = {
		id = id,
		shape = shape,
		button = button,
		x = math.random() * math.max(width - shape.width * cell, 1),
		y = -shape.height * cell,
		speed = FALL_SPEED[1] + math.random() * (FALL_SPEED[2] - FALL_SPEED[1]),
	}
	button.Position = UDim2.fromOffset(drop.x, drop.y)
	-- Touch: the finger is followed by its own InputObject. Mouse: on press, then the pointer and the button are read
	-- each frame (see update), which also covers a release outside the window.
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and not self.held and not self.busy then
			self:hold(drop, "touch")
			self:follow(input.Position.X, input.Position.Y)
		end
	end)
	button.MouseButton1Down:Connect(function()
		if UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch and not self.held and not self.busy then
			self:hold(drop, "mouse")
		end
	end)
	table.insert(self.falling, drop)
end

function BlockRainView.hold(self: BlockRainView, drop: Falling, by: "mouse" | "touch" | "keys")
	self.held, self.heldBy = drop, by
	drop.button.ZIndex = 4
	Audio.play("pick")
end

-- The held piece follows a pointer at (x, y), screen pixels like InputObject.Position.
function BlockRainView.follow(self: BlockRainView, x: number, y: number)
	local drop = self.held
	if not drop then
		return
	end
	local cell = self:grid()
	local origin = self.layer.AbsolutePosition
	local width, height = drop.shape.width * cell, drop.shape.height * cell
	local lift = if self.heldBy == "touch" then TOUCH_LIFT_CELLS * cell + height / 2 else 0
	drop.x, drop.y = x - origin.X - width / 2, y - origin.Y - height / 2 - lift
	drop.button.Position = UDim2.fromOffset(drop.x, drop.y)
end

-- Where the held piece would go: its top-left cell, and whether its middle is over the board.
function BlockRainView.spot(self: BlockRainView, drop: Falling): (number, number, boolean)
	local cell, corner = self:grid()
	local gx = math.round((drop.x - corner.X) / cell)
	local gy = math.round((drop.y - corner.Y) / cell)
	local mx, my = gx + drop.shape.width / 2, gy + drop.shape.height / 2
	return gx, gy, mx >= 0 and my >= 0 and mx <= SIZE and my <= SIZE
end

-- Lets go of the piece in hand where it is: on the board when its middle is over it, else back in the rain.
function BlockRainView.put(self: BlockRainView)
	local drop = self.held
	if drop then
		local gx, gy, over = self:spot(drop)
		if over then
			self:release(gx, gy)
		else
			self:letGo()
		end
	end
end

-- Puts the held piece back in the rain where it is.
function BlockRainView.letGo(self: BlockRainView)
	local drop = self.held
	self.held = nil
	if drop then
		drop.button.ZIndex = 1
	end
end

local function boardPosition(self: BlockRainView, gx: number, gy: number): UDim2
	local cell, corner = self:grid()
	return UDim2.fromOffset(corner.X + gx * cell, corner.Y + gy * cell)
end

local function fillCells(self: BlockRainView, shape: Pieces.Piece, gx: number, gy: number)
	for _, c in shape.cells do
		paintCell(self, (gy + c.y) * SIZE + gx + c.x + 1, shape.color)
	end
end

-- Drops the held piece on the board at (gx, gy).
function BlockRainView.release(self: BlockRainView, gx: number, gy: number)
	local drop, rain, data = self.held, self.rain, self.data
	if not drop or not rain or not data then
		return
	end
	self.held = nil
	local at = table.find(self.falling, drop)
	if at then
		table.remove(self.falling, at)
	end
	if self.target == drop then
		self.target = nil
	end
	local result = BlockRain.drop(rain, drop.shape :: any, gx, gy)
	drop.button.Position = boardPosition(self, gx, gy)
	if result.kind == "placed" then
		Audio.play("place")
		drop.button:Destroy()
		fillCells(self, drop.shape, gx, gy)
		self:progressed()
		return
	end
	-- Not there: the pointer takes it where it goes, as the other player once did.
	self.busy = true
	self.say(data.wrong)
	Audio.play("invalid")
	local token = self.token
	local cell = self:grid()
	local start = drop.button.Position
	local goal = if result.kind == "moved"
		then boardPosition(self, result.x, result.y)
		else UDim2.fromOffset(self.layer.AbsoluteSize.X + 40, start.Y.Offset)
	task.delay(0.5, function()
		if self.token ~= token then
			return
		end
		local cursor = self.cursor
		local offset = UDim2.fromOffset(cell * 0.4, cell * 0.4)
		cursor.Position = start + offset
		cursor.Visible = true
		local info = TweenInfo.new(DRAG_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		TweenService:Create(cursor, info, { Position = goal + offset }):Play()
		local move = TweenService:Create(drop.button, info, { Position = goal })
		move:Play()
		move.Completed:Wait()
		cursor.Visible = false
		drop.button:Destroy()
		if self.token ~= token then
			return
		end
		self.busy = false
		if result.kind == "moved" then
			Audio.play("place")
			fillCells(self, drop.shape, result.x, result.y)
			self:progressed()
		end
	end)
end

function BlockRainView.progressed(self: BlockRainView)
	self.lastProgress = os.clock()
	local rain = self.rain
	if not rain or not BlockRain.isComplete(rain) then
		return
	end
	-- The house is whole: the rain stops, the music goes, the board stands still.
	self.phase = "still"
	self:letGo()
	for _, drop in table.clone(self.falling) do
		self:removeFalling(drop)
	end
	self.slowButton.Visible = false
	Audio.setHushed(true)
	local token = self.token
	task.delay(STILL_SECONDS, function()
		if self.token == token then
			self.onComplete()
		end
	end)
end

-- Keys and gamepad: the next falling piece, left to right.
function BlockRainView.nextTarget(self: BlockRainView)
	local list = table.clone(self.falling)
	table.sort(list, function(a, b)
		return a.x < b.x
	end)
	if #list == 0 then
		self.target = nil
		return
	end
	local at = if self.target then table.find(list, self.target) else nil
	self.target = list[(at or 0) % #list + 1]
end

function BlockRainView.showHeldAt(self: BlockRainView)
	local drop = self.held
	if drop then
		self.gx = math.clamp(self.gx, 0, SIZE - drop.shape.width)
		self.gy = math.clamp(self.gy, 0, SIZE - drop.shape.height)
		local position = boardPosition(self, self.gx, self.gy)
		drop.x, drop.y = position.X.Offset, position.Y.Offset
		drop.button.Position = position
	end
end

function BlockRainView.step(self: BlockRainView, dx: number, dy: number)
	if self.held and self.heldBy == "keys" then
		self.gx += dx
		self.gy += dy
		self:showHeldAt()
	end
end

local KEY_STEP: { [Enum.KeyCode]: { number } } = {
	[Enum.KeyCode.Left] = { -1, 0 },
	[Enum.KeyCode.Right] = { 1, 0 },
	[Enum.KeyCode.Up] = { 0, -1 },
	[Enum.KeyCode.Down] = { 0, 1 },
	[Enum.KeyCode.DPadLeft] = { -1, 0 },
	[Enum.KeyCode.DPadRight] = { 1, 0 },
	[Enum.KeyCode.DPadUp] = { 0, -1 },
	[Enum.KeyCode.DPadDown] = { 0, 1 },
}
local TAKE = { [Enum.KeyCode.Return] = true, [Enum.KeyCode.KeypadEnter] = true, [Enum.KeyCode.ButtonA] = true }
local NEXT = { [Enum.KeyCode.Tab] = true, [Enum.KeyCode.ButtonR1] = true, [Enum.KeyCode.ButtonL1] = true }
local CANCEL = { [Enum.KeyCode.Escape] = true, [Enum.KeyCode.ButtonB] = true }
local SLOW_KEYS = { [Enum.KeyCode.LeftShift] = true, [Enum.KeyCode.ButtonX] = true }

function BlockRainView.onKey(self: BlockRainView, input: InputObject)
	local key = input.KeyCode
	if self.phase == "invite" and TAKE[key] then
		self:acceptInvite()
	elseif self.phase == "ending" and self.backButton.Visible and (TAKE[key] or CANCEL[key]) then
		self.onDone()
	elseif self.phase ~= "rain" or self.busy then
		return
	elseif SLOW_KEYS[key] then
		self:setSlow(not self.slow)
	elseif KEY_STEP[key] then
		self:step(KEY_STEP[key][1], KEY_STEP[key][2])
	elseif NEXT[key] and not self.held then
		self:nextTarget()
	elseif TAKE[key] then
		if self.held and self.heldBy == "keys" then
			self:release(self.gx, self.gy)
		elseif not self.held then
			if not self.target then
				self:nextTarget()
			end
			local drop = self.target
			if drop then
				self:hold(drop, "keys")
				self.gx, self.gy = 3, 3
				self:showHeldAt()
			end
		end
	elseif CANCEL[key] and self.held and self.heldBy == "keys" then
		self:letGo()
	end
end

function BlockRainView.update(self: BlockRainView, dt: number)
	if self.phase ~= "rain" then
		return
	end
	local scale = if self.slow then SLOW else 1
	self.spawnIn -= dt * scale
	if self.spawnIn <= 0 then
		self.spawnIn = SPAWN_SECONDS
		self:spawn()
	end
	if self.held and self.heldBy == "mouse" then
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			local pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			self:follow(pointer.X, pointer.Y)
		else
			self:put()
		end
	end
	local bottom = self.layer.AbsoluteSize.Y
	for _, drop in table.clone(self.falling) do
		if drop ~= self.held then
			drop.y += drop.speed * dt * scale
			drop.button.Position = UDim2.fromOffset(drop.x, drop.y)
			if drop.y > bottom then
				self:removeFalling(drop)
			end
		end
		local stroke = drop.button:FindFirstChild("Target")
		if drop == self.target and not stroke then
			create("UIStroke", {
				Name = "Target",
				Color = Theme.Colors.Reward,
				Thickness = 3,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = drop.button,
			})
		elseif drop ~= self.target and stroke then
			stroke:Destroy()
		end
	end
	local now = os.clock()
	if self.stick.Magnitude > 0.6 and now - self.stickAt >= STICK_STEP_SECONDS then
		self.stickAt = now
		local horizontal = math.abs(self.stick.X) > math.abs(self.stick.Y)
		self:step(if horizontal then math.sign(self.stick.X) else 0, if horizontal then 0 else -math.sign(self.stick.Y))
	end
	local data = self.data
	if data and now - self.lastProgress >= data.hintSeconds and self.hint <= #data.hints then
		self.say(data.hints[self.hint])
		self.hint += 1
		self.lastProgress = now
	end
end

function BlockRainView.open(self: BlockRainView)
	if self.phase ~= "closed" then
		return
	end
	self.token += 1
	self.gui.Enabled = true
	self.wash.BackgroundTransparency = Theme.Transparency.Faded
	self.inviteCard.Visible = false
	self.lastPanel.Visible = false
	self.lastPanel.BackgroundTransparency = 1
	self.lastText.TextTransparency = 1
	self.backButton.Visible = false
	self.slowButton.Visible = false
	self.cursor.Visible = false
	for index in self.cells do
		paintCell(self, index, 0)
		local paint = self.cells[index].Parent and self.cells[index].Parent:FindFirstChild("Paint")
		if paint then
			paint:Destroy()
		end
	end
	GuiService.SelectedObject = nil -- A and Enter belong to Block Rain
	table.insert(
		self.connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed or input.UserInputType == Enum.UserInputType.Gamepad1 then
				self:onKey(input)
			end
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.Thumbstick1 then
				self.stick = input.Position
			elseif self.held and self.heldBy == "touch" and input.UserInputType == Enum.UserInputType.Touch then
				self:follow(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if self.held and self.heldBy == "touch" and input.UserInputType == Enum.UserInputType.Touch then
				self:put()
			end
		end)
	)
	table.insert(
		self.connections,
		RunService.Heartbeat:Connect(function(dt: number)
			self:update(dt)
		end)
	)
end

-- The invitation: accept only, and it accepts itself after a while.
function BlockRainView.invite(self: BlockRainView, text: string, data: Start)
	self:open()
	self.data = data
	self.phase = "invite"
	self.inviteText.Text = text
	self.inviteCard.Visible = true
	Audio.play("invite")
	local token = self.token
	task.delay(INVITE_SECONDS, function()
		if self.token == token and self.phase == "invite" then
			self:acceptInvite()
		end
	end)
end

function BlockRainView.acceptInvite(self: BlockRainView)
	local data = self.data
	if self.phase ~= "invite" or not data then
		return
	end
	self.inviteCard.Visible = false
	self.rain = BlockRain.new(data.house, SIZE, data.noiseShare)
	self.falling, self.held, self.target, self.busy = {}, nil, nil, false
	self:setSlow(false)
	self.slowButton.Visible = true
	self.spawnIn, self.hint, self.lastProgress = 0, 1, os.clock()
	self.phase = "rain"
end

-- The ending: the colours come back, the board turns into the picture, the last words, then Back.
function BlockRainView.showEnding(self: BlockRainView, ending: Ending)
	if self.phase == "closed" then
		self:open()
		local data = self.data
		if data then -- opened by the Studio debug bridge: the house as it was finished
			for _, piece in data.house do
				local shape = Pieces.BY_ID[piece.id]
				for _, cell in piece.cells do
					paintCell(self, cell.y * SIZE + cell.x + 1, if shape then shape.color else 1)
				end
			end
		end
	end
	if self.phase == "ending" then
		return
	end
	self.phase = "ending"
	self.slowButton.Visible = false
	Audio.setHushed(true)
	local token = self.token
	local reduced = GuiService.ReducedMotionEnabled
	task.spawn(function()
		task.wait(self.say(ending.first))
		if self.token ~= token then
			return
		end
		local fade = TweenInfo.new(if reduced then 0 else 1.5)
		TweenService:Create(self.wash, fade, { BackgroundTransparency = 1 }):Play()
		for index, hex in ending.picture do
			local block = self.cells[index]
			if hex ~= "" and block and block.Parent then
				local paint = create("Frame", {
					Name = "Paint",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = block.Size,
					BackgroundColor3 = Color3.fromHex(hex),
					BackgroundTransparency = if reduced then 0 else 1,
					BorderSizePixel = 0,
					ZIndex = 2,
					Parent = block.Parent,
				}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
				if not reduced then
					TweenService:Create(paint, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
				end
				task.wait(PICTURE_STEP)
			end
		end
		for _, line in ending.lines do
			if self.token ~= token then
				return
			end
			task.wait(self.say(line) + 0.6)
		end
		task.wait(2) -- a silence
		if self.token ~= token then
			return
		end
		self.lastText.Text = ending.last
		self.lastPanel.Visible = true
		local slow = TweenInfo.new(if reduced then 0 else 2)
		TweenService:Create(self.lastPanel, slow, { BackgroundTransparency = 0 }):Play()
		TweenService:Create(self.lastText, slow, { TextTransparency = 0 }):Play()
		task.wait(BACK_AFTER)
		if self.token == token then
			self.backButton.Visible = true
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = Clay.face(self.backButton)
			end
		end
	end)
end

function BlockRainView.close(self: BlockRainView)
	if self.phase == "closed" then
		return
	end
	self.token += 1
	self.phase = "closed"
	for _, connection in self.connections do
		connection:Disconnect()
	end
	self.connections = {}
	for _, drop in table.clone(self.falling) do
		self:removeFalling(drop)
	end
	self.held, self.rain = nil, nil
	self.gui.Enabled = false
	Audio.setHushed(false)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
end

function BlockRainView.isOpen(self: BlockRainView): boolean
	return self.phase ~= "closed"
end

-- For the Studio debug bridge.
function BlockRainView.describe(self: BlockRainView): string
	local filled, target = 0, 0
	local rain = self.rain
	if rain then
		for _ in rain.filled do
			filled += 1
		end
		for _ in rain.target do
			target += 1
		end
	end
	return `phase={self.phase} falling={#self.falling} held={if self.held then self.held.id else "none"} slow={self.slow} filled={filled}/{target} hint={self.hint} busy={self.busy} back={self.backButton.Visible} last={self.lastText.Text}`
end

-- For the Studio debug bridge: as if the player caught a falling `id` (made now) and dropped it at (x, y).
function BlockRainView.debugDrop(self: BlockRainView, id: string, x: number, y: number): boolean
	if self.phase ~= "rain" or self.busy or not Pieces.BY_ID[id] then
		return false
	end
	self:spawn()
	local drop = self.falling[#self.falling]
	if not drop then
		return false
	end
	drop.id, drop.shape = id, Pieces.BY_ID[id]
	self:hold(drop, "keys")
	self:release(x, y)
	return true
end

return BlockRainView
