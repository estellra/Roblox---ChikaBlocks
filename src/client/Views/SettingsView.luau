--!strict
-- The Settings panel, over the menu or the pause panel: a cream card on the sky with a volume slider for Music and
-- one for SFX. A slider follows a press or a drag on its bar (a tap jumps there); with a gamepad, a selected slider
-- moves a step with the D-pad or the left stick, and the keyboard's arrow keys do the same. The view only reports:
-- `onPreview` while the level moves, `onCommit` once it settles (released, or each step), and SettingsController
-- plays and saves it. Closing works by the X button, Escape or Backspace, and the gamepad B button.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

export type Channel = "music" | "sfx"

local TITLE = "Settings"
local CLOSE_SIZE = 44
local OPEN_START_SCALE = 0.94
local BAR_HEIGHT = 12
local KNOB_SIZE = 30
local HIT_HEIGHT = 44 -- the slider's touch target, taller than the bar it draws
local STICK_PUSH = 0.6 -- how far the left stick goes before it counts as a step
local WHISPER_FADE = TweenInfo.new(1.2, Enum.EasingStyle.Sine)
local WHISPER_HOLD = 3.5
local WHISPER_LEVEL = 0.66 -- the whisper's text transparency at its clearest: very faint (MOCKUP_CH05 A2)
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
local STEP_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.DPadLeft] = -1,
	[Enum.KeyCode.DPadRight] = 1,
	[Enum.KeyCode.Left] = -1,
	[Enum.KeyCode.Right] = 1,
}
local ROWS: { { channel: Channel, label: string } } = {
	{ channel = "music", label = "Music" },
	{ channel = "sfx", label = "Sound effects" },
}

type Slider = {
	channel: Channel,
	level: number,
	committed: number, -- the level last reported to onCommit
	hit: TextButton, -- what is pressed and selected
	bar: Frame,
	fill: Frame,
	knob: Frame,
	value: TextLabel,
}

local SettingsView = {}
SettingsView.__index = SettingsView

export type SettingsView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		pop: UIScale,
		sliders: { Slider },
		whisperLabel: TextLabel, -- a faint line under the sliders (PHASE10), hidden until whisper()
		whisperToken: number,
		dragging: { slider: Slider, input: InputObject }?,
		stickSide: number, -- -1, 0 or 1: where the left stick was last, so holding it is one step
		onClose: () -> (),
		onPreview: (channel: Channel, level: number) -> (),
		onCommit: (channel: Channel, level: number) -> (),
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
	},
	SettingsView
))

-- A level on the slider's steps (0, 0.1, ... 1), as the server saves it.
local function snap(level: number): number
	local steps = math.round(1 / Config.AUDIO.STEP)
	return math.round(math.clamp(level, 0, 1) * steps) / steps
end

local function newSlider(channel: Channel, label: string, order: number): (Frame, Slider)
	local colors = Theme.Colors
	local fill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = colors.Button,
		BorderSizePixel = 0,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local bar = create("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, KNOB_SIZE / 2, 0.5, 0), -- room for the knob at both ends
		Size = UDim2.new(1, -KNOB_SIZE, 0, BAR_HEIGHT),
		BackgroundColor3 = colors.ExpTrack,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Pill }),
		fill,
	})
	local knob = create("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(KNOB_SIZE, KNOB_SIZE),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Button }),
	})
	knob.Parent = bar
	local hit = create("TextButton", {
		Name = "Slider",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, HIT_HEIGHT),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
	}, { bar })
	-- Left and right change the level; they mustn't move the gamepad's selection off the slider.
	hit.NextSelectionLeft = hit
	hit.NextSelectionRight = hit
	local value = create("TextLabel", {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.3, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Label,
		TextSize = Theme.TextSize.Label,
		TextColor3 = colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	})
	local row = create("Frame", {
		Name = label,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
		create("Frame", {
			Name = "Heading",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
		}, {
			create("TextLabel", {
				Name = "Label",
				Size = UDim2.fromScale(0.7, 1),
				BackgroundTransparency = 1,
				FontFace = Theme.Fonts.Label,
				TextSize = Theme.TextSize.Label,
				TextColor3 = colors.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = label,
			}),
			value,
		}),
		hit,
	})
	local slider: Slider = {
		channel = channel,
		level = 0,
		committed = 0,
		hit = hit,
		bar = bar,
		fill = fill,
		knob = knob,
		value = value,
	}
	return row, slider
