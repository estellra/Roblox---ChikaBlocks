--!strict
-- The cheer after a big move: the mascot pops up with a speech bubble ("Combo x3!", "Board clear!") in the strip above
-- the game, over the board, and sparkles fly over the board. All of it is over within about a second and a half, and a
-- new one replaces the one still showing.
local TweenService = game:GetService("TweenService")

local Theme = require("./Theme")
local create = require("./Create")

local HOLD_SECONDS = 1.1
local SPARKLES = 5
local STRIP_MARGIN = 4 -- pixels kept free at the strip's ends
local PADDING = 14 -- inside the bubble, left and right of the words

local STAR_COLORS = { "#ffffff", "#e6e0ff", "#cfc5f5", "#ffe9a8" }
local STAR_GLYPHS = { "★", "☆", "◆" }

local ComboPopup = {}
ComboPopup.__index = ComboPopup

-- The ComboFx cosmetic worn (Cosmetics): "pop" sparkles, or "paperstars" stars that drift down. Set by CosmeticController.
ComboPopup.style = "pop"

export type ComboPopup = typeof(setmetatable(
	{} :: {
		area: GuiObject, -- the board's area, for the sparkles and to center the popup on
		strip: GuiObject, -- where the popup is drawn (Gui.cheerLayer)
		current: Frame?,
		random: Random,
		scale: number, -- how much a UIScale above it grows it (the Cosmetic screen's preview): sizes are read back down
	},
	ComboPopup
))

function ComboPopup.new(area: GuiObject, strip: GuiObject): ComboPopup
	return setmetatable({ area = area, strip = strip, current = nil, random = Random.new(), scale = 1 }, ComboPopup)
end

-- Pops the mascot and a bubble saying `text`.
function ComboPopup.show(self: ComboPopup, text: string)
	if self.current then
		self.current:Destroy()
	end
	local strip = self.strip
	local stripSize = strip.AbsoluteSize / self.scale
	local mascotSize = math.clamp(stripSize.Y - 4, 36, 54)
	local textSize = math.floor(mascotSize * 0.38)
	-- Over the middle of the board, kept inside the strip (the width is an estimate: the words size the bubble).
	local half = (mascotSize + 4 + 2 * PADDING + utf8.len(text) :: number * textSize * 0.55) / 2 + STRIP_MARGIN
	local middle = (self.area.AbsolutePosition.X + self.area.AbsoluteSize.X / 2 - strip.AbsolutePosition.X) / self.scale
	local x = math.clamp(middle, half, math.max(stripSize.X - half, half))
	local bubble = create("Frame", {
		Name = "Bubble",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, math.floor(mascotSize * 0.58)),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = Theme.Colors.Outline, Thickness = Theme.Stroke.Pill }),
		create("UIPadding", { PaddingLeft = UDim.new(0, PADDING), PaddingRight = UDim.new(0, PADDING) }),
		create("TextLabel", {
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextSize = textSize,
			TextColor3 = Theme.Colors.Text,
			Text = text,
		}),
	})
	local mascot = create("ImageLabel", {
		Name = "Mascot",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(mascotSize, mascotSize),
		BackgroundTransparency = 1,
		Image = Theme.Images.MascotCheer,
	})
	local pop = create("UIScale", { Scale = 0.4 })
	local popup = create("Frame", {
		Name = "ComboPopup",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, x, 0.5, 0),
		Size = UDim2.fromOffset(0, mascotSize),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = strip,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 4),
		}),
		pop,
		bubble,
		mascot,
	})
	self.current = popup

	TweenService:Create(pop, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(HOLD_SECONDS, function()
		if self.current ~= popup then
			return
		end
		local out =
			TweenService:Create(pop, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
		out.Completed:Once(function()
			popup:Destroy()
			if self.current == popup then
				self.current = nil
			end
		end)
		out:Play()
	end)
end

-- Paper Stars & Moonlight: stars that fade in over the board and fall slowly as they fade.
function ComboPopup.stars(self: ComboPopup)
	local size = self.area.AbsoluteSize / self.scale
	for index = 1, SPARKLES + 3 do
		local x, y = self.random:NextNumber(0.1, 0.9) * size.X, self.random:NextNumber(0, 0.6) * size.Y
		local star = create("TextLabel", {
			Name = "PaperStar",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextSize = math.floor(self.random:NextNumber(16, 28)),
			TextColor3 = Color3.fromHex(STAR_COLORS[self.random:NextInteger(1, #STAR_COLORS)]),
			TextStrokeColor3 = Color3.fromHex("#a89ae6"),
			TextStrokeTransparency = 0.4,
			TextTransparency = 1,
			Text = STAR_GLYPHS[self.random:NextInteger(1, #STAR_GLYPHS)],
			ZIndex = 19,
			Parent = self.area,
		})
		task.delay((index - 1) * 0.07, function()
			TweenService:Create(star, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
			-- Separate tweens: one tweening the same property as another would cut the fade-in off.
			TweenService:Create(star, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(x + self.random:NextNumber(-14, 14), y + size.Y * 0.3),
				Rotation = self.random:NextNumber(-60, 60),
			}):Play()
			-- Started later rather than with a delay time: a played tween takes its properties at once, even while it waits.
			task.delay(1, function()
				local fade = TweenService:Create(
					star,
					TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ TextTransparency = 1, TextStrokeTransparency = 1 }
				)
				fade.Completed:Once(function()
					star:Destroy()
				end)
				fade:Play()
			end)
		end)
	end
end

-- Sparkles that pop up at random places on the board, spin and vanish; or the stars of `style` (the one worn when nil).
function ComboPopup.sparkle(self: ComboPopup, style: string?)
	if (style or ComboPopup.style) == "paperstars" then
		self:stars()
		return
	end
	local size = self.area.AbsoluteSize / self.scale
	for index = 1, SPARKLES do
		local side = math.floor(self.random:NextNumber(18, 32))
		local spark = create("ImageLabel", {
			Name = "Sparkle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				self.random:NextNumber(0.1, 0.9) * size.X,
				self.random:NextNumber(0.1, 0.9) * size.Y
			),
			Size = UDim2.fromOffset(side, side),
			BackgroundTransparency = 1,
			Image = Theme.Images.Sparkle,
			ZIndex = 19,
			Rotation = self.random:NextNumber(-20, 20),
			Parent = self.area,
		}, { create("UIScale", { Scale = 0 }) })
		local scale = spark:FindFirstChildOfClass("UIScale") :: UIScale
		task.delay((index - 1) * 0.08, function()
			local grow = TweenService:Create(
				scale,
				TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			)
			grow.Completed:Once(function()
				local shrink = TweenService:Create(
					scale,
					TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Scale = 0 }
				)
				shrink.Completed:Once(function()
					spark:Destroy()
				end)
				shrink:Play()
			end)
			grow:Play()
			TweenService:Create(spark, TweenInfo.new(0.6), { Rotation = spark.Rotation + 90 }):Play()
		end)
	end
end

return ComboPopup
