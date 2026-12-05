--!strict
-- Tutorial overlay: a small speech bubble just above the tray saying what to do (with the mascot where there is
-- room, and a progress bar in free play), its tail pointing at the piece to use; a Skip button in the top right corner
-- of the screen, apart from the instructions; the cells the hinted piece would fill, a dotted arrow from the tray
-- slot to them, and a hand that keeps sliding along it, or tapping where to press. The bubble is placed in the area
-- the controller gives (setPlacement); the hint's positions are recomputed on every pass.
local TweenService = game:GetService("TweenService")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local HAND_SIZE = 56
local HAND_TIP = Vector2.new(0.42, 0.1) -- where the fingertip is in the hand image
local PATH_DOTS = 16
local MAX_TARGET_CELLS = 5
local ARROW_LENGTH = 13
local SKIP_WIDTH, SKIP_HEIGHT, SKIP_MARGIN = 68, 44, 8
local BUBBLE_MAX_WIDTH = 300
local BUBBLE_MIN_HEIGHT, BUBBLE_MAX_HEIGHT = 46, 72
local WIDE_BUBBLE_MAX_WIDTH = 420 -- for a bubble that grows with its words (see `grows`)
local BUBBLE_PADDING = 16 -- above and below the words of a grown bubble, together
local ACTION_WIDTH, ACTION_HEIGHT = 112, 44 -- the minimum touch target
local MASCOT_MIN_WIDTH = 260 -- a narrower bubble (phones) gives the mascot's room to the text
local ROOMY_WIDTH, ROOMY_HEIGHT = 240, 56 -- smaller than either, the text is a size down
local TAIL_SIZE = 14 -- the side of the square turned a quarter-half to make the tail
local TAIL_DEPTH = 13 -- how far the tail reaches below the bubble
local TAIL_MARGIN = 28 -- the tail keeps this far from the bubble's ends
local BUBBLE_POP_SCALE = 0.85 -- a new message grows from this
local TAP_OFFSET = Vector2.new(14, 18) -- how far the hand draws back between taps

export type Rect = { x: number, y: number, width: number, height: number } -- screen pixels