end

local function draw(slider: Slider)
	slider.fill.Size = UDim2.fromScale(slider.level, 1)
	slider.knob.Position = UDim2.fromScale(slider.level, 0.5)
	slider.value.Text = if slider.level <= 0 then "Off" else `{math.round(slider.level * 100)}%`
end

function SettingsView.new(
	playerGui: PlayerGui,
	onClose: () -> (),
	onPreview: (channel: Channel, level: number) -> (),
	onCommit: (channel: Channel, level: number) -> ()
): SettingsView
	local colors = Theme.Colors

	-- Opaque sky over the menu or the game; the card sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "SettingsBackdrop",
		DisplayOrder = 14,
		ResetOnSpawn = false,
		Enabled = false,
	}, { Clay.sky("Fill", true) })
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	local body = create("Frame", {
		Name = "Body",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIPadding", {
			PaddingTop = UDim.new(0, 14),
			PaddingBottom = UDim.new(0, 20),
			PaddingLeft = UDim.new(0, 20),
			PaddingRight = UDim.new(0, 20),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
		create("TextLabel", {
			Name = "Heading",
			LayoutOrder = 0,
			Size = UDim2.new(1, -(CLOSE_SIZE + 8) * 2, 0, 44), -- clear of the close button, and centered
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextSize = Theme.TextSize.Title,
			TextColor3 = colors.Text,
			Text = TITLE,
		}),
	})
	local sliders: { Slider } = {}
	for order, row in ROWS do
		local frame, slider = newSlider(row.channel, row.label, order)
		frame.Parent = body
		table.insert(sliders, slider)
	end
	local whisperLabel = create("TextLabel", {
		Name = "Whisper",
		LayoutOrder = #ROWS + 1,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		FontFace = Font.new(Theme.Fonts.Body.Family, Enum.FontWeight.Bold, Enum.FontStyle.Italic),
		TextSize = 15,
		TextColor3 = Color3.fromHex("#756773"),
		TextTransparency = 1,
		Text = "",
		Visible = false,
		Parent = body,
	})
	sliders[1].hit.NextSelectionDown = sliders[2].hit
	sliders[2].hit.NextSelectionUp = sliders[1].hit

	local closeButton = Clay.iconButton({ name = "Close", image = Theme.Images.Close })
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -10, 0, 10)
	closeButton.Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE)
	closeButton.ZIndex = 5

	local pop = create("UIScale", { Name = "Pop" })
	local panel = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UISizeConstraint", { MaxSize = Vector2.new(420, math.huge) }),
		pop,
		body,
		closeButton, -- on top of the body, outside its layout
	})
	local gui = create("ScreenGui", {
		Name = "Settings",
		DisplayOrder = 15,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { panel })

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		pop = pop,
		sliders = sliders,
		whisperLabel = whisperLabel,
		whisperToken = 0,
		dragging = nil,
		stickSide = 0,
		onClose = onClose,
		onPreview = onPreview,
		onCommit = onCommit,
		keyConnection = nil,
		connections = {},
	}, SettingsView)

	local function track(connection: RBXScriptConnection)
		table.insert(self.connections, connection)
	end
	for _, slider in sliders do
		draw(slider)
		track(slider.hit.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if self.gui.Enabled and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
				self.dragging = { slider = slider, input = input }
				self:moveTo(slider, input.Position.X)
			end
		end))
	end
	track(UserInputService.InputChanged:Connect(function(input: InputObject)
		local drag = self.dragging
		if drag then
			local follows = if drag.input.UserInputType == Enum.UserInputType.Touch
				then input == drag.input
				else input.UserInputType == Enum.UserInputType.MouseMovement
			if follows then
				self:moveTo(drag.slider, input.Position.X)
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 and self.gui.Enabled then
			local x = input.Position.X
			local side = if x > STICK_PUSH then 1 elseif x < -STICK_PUSH then -1 else 0
			if side ~= 0 and side ~= self.stickSide then
				self:stepSelected(side)
			end
			self.stickSide = side
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input: InputObject)
		local drag = self.dragging
		-- A touch drag ends with its own finger (lifting a second one mustn't end it); a mouse drag with the button.
		local ends = drag
			and if drag.input.UserInputType == Enum.UserInputType.Touch
				then input == drag.input
				else input.UserInputType == drag.input.UserInputType
		if drag and ends then
			self.dragging = nil
			self:commit(drag.slider)
		end
	end))
	track(closeButton.Activated:Connect(function()
		self.onClose()
	end))

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	return self
end

