--!strict
-- One line of words over everything, with the screen dimmed a little: fades in, stays long enough to read, fades out.
-- The words always come from the server (ArgEvent); this only shows them. A new line replaces the one showing.
-- Looks like the ending's lines (MOCKUP_CH05 0.2): a light dim, cream bold text with a soft dark shadow, no box.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require("./Theme")
local create = require("./Create")

local FADE_SECONDS = 0.8
local DIM = 0.72 -- background transparency at its darkest (28 %)
local SHADOW = 0.3 -- the shadow's text transparency when the line shows
local MAX_WIDTH = 672
local PORTRAIT_WIDTH = 600 -- narrower screens get the phone size
local READ_SECONDS_PER_CHAR = 0.06
local MIN_HOLD, MAX_HOLD = 2.2, 7

local EchoLine = {}
EchoLine.__index = EchoLine

export type EchoLine = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		dim: Frame,
		label: TextLabel,
		shown: number, -- counts lines, so an old line's fade-out doesn't hide a newer one
	},
	EchoLine
))

local function line(name: string, color: string, offset: number): TextLabel
	return create("TextLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.45, offset),
		Size = UDim2.fromScale(0.86, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Body,
		TextSize = 24,
		TextWrapped = true,
		LineHeight = 1.25,
		TextColor3 = Color3.fromHex(color),
		TextTransparency = 1,
		Text = "",
	}, {
		create("UISizeConstraint", { MaxSize = Vector2.new(MAX_WIDTH, math.huge) }),
	})
end

function EchoLine.new(parent: Instance): EchoLine
	local shadow = line("Shadow", "#120c18", 2)
	local label = line("Line", "#f4eef2", 0)
	local dim = create("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#1d1720"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, { shadow, label })
	local gui = create("ScreenGui", {
		Name = "Echo",
		DisplayOrder = 25,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = parent,
	}, { dim })
	return setmetatable({ gui = gui, dim = dim, label = label, shadow = shadow, shown = 0 }, EchoLine)
end

-- PC 24 px, phone 18 px, TV 30 px extra bold.
local function fit(self: EchoLine)
	local tv = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local camera = Workspace.CurrentCamera
	local narrow = camera ~= nil and camera.ViewportSize.X < PORTRAIT_WIDTH
	local size = if tv then 30 elseif narrow then 18 else 24
	for _, label in { self.label, self.shadow } do
		label.TextSize = size
		label.FontFace = if tv then Theme.Fonts.Label else Theme.Fonts.Body
	end
end

-- Shows `text`; it goes away by itself. Returns how long until it is gone.
function EchoLine.show(self: EchoLine, text: string): number
	self.shown += 1
	local shown = self.shown
	local info = TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Sine)
	self.label.Text = text
	self.shadow.Text = text
	fit(self)
	self.gui.Enabled = true
	TweenService:Create(self.dim, info, { BackgroundTransparency = DIM }):Play()
	TweenService:Create(self.label, info, { TextTransparency = 0 }):Play()
	TweenService:Create(self.shadow, info, { TextTransparency = SHADOW }):Play()
	local hold = math.clamp(#text * READ_SECONDS_PER_CHAR, MIN_HOLD, MAX_HOLD)
	task.delay(FADE_SECONDS + hold, function()
		if self.shown ~= shown then
			return
		end
		TweenService:Create(self.dim, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(self.shadow, info, { TextTransparency = 1 }):Play()
		local out = TweenService:Create(self.label, info, { TextTransparency = 1 })
		out.Completed:Connect(function()
			if self.shown == shown then
				self.gui.Enabled = false
			end
		end)
		out:Play()
	end)
	return 2 * FADE_SECONDS + hold
end

function EchoLine.isShowing(self: EchoLine): boolean
	return self.gui.Enabled
end

return EchoLine
