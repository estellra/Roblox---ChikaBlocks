--!strict
-- One line of words over everything, with the screen dimmed a little: fades in, stays long enough to read, fades out.
-- The words always come from the server (ArgEvent); this only shows them. A new line replaces the one showing.
local TweenService = game:GetService("TweenService")

local Theme = require("./Theme")
local create = require("./Create")

local FADE_SECONDS = 0.8
local DIM = 0.55 -- background transparency at its darkest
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

function EchoLine.new(parent: Instance): EchoLine
	local label = create("TextLabel", {
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.8, 0.2),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Body,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = Color3.fromHex("#f4eef2"),
		TextTransparency = 1,
		Text = "",
	}, {
		create("UITextSizeConstraint", { MaxTextSize = 34, MinTextSize = 14 }),
	})
	local dim = create("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#1d1720"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, { label })
	local gui = create("ScreenGui", {
		Name = "Echo",
		DisplayOrder = 30,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = parent,
	}, { dim })
	return setmetatable({ gui = gui, dim = dim, label = label, shown = 0 }, EchoLine)
end

-- Shows `text`; it goes away by itself. Returns how long until it is gone.
function EchoLine.show(self: EchoLine, text: string): number
	self.shown += 1
	local shown = self.shown
	local info = TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Sine)
	self.label.Text = text
	self.gui.Enabled = true
	TweenService:Create(self.dim, info, { BackgroundTransparency = DIM }):Play()
	TweenService:Create(self.label, info, { TextTransparency = 0 }):Play()
	local hold = math.clamp(#text * READ_SECONDS_PER_CHAR, MIN_HOLD, MAX_HOLD)
	task.delay(FADE_SECONDS + hold, function()
		if self.shown ~= shown then
			return
		end
		TweenService:Create(self.dim, info, { BackgroundTransparency = 1 }):Play()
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