-- The level under screen position `x` on the slider's bar.
function SettingsView.moveTo(self: SettingsView, slider: Slider, x: number)
	local bar = slider.bar
	local width = bar.AbsoluteSize.X
	if width > 0 then
		self:setLevel(slider, (x - bar.AbsolutePosition.X) / width)
	end
end

function SettingsView.setLevel(self: SettingsView, slider: Slider, level: number)
	local snapped = snap(level)
	if snapped ~= slider.level then
		slider.level = snapped
		draw(slider)
		self.onPreview(slider.channel, snapped)
	end
end

function SettingsView.commit(self: SettingsView, slider: Slider)
	if slider.level ~= slider.committed then
		slider.committed = slider.level
		self.onCommit(slider.channel, slider.level)
	end
end

-- One step on the slider the gamepad (or the keyboard's selection) is on.
function SettingsView.stepSelected(self: SettingsView, direction: number)
	local selected = GuiService.SelectedObject
	for _, slider in self.sliders do
		if slider.hit == selected then
			self:setLevel(slider, slider.level + direction * Config.AUDIO.STEP)
			self:commit(slider)
		end
	end
end

-- The saved levels, e.g. from a new Profile. A slider being dragged keeps its place.
function SettingsView.setLevels(self: SettingsView, levels: { [Channel]: number })
	local drag = self.dragging
	for _, slider in self.sliders do
		if not (drag and drag.slider == slider) then
			slider.level = snap(levels[slider.channel])
			slider.committed = slider.level
			draw(slider)
		end
	end
end

function SettingsView.open(self: SettingsView)
	Audio.play("open")
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	self.stickSide = 0
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.sliders[1].hit
	end
	if not self.keyConnection then
		-- Not filtered by `processed`: with a slider selected, the D-pad counts as used by the UI.
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			local step = STEP_KEYS[input.KeyCode]
			if step then
				self:stepSelected(step)
			elseif not processed and CLOSE_KEYS[input.KeyCode] then
				self.onClose()
			end
		end)
	end
end

function SettingsView.close(self: SettingsView)
	local drag = self.dragging
	if drag then
		self.dragging = nil
		self:commit(drag.slider)
	end
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	self.whisperToken += 1 -- a line still showing is gone when the panel opens again
	self.whisperLabel.Visible = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

-- A faint line that fades in under the sliders, stays a few seconds and fades away.
function SettingsView.whisper(self: SettingsView, line: string)
	self.whisperToken += 1
	local token = self.whisperToken
	local label = self.whisperLabel
	label.Text = line
	label.TextTransparency = 1
	label.Visible = true
	TweenService:Create(label, WHISPER_FADE, { TextTransparency = WHISPER_LEVEL }):Play()
	task.delay(WHISPER_FADE.Time + WHISPER_HOLD, function()
		if self.whisperToken ~= token then
			return
		end
		local out = TweenService:Create(label, WHISPER_FADE, { TextTransparency = 1 })
		out.Completed:Connect(function()
			if self.whisperToken == token then
				label.Visible = false
			end
		end)
		out:Play()
	end)
end

function SettingsView.isOpen(self: SettingsView): boolean
	return self.gui.Enabled
end

return SettingsView