export type Hint = {
	from: () -> Vector2, -- where the hand starts (the hinted tray slot, or the button to press), screen pixels
	to: (() -> Vector2)?, -- where it ends (the piece's place on the board); nil: tap at `from`
	targets: () -> { Rect }, -- the cells the piece would fill
}

export type Action = { text: string, press: () -> () } -- a button under the bubble's words

type Bubble = {
	frame: Frame, -- anchored at the middle of its bottom edge, so it pops out of the tail
	pop: UIScale,
	tail: Frame,
	cover: Frame, -- hides the tail's half inside the bubble
	mascot: ImageLabel,
	text: Frame,
	title: TextLabel,
	subtitle: TextLabel,
	progress: Frame,
	fill: Frame,
	action: TextButton,
}

local TutorialView = {}
TutorialView.__index = TutorialView

export type TutorialView = typeof(setmetatable(
	{} :: {
		layer: GuiObject, -- full-screen layer everything is drawn in (pixel positions)
		area: () -> (Vector2, Vector2), -- top left and size of the room for the bubble and its tail, screen pixels
		skipHeight: () -> number, -- the screen height Skip is centered on (the pause button's)
		aim: (() -> Vector2)?, -- what the tail points at, screen pixels; nil: straight down from the middle
		key: string, -- of the message on show: a new one pops
		-- The bubble is as tall as its words need, over the board's or the card's edge if it must; with a button it
		-- hangs down over the tray (locked meanwhile) instead. Off, its height stays within its area.
		grows: boolean,
		press: (() -> ())?, -- the button on show
		bubble: Bubble,
		skip: TextButton,
		hand: ImageLabel,
		dots: { Frame },
		arrow: { Frame },
		targets: { Frame },
		hintToken: number, -- bumped to stop the loop
		connection: RBXScriptConnection,
	},
	TutorialView
))

local function outline(): UIStroke
	return create("UIStroke", { Color = Theme.Colors.Outline, Thickness = Theme.Stroke.Panel })
end

local function line(name: string, order: number, font: Font, color: Color3): TextLabel
	return create("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = font,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		TextColor3 = color,
		Text = "",
	})
end

local function buildBubble(): Bubble
	local mascot = create("ImageLabel", {
		Name = "Mascot",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		BackgroundTransparency = 1,
		Image = Theme.Images.MascotHappy,
		ZIndex = 3,
	})
	local title = line("Title", 1, Theme.Fonts.Title, Theme.Colors.Text)
	local subtitle = line("Subtitle", 2, Theme.Fonts.Body, Theme.Colors.TextMuted)
	local fill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Colors.ExpFill,
		BorderSizePixel = 0,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local progress = create("Frame", {
		Name = "Progress",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 7),
		BackgroundColor3 = Theme.Colors.ExpTrack,
		BorderSizePixel = 0,
		Visible = false,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }), fill })
	local action = create("TextButton", {
		Name = "Action",
		LayoutOrder = 4,
		Size = UDim2.fromOffset(ACTION_WIDTH, ACTION_HEIGHT),
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		FontFace = Theme.Fonts.Label,
		TextSize = 16,
		TextColor3 = Theme.Colors.Text,
		Text = "",
		Visible = false,
		ZIndex = 3,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", {
			Color = Theme.Colors.Outline,
			Thickness = Theme.Stroke.Pill,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border, -- not the text
		}),
	})
	local text = create("Frame", {
		Name = "Text",
		AnchorPoint = Vector2.new(0, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
		title,
		subtitle,
		progress,
		action,
	})
	-- The tail is a turned square straddling the bottom edge, drawn over the bubble's border so the two outlines
	-- join; the cover hides the half of it that is inside.
	local tail = create("Frame", {
		Name = "Tail",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(TAIL_SIZE, TAIL_SIZE),
		Rotation = 45,
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, { outline() })
	local reach = math.ceil(TAIL_SIZE * math.sqrt(2) / 2 + Theme.Stroke.Panel * math.sqrt(2))
	local cover = create("Frame", {
		Name = "TailCover",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(2 * reach, reach),
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	local pop = create("UIScale", {})
	local frame = create("Frame", {
		Name = "TutorialBubble",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 7, -- over the dotted arrow, under the hand
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 18) }),
		outline(),
		pop,
		tail,
		cover,
		mascot,
		text,
	})
	return {
		frame = frame,
		pop = pop,
		tail = tail,
		cover = cover,
		mascot = mascot,
		text = text,
		title = title,
		subtitle = subtitle,
		progress = progress,
		fill = fill,
		action = action,
	}
end

local function dot(): Frame
	return create("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = Theme.Colors.Outline,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end

function TutorialView.new(layer: GuiObject, onSkip: () -> ()): TutorialView
	local bubble = buildBubble()

	local skip = create("TextButton", {
		Name = "Skip",
		Size = UDim2.fromOffset(SKIP_WIDTH, SKIP_HEIGHT),
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = Theme.Fonts.Label,
		TextSize = 16,
		TextColor3 = Theme.Colors.Text,
		Text = "Skip",
		Visible = false,
		ZIndex = 5,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", {
			Color = Theme.Colors.Outline,
			Thickness = Theme.Stroke.Pill,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border, -- not the text
		}),
	})
	skip.Activated:Connect(onSkip)

	local hand = create("ImageLabel", {
		Name = "Hand",
		AnchorPoint = HAND_TIP,
		Size = UDim2.fromOffset(HAND_SIZE, HAND_SIZE),
		BackgroundTransparency = 1,
		Image = Theme.Images.Hand,
		Visible = false,
		ZIndex = 8,
	})

	local dots, arrow, targets = {}, {}, {}
	for i = 1, PATH_DOTS do
		dots[i] = dot()
	end
	for i = 1, 2 do
		arrow[i] = create("Frame", {
			Name = "ArrowHead",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(ARROW_LENGTH, 3),
			BackgroundColor3 = Theme.Colors.Outline,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 6,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	for i = 1, MAX_TARGET_CELLS do
		targets[i] = create("Frame", {
			Name = "Target",
			BackgroundColor3 = Theme.Colors.Pieces[5],
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 4,
		}, {
			create("UICorner", { CornerRadius = Theme.Radius.Cell }),
			create("UIStroke", { Color = Theme.Colors.PieceOutlines[5], Thickness = 2 }),
		})
	end

	for _, object in { bubble.frame, skip, hand } :: { GuiObject } do
		object.Parent = layer
	end
	for _, group in { dots, arrow, targets } do
		for _, object in group do
			object.Parent = layer
		end
	end
	local self = setmetatable({
		layer = layer,
		area = function(): (Vector2, Vector2)
			return Vector2.zero, Vector2.zero
		end,
		skipHeight = function(): number
			return 0
		end,
		aim = nil,
		key = "",
		grows = false,
		press = nil,
		bubble = bubble,
		skip = skip,
		hand = hand,
		dots = dots,
		arrow = arrow,
		targets = targets,
		hintToken = 0,
		connection = nil :: any,
	}, TutorialView)
	self.connection = layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:relayout()
	end)
	bubble.action.Activated:Connect(function()
		if self.press then
			self.press()
		end
	end)
	-- A grown bubble follows its words' height (known only once they are laid out).
	bubble.text:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if self.grows then
			task.defer(self.relayout, self)
		end
	end)
	return self
