--!strict
-- A small notice at the top left, like the game's own Co-op notices (MOCKUP_CH05 A5: the Third Player's "■■■ placed
-- a block."): a pale pill with a lavender dot that pulses, gone by itself after a few seconds. A new line replaces it.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Theme = require("./Theme")
local create = require("./Create")

local HOLD_SECONDS = 3.2
local FADE = TweenInfo.new(0.35, Enum.EasingStyle.Sine)
local PULSE = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local CornerToast = {}
CornerToast.__index = CornerToast

export type CornerToast = typeof(setmetatable(
	{} :: { gui: ScreenGui, group: CanvasGroup, label: TextLabel, dot: Frame, pulse: Tween, shown: number },
	CornerToast
))

function CornerToast.new(playerGui: PlayerGui): CornerToast
	local dot = create("Frame", {
		Name = "Dot",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = Color3.fromHex("#c9b6f2"),
		BorderSizePixel = 0,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local label = create("TextLabel", {
		Name = "Text",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Label,
		TextSize = 15,
		TextColor3 = Color3.fromHex("#574963"),
		Text = "",
	})
	local group = create("CanvasGroup", {
		Name = "Toast",
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromHex("#f7f1f8"),
		BackgroundTransparency = 0.06,
		GroupTransparency = 1,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 12) }),
		create("UIStroke", { Color = Color3.fromHex("#9f8fb0"), Thickness = 2 }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		dot,
		label,
	})
	local gui = create("ScreenGui", {
		Name = "CornerToast",
		DisplayOrder = 20,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- clear of the Roblox bar and notches
		Enabled = false,
		Parent = playerGui,
	}, { group })
	local pulse = TweenService:Create(dot, PULSE, { BackgroundTransparency = 0.6 })
	return setmetatable({ gui = gui, group = group, label = label, dot = dot, pulse = pulse, shown = 0 }, CornerToast)
end

function CornerToast.show(self: CornerToast, text: string)
	self.shown += 1
	local shown = self.shown
	self.label.Text = text
	self.gui.Enabled = true
	if not GuiService.ReducedMotionEnabled then
		self.pulse:Play()
	end
	TweenService:Create(self.group, FADE, { GroupTransparency = 0 }):Play()
	task.delay(HOLD_SECONDS, function()
		if self.shown ~= shown then
			return
		end
		local out = TweenService:Create(self.group, FADE, { GroupTransparency = 1 })
		out.Completed:Once(function()
			if self.shown == shown then
				self.gui.Enabled = false
				self.pulse:Cancel()
			end
		end)
		out:Play()
	end)
end

return CornerToast
