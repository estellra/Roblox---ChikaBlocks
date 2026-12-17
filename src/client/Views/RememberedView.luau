--!strict
-- The quiet end of the match against ■■■ (MOCKUP_CH05 A4): no result panel, only the screen dimmed, one line (the
-- server's) in the Echo's style and a soft grey Continue ([A] with a gamepad). Continue calls `onContinue`.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local DIM = 0.56 -- 44 %
local PORTRAIT_WIDTH = 600 -- narrower screens get the phone size, as EchoLine
local FADE = TweenInfo.new(0.8, Enum.EasingStyle.Sine)
local CONTINUE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.KeypadEnter] = true,
}

local RememberedView = {}
RememberedView.__index = RememberedView

export type RememberedView = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		dim: Frame,
		line: TextLabel,
		shadow: TextLabel,
		continue: Frame,
		onContinue: (() -> ())?,
		keyConnection: RBXScriptConnection?,
	},
	RememberedView
))

local function text(name: string, color: string, offset: number): TextLabel
	return create("TextLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.44, offset),
		Size = UDim2.fromScale(0.86, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Label,
		TextSize = 30,
		TextWrapped = true,
		TextColor3 = Color3.fromHex(color),
		TextTransparency = 1,
		Text = "",
	}, { create("UISizeConstraint", { MaxSize = Vector2.new(672, math.huge) }) })
end

function RememberedView.new(playerGui: PlayerGui): RememberedView
	local shadow = text("Shadow", "#120c18", 2)
	local line = text("Line", "#f4eef2", 0)
	local continue = Clay.button({
		name = "Continue",
		text = "Continue",
		style = "secondary",
		size = UDim2.fromOffset(180, Theme.MinTouchTarget.Y + Theme.Spacing.ButtonLip + 8),
		textSize = Theme.TextSize.Label,
	})
	continue.AnchorPoint = Vector2.new(0.5, 0)
	continue.Position = UDim2.new(0.5, 0, 0.44, 60)
	local face = Clay.face(continue)
	face.BackgroundColor3 = Color3.fromHex("#e6dfe3")
	face.TextColor3 = Theme.Colors.Text;
	(continue:FindFirstChild("Lip") :: Frame).BackgroundColor3 = Color3.fromHex("#c7bcc4")
	local dim = create("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#1d1720"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, { shadow, line, continue })
	local gui = create("ScreenGui", {
		Name = "Remembered",
		DisplayOrder = 24, -- under the Echo's lines, over the match
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = playerGui,
	}, { dim })
	local self = setmetatable({
		gui = gui,
		dim = dim,
		line = line,
		shadow = shadow,
		continue = continue,
		onContinue = nil,
		keyConnection = nil,
	}, RememberedView)
	face.Activated:Connect(function()
		self:finish()
	end)
	return self
end

-- Shows `message` and Continue; Continue (or A / Enter) hides it and calls `onContinue`.
function RememberedView.show(self: RememberedView, message: string, onContinue: () -> ())
	self.onContinue = onContinue
	self.line.Text, self.shadow.Text = message, message
	local camera = Workspace.CurrentCamera
	local size = if camera and camera.ViewportSize.X < PORTRAIT_WIDTH then 18 else 30
	self.line.TextSize, self.shadow.TextSize = size, size
	local face = Clay.face(self.continue)
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	face.Text = if gamepad then "Continue  [A]" else "Continue"
	self.gui.Enabled = true
	local info = if GuiService.ReducedMotionEnabled then TweenInfo.new(0) else FADE
	self.dim.BackgroundTransparency, self.line.TextTransparency, self.shadow.TextTransparency = 1, 1, 1
	TweenService:Create(self.dim, info, { BackgroundTransparency = DIM }):Play()
	TweenService:Create(self.line, info, { TextTransparency = 0 }):Play()
	TweenService:Create(self.shadow, info, { TextTransparency = 0.3 }):Play()
	if gamepad then
		GuiService.SelectedObject = face
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CONTINUE_KEYS[input.KeyCode] then
				self:finish()
			end
		end)
	end
end

function RememberedView.finish(self: RememberedView)
	if not self.gui.Enabled then
		return
	end
	self.gui.Enabled = false
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
	local callback = self.onContinue
	self.onContinue = nil
	if callback then
		callback()
	end
end

function RememberedView.isOpen(self: RememberedView): boolean
	return self.gui.Enabled
end

return RememberedView