end

local function toLayer(self: TutorialView, point: Vector2): Vector2
	return point - self.layer.AbsolutePosition
end

-- Draws the dotted arrow from `from` to `to`, curving a little upward.
local function drawPath(self: TutorialView, from: Vector2, to: Vector2)
	local a, c = toLayer(self, from), toLayer(self, to)
	local chord = c - a
	local length = chord.Magnitude
	if length < 1 then
		return
	end
	local normal = Vector2.new(chord.Y, -chord.X) / length
	if normal.Y > 0 then
		normal = -normal
	end
	local b = (a + c) / 2 + normal * length * 0.22
	local function at(t: number): Vector2
		return a * (1 - t) ^ 2 + b * 2 * t * (1 - t) + c * t ^ 2
	end
	for i, d in self.dots do
		local p = at(0.12 + 0.78 * (i - 1) / (PATH_DOTS - 1))
		d.Position = UDim2.fromOffset(p.X, p.Y)
		d.Visible = true
	end
	-- The arrowhead sits at the end, its two strokes swept back from the direction of travel.
	local tangent = (c - b).Unit
	local tip = at(0.97)
	for i, head in self.arrow do
		local angle = math.atan2(tangent.Y, tangent.X) + math.rad(if i == 1 then 150 else -150)
		local direction = Vector2.new(math.cos(angle), math.sin(angle))
		local center = tip + direction * ARROW_LENGTH / 2
		head.Position = UDim2.fromOffset(center.X, center.Y)
		head.Rotation = math.deg(angle)
		head.Visible = true
	end
end

local function drawTargets(self: TutorialView, rects: { Rect })
	for i, frame in self.targets do
		local rect = rects[i]
		frame.Visible = rect ~= nil
		if rect then
			local p = toLayer(self, Vector2.new(rect.x, rect.y))
			frame.Position = UDim2.fromOffset(p.X, p.Y)
			frame.Size = UDim2.fromOffset(rect.width, rect.height)
		end
	end
end

local function hideDrawing(self: TutorialView)
	for _, group in { self.dots, self.arrow, self.targets } do
		for _, object in group do
			object.Visible = false
		end
	end
end

-- Puts the bubble at the bottom of its area, as near the middle as the screen allows, with the tail under what it
-- points at, and Skip in the top right corner.
function TutorialView.relayout(self: TutorialView)
	local position, size = self.area()
	local origin = toLayer(self, position)
	local bubble = self.bubble
	local width = math.min(size.X, if self.grows then WIDE_BUBBLE_MAX_WIDTH else BUBBLE_MAX_WIDTH)
	local height = math.clamp(size.Y - TAIL_DEPTH, BUBBLE_MIN_HEIGHT, BUBBLE_MAX_HEIGHT)
	local center = origin.X + size.X / 2

	local aim = self.aim
	local left = center - width / 2
	local tip = if aim then toLayer(self, aim()).X - left else width / 2
	local x = math.clamp(tip, math.min(TAIL_MARGIN, width / 2), math.max(width - TAIL_MARGIN, width / 2))
	bubble.tail.Position = UDim2.new(0, x, 1, 0)
	bubble.cover.Position = UDim2.new(0, x, 1, 0)

	local wide = width >= MASCOT_MIN_WIDTH and height >= ROOMY_HEIGHT
	local roomy = width >= ROOMY_WIDTH and height >= ROOMY_HEIGHT
	local mascot = math.min(48, height - 8)
	bubble.mascot.Visible = wide
	bubble.mascot.Size = UDim2.fromOffset(mascot, mascot)
	local indent = if wide then mascot + 20 else 12
	bubble.text.Position = UDim2.new(0, indent, 0.5, 0)
	bubble.text.Size = UDim2.new(1, -indent - 10, 0, 0)
	bubble.title.TextSize = if roomy then 18 else 15
	bubble.subtitle.TextSize = if roomy then 14 else 12

	local button = bubble.action.Visible
	bubble.tail.Visible, bubble.cover.Visible = not button, not button
	local bottom = origin.Y + size.Y - TAIL_DEPTH
	if self.grows then
		local words = bubble.text.AbsoluteSize.Y / math.max(bubble.pop.Scale, 0.01)
		height = math.max(size.Y - TAIL_DEPTH, math.ceil(words) + BUBBLE_PADDING) -- all of its area, or more
		if button then
			bottom = math.min(math.max(bottom, origin.Y + height), self.layer.AbsoluteSize.Y)
		end
	end
	-- Written once a pass: sizing the frame twice re-lays the words out, which would call this again, forever.
	bubble.frame.Position = UDim2.fromOffset(center, bottom)
	bubble.frame.Size = UDim2.fromOffset(width, height)

	self.skip.Position = UDim2.fromOffset(
		self.layer.AbsoluteSize.X - SKIP_WIDTH - SKIP_MARGIN,
		self.skipHeight() - self.layer.AbsolutePosition.Y - SKIP_HEIGHT / 2 -- above the layer with a raised bar
	)
