--!strict
-- A piece that doesn't belong (the ARG's Wrong Piece, PHASE10 M45), drawn over a tray slot in a colour no skin has,
-- with the real piece hidden under it. Picked up, it trails behind the pointer; let go, it fades and the real piece
-- is back. Only drawn here: nothing about it is sent to the server.
-- Placeholder look until its mockup (PHASE10 "Cần mockup UI").
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require("./Theme")
local create = require("./Create")

-- Not a shape the game deals: three cells, a gap, then two more out of line.
local SHAPE = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 1 }, { 2, 2 }, { 3, 2 } }
local WIDTH, HEIGHT = 4, 3
local TRAIL = 6 -- how fast it catches up with the pointer (higher is faster); the drag itself keeps up at once
local HELD_SCALE = 2.2 -- bigger in hand, like a picked piece

local StrayPiece = {}
StrayPiece.__index = StrayPiece

export type StrayPiece = typeof(setmetatable(
	{} :: {
		frame: Frame,
		scale: UIScale,
		connections: { RBXScriptConnection },
		gone: boolean,
	},
	StrayPiece
))

-- A stray piece centred on `center` (screen pixels) in `layer`, with cells `cell` pixels wide.
function StrayPiece.new(layer: GuiObject, center: Vector2, cell: number): StrayPiece
	local frame = create("Frame", {
		Name = "StrayPiece",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH * cell, HEIGHT * cell),
		BackgroundTransparency = 1,
	})
	-- Each cell over a faint pink and blue copy of itself, a little apart: colour that doesn't line up.
	for _, split in { { "#eb8caf", -2 }, { "#82c3f0", 2 }, { nil, 0 } } do
		for _, at in SHAPE do
			create("Frame", {
				Position = UDim2.new(at[1] / WIDTH, split[2], at[2] / HEIGHT, 0),
				Size = UDim2.fromScale(0.92 / WIDTH, 0.92 / HEIGHT),
				BackgroundColor3 = if split[1] then Color3.fromHex(split[1]) else Theme.Colors.Stray,
				BackgroundTransparency = if split[1] then 0.6 else 0,
				BorderSizePixel = 0,
				Parent = frame,
			}, {
				create("UICorner", { CornerRadius = Theme.Radius.Cell }),
				if split[1] then nil else create("UIStroke", { Color = Color3.fromHex("#5f556b"), Thickness = 2 }),
			})
		end
	end
	local scale = create("UIScale", { Parent = frame }) :: UIScale
	frame.Parent = layer
	local self = setmetatable({ frame = frame, scale = scale, connections = {}, gone = false }, StrayPiece)
	self:moveTo(center)
	return self
end

function StrayPiece.moveTo(self: StrayPiece, at: Vector2)
	local layer = (self.frame.Parent :: GuiObject).AbsolutePosition
	self.frame.Position = UDim2.fromOffset(at.X - layer.X, at.Y - layer.Y)
end

local function center(self: StrayPiece): Vector2
	return self.frame.AbsolutePosition + self.frame.AbsoluteSize / 2
end

-- Follows the mouse or the finger, a little late, until it is let go; then calls `letGo`.
function StrayPiece.follow(self: StrayPiece, isTouch: boolean, letGo: () -> ())
	TweenService:Create(self.scale, TweenInfo.new(0.2), { Scale = HELD_SCALE }):Play()
	local target = center(self)
	local function release()
		for _, connection in self.connections do
			connection:Disconnect()
		end
		table.clear(self.connections)
		letGo()
	end
	table.insert(
		self.connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if
				(isTouch and kind == Enum.UserInputType.Touch)
				or (not isTouch and kind == Enum.UserInputType.MouseMovement)
			then
				target = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		self.connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if
				(isTouch and kind == Enum.UserInputType.Touch)
				or (not isTouch and kind == Enum.UserInputType.MouseButton1)
			then
				release()
			end
		end)
	)
	table.insert(
		self.connections,
		RunService.RenderStepped:Connect(function(dt: number)
			self:moveTo(center(self):Lerp(target, math.min(1, dt * TRAIL)))
		end)
	)
end

-- Fades it out and takes it away.
function StrayPiece.vanish(self: StrayPiece)
	if self.gone then
		return
	end
	self.gone = true
	for _, connection in self.connections do
		connection:Disconnect()
	end
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Sine)
	for _, block in self.frame:GetChildren() do
		if block:IsA("Frame") then
			TweenService:Create(block, info, { BackgroundTransparency = 1 }):Play()
			local edge = block:FindFirstChildOfClass("UIStroke")
			if edge then
				TweenService:Create(edge, info, { Transparency = 1 }):Play()
			end
		end
	end
	task.delay(0.8, function()
		self.frame:Destroy()
	end)
end

return StrayPiece