end

-- Where the bubble goes (`area`: its room, tail included) and the screen height Skip lines up with.
function TutorialView.setPlacement(self: TutorialView, area: () -> (Vector2, Vector2), skipHeight: () -> number)
	self.area = area
	self.skipHeight = skipHeight
	self:relayout()
end

-- Points the tail at what `aim` returns (the piece to use), or straight down (nil).
function TutorialView.pointAt(self: TutorialView, aim: (() -> Vector2)?)
	self.aim = aim
	self:relayout()
end

-- Shows the bubble; `progress` (0 to 1) adds the bar under the text. It pops when `key` differs from the last one.
function TutorialView.showBubble(
	self: TutorialView,
	key: string,
	title: string,
	subtitle: string,
	progress: number?,
	action: Action?
)
	local bubble = self.bubble
	bubble.action.Visible = action ~= nil
	local list = bubble.text:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	list.Padding = UDim.new(0, if action then 8 else 0)
	bubble.action.Text = if action then action.text else ""
	self.press = if action then action.press else nil
	bubble.title.Text, bubble.subtitle.Text = title, subtitle
	bubble.progress.Visible = progress ~= nil
	bubble.fill.Size = UDim2.fromScale(math.clamp(progress or 0, 0, 1), 1)
	local isNew = key ~= self.key or not bubble.frame.Visible
	self.key = key
	bubble.frame.Visible = true
	self:relayout()
	if isNew then
		Clay.popIn(bubble.pop, BUBBLE_POP_SCALE, Theme.Motion.Panel)
	end
end

function TutorialView.actionButton(self: TutorialView): TextButton
	return self.bubble.action
end

function TutorialView.hideBubble(self: TutorialView)
	self.press = nil
	self.bubble.action.Visible = false
	self.bubble.frame.Visible = false
end

-- Shows the target cells and the arrow, and loops the hand along it (or taps) until hideHint().
function TutorialView.showHint(self: TutorialView, hint: Hint)
	self.hintToken += 1
	local token = self.hintToken
	hideDrawing(self)
	self.hand.Visible = true
	task.spawn(function()
		local info = TweenInfo.new(Theme.Motion.HandMove, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		task.wait() -- let a layout that has just changed settle
		while token == self.hintToken do
			local from = hint.from()
			local to = hint.to
			drawTargets(self, hint.targets())
			local start: Vector2, finish: Vector2
			if to then
				local goal = to()
				drawPath(self, from, goal)
				start, finish = toLayer(self, from), toLayer(self, goal)
			else
				finish = toLayer(self, from)
				start = finish + TAP_OFFSET
			end
			self.hand.Position = UDim2.fromOffset(start.X, start.Y)
			TweenService:Create(self.hand, info, { Position = UDim2.fromOffset(finish.X, finish.Y) }):Play()
			task.wait(Theme.Motion.HandMove + Theme.Motion.HandPause)
		end
	end)
end

function TutorialView.hideHint(self: TutorialView)
	self.hintToken += 1
	self.hand.Visible = false
	hideDrawing(self)
end

function TutorialView.isHintVisible(self: TutorialView): boolean
	return self.hand.Visible
end

function TutorialView.setSkipVisible(self: TutorialView, visible: boolean)
	self.skip.Visible = visible
end

function TutorialView.destroy(self: TutorialView)
	self:hideHint()
	self.connection:Disconnect()
	self.bubble.frame:Destroy()
	self.skip:Destroy()
	self.hand:Destroy()
	for _, group in { self.dots, self.arrow, self.targets } do
		for _, object in group do
			object:Destroy()
		end
	end
end

return TutorialView
