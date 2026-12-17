--!strict
-- The mockups' "clay" look, built from plain UI objects so it needs no images:
--   button  a chunky outlined button with a colored lip under it that it sinks into when pressed
--   sky     the pastel sky gradient with soft clouds, behind every screen
-- Colors, radii and sizes all come from Theme.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Audio = require("../Util/Audio")
local Theme = require("./Theme")
local create = require("./Create")

export type ButtonStyle = "primary" | "secondary" | "reward"

type ButtonColors = { face: Color3, lip: Color3, text: Color3 }
-- Colors that replace a button's style (Clay.setColors), outline included; weak, so they go with the button.
export type CustomColors = { face: Color3, lip: Color3, text: Color3, outline: Color3 }
local custom: { [Frame]: CustomColors } = setmetatable({}, { __mode = "k" }) :: any

local Clay = {}

local function colorsOf(style: ButtonStyle): ButtonColors
	local colors = Theme.Colors
	if style == "secondary" then
		return { face = colors.ButtonSecondary, lip = colors.ButtonSecondaryShadow, text = colors.ButtonSecondaryText }
	elseif style == "reward" then
		return { face = colors.Reward, lip = colors.RewardShadow, text = colors.RewardText }
	end
	return { face = colors.Button, lip = colors.ButtonShadow, text = colors.ButtonText }
end

-- Quick going down, springy coming back up.
local function pressInfo(down: boolean): TweenInfo
	return if down
		then TweenInfo.new(Theme.Motion.ButtonPress, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		else TweenInfo.new(Theme.Motion.ButtonRelease, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function rounded(radius: UDim): UICorner
	return create("UICorner", { CornerRadius = radius })
end

local function outline(thickness: number): UIStroke
	return create("UIStroke", {
		Color = Theme.Colors.Outline,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

export type ButtonProps = {
	name: string,
	text: string,
	style: ButtonStyle,
	order: number?,
	size: UDim2?, -- the whole button; its height includes the lip (default: full width, 56 + lip)
	textSize: number?,
}

-- A button made of a root Frame (what layouts see) holding the lip and the "Face" TextButton (what people
-- press: connect to Activated, set Text, select it for gamepads). Use Clay.face() to reach the face.
function Clay.button(props: ButtonProps): Frame
	local lip = Theme.Spacing.ButtonLip
	local style = colorsOf(props.style)
	local radius = Theme.Radius.Button
	local stroke = Theme.Stroke.Button

	local lipFrame = create("Frame", {
		Name = "Lip",
		Position = UDim2.fromOffset(0, lip),
		Size = UDim2.new(1, 0, 1, -lip),
		BackgroundColor3 = style.lip,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, { rounded(radius), outline(stroke) })
	local face = create("TextButton", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -lip),
		BackgroundColor3 = style.face,
		BorderSizePixel = 0,
		AutoButtonColor = false, -- the press animation below is the feedback
		FontFace = Theme.Fonts.Title,
		TextSize = props.textSize or Theme.TextSize.Button,
		TextColor3 = style.text,
		Text = props.text,
		ZIndex = 2,
	}, { rounded(radius), outline(stroke) })
	local root = create("Frame", {
		Name = props.name,
		LayoutOrder = props.order or 0,
		Size = props.size or UDim2.new(1, 0, 0, 56 + lip),
		BackgroundTransparency = 1,
	}, {
		lipFrame,
		face,
		create("UISizeConstraint", {
			MinSize = Vector2.new(Theme.MinTouchTarget.X, Theme.MinTouchTarget.Y + lip),
		}),
	})
	root:SetAttribute("Style", props.style)

	-- Pressing sinks the face onto its lip (all but two pixels of it); letting go springs it back.
	local function sink(down: boolean)
		TweenService:Create(face, pressInfo(down), { Position = UDim2.fromOffset(0, if down then lip - 2 else 0) })
			:Play()
	end
	face.MouseButton1Down:Connect(function()
		sink(true)
	end)
	face.MouseButton1Up:Connect(function()
		sink(false)
	end)
	face.MouseLeave:Connect(function()
		sink(false)
	end)
	face.Activated:Connect(function() -- not while disabled: Clay.setEnabled clears Active, which stops Activated
		Audio.play("click")
	end)
	return root
end

-- Starts `scale` at `from` and settles it at full size with a small overshoot: how things arrive on screen.
function Clay.popIn(scale: UIScale, from: number, seconds: number)
	if GuiService.ReducedMotionEnabled then -- the player's Reduce Motion setting: panels appear in place
		scale.Scale = 1
		return
	end
	scale.Scale = from
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(scale, info, { Scale = 1 }):Play()
end

function Clay.face(button: Frame): TextButton
	return button:FindFirstChild("Face") :: TextButton
end

-- Paints a button from its style, or from the disabled look while it can't be pressed.
local function paint(button: Frame)
	local disabled = button:GetAttribute("Disabled") == true
	local theme = Theme.Colors
	local own = custom[button]
	local colors: ButtonColors = if disabled
		then { face = theme.ButtonDisabled, lip = theme.ButtonDisabledShadow, text = theme.ButtonDisabledText }
		else own or colorsOf((button:GetAttribute("Style") :: ButtonStyle?) or "primary")
	local outlineColor = if disabled then theme.ButtonDisabledOutline elseif own then own.outline else theme.Outline
	local face = Clay.face(button)
	local lip = button:FindFirstChild("Lip") :: Frame
	face.BackgroundColor3 = colors.face
	face.TextColor3 = colors.text
	lip.BackgroundColor3 = colors.lip
	for _, part in { face, lip } do
		local stroke = part:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = outlineColor
		end
	end
end

-- Re-colors a button, e.g. a tab that is now selected.
function Clay.setStyle(button: Frame, style: ButtonStyle)
	button:SetAttribute("Style", style)
	paint(button)
end

-- Colors a button with `colors` instead of its style (the Keepsake Menu's night palette); nil goes back to the style.
-- The disabled look still wins while it can't be pressed.
function Clay.setColors(button: Frame, colors: CustomColors?)
	custom[button] = colors
	paint(button)
end

-- A button that can't be pressed right now shows pale with grey text (the mockups' unavailable buttons) and
-- ignores presses and the gamepad's selection; enabled again it goes back to its style.
function Clay.setEnabled(button: Frame, enabled: boolean)
	local face = Clay.face(button)
	face.Active = enabled
	face.Selectable = enabled
	button:SetAttribute("Disabled", not enabled)
	paint(button)
end

export type PillProps = {
	name: string,
	text: string,
	icon: string?, -- image shown before the text
	style: ("panel" | "reward")?,
	order: number?,
}

-- A small rounded label with an outline (the Best and Combo pills): grows with its text.
function Clay.pill(props: PillProps): Frame
	local colors = Theme.Colors
	local children: { Instance } = {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		outline(Theme.Stroke.Pill),
		create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	}
	if props.icon then
		table.insert(
			children,
			create("ImageLabel", {
				Name = "Icon",
				LayoutOrder = 1,
				Size = UDim2.fromOffset(18, 18),
				BackgroundTransparency = 1,
				Image = props.icon,
			})
		)
	end
	table.insert(
		children,
		create("TextLabel", {
			Name = "Text",
			LayoutOrder = 2,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Label,
			TextSize = 15,
			TextColor3 = colors.Text,
			Text = props.text,
		})
	)
	return create("Frame", {
		Name = props.name,
		LayoutOrder = props.order or 0,
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = if props.style == "reward" then colors.Reward else colors.Panel,
		BorderSizePixel = 0,
	}, children)
end

function Clay.pillLabel(pill: Frame): TextLabel
	return pill:FindFirstChild("Text") :: TextLabel
end

-- Resizes a pill (32 px high by default); its text and icon follow.
function Clay.setPillHeight(pill: Frame, height: number)
	pill.Size = UDim2.fromOffset(0, height)
	Clay.pillLabel(pill).TextSize = math.floor(height * 0.47)
	local icon = pill:FindFirstChild("Icon") :: ImageLabel?
	if icon then
		icon.Size = UDim2.fromOffset(math.floor(height * 0.56), math.floor(height * 0.56))
	end
end

export type IconButtonProps = { name: string, image: string?, text: string?, order: number? }

-- The icon of an icon button: an image, or a short text such as "?".
local function iconOf(props: IconButtonProps): GuiObject
	if props.text then
		return create("TextLabel", {
			Name = "Icon",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextSize = 28,
			TextColor3 = Theme.Colors.Text,
			Text = props.text,
		})
	end
	return create("ImageLabel", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = props.image or "",
	})
end

-- A round button with an icon (pause, settings...): a cream disc with an outline that shrinks slightly when
-- pressed. Square, 52 px by default; size it from outside (the aspect ratio keeps it round).
function Clay.iconButton(props: IconButtonProps): TextButton
	local pressScale = create("UIScale", { Scale = 1 })
	local button = create("TextButton", {
		Name = props.name,
		LayoutOrder = props.order or 0,
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		outline(Theme.Stroke.Button),
		create("UIAspectRatioConstraint", { AspectRatio = 1 }),
		pressScale,
		iconOf(props),
	})
	local function press(down: boolean)
		TweenService:Create(pressScale, pressInfo(down), { Scale = if down then 0.92 else 1 }):Play()
	end
	button.MouseButton1Down:Connect(function()
		press(true)
	end)
	button.MouseButton1Up:Connect(function()
		press(false)
	end)
	button.MouseLeave:Connect(function()
		press(false)
	end)
	button.Activated:Connect(function()
		Audio.play("click")
	end)
	return button
end

-- A cloud: a flat base with two bumps, all one solid color (a faded one would show where the bumps overlap). `width`
-- and the position are shares of the parent; the height follows.
function Clay.cloud(width: number, x: number, y: number): Frame
	local function blob(position: UDim2, size: UDim2): Frame
		return create("Frame", {
			Position = position,
			Size = size,
			BackgroundColor3 = Theme.Colors.Cloud,
			BorderSizePixel = 0,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	return create("Frame", {
		Name = "Cloud",
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(width, 1), -- the aspect ratio below fits it within this: width decides, height follows
		BackgroundTransparency = 1,
	}, {
		create("UIAspectRatioConstraint", { AspectRatio = 1 / 0.45, DominantAxis = Enum.DominantAxis.Width }),
		blob(UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.6)),
		blob(UDim2.fromScale(0.17, 0.05), UDim2.fromScale(0.36, 0.8)),
		blob(UDim2.fromScale(0.42, 0), UDim2.fromScale(0.42, 0.95)),
	})
end

-- Full-screen sky: gradient from Background to SkyBottom with clouds in the corners. With `swallowClicks`
-- nothing underneath reacts to clicks on it.
function Clay.sky(name: string, swallowClicks: boolean?): Frame
	return create("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1), -- the gradient supplies the colors
		BorderSizePixel = 0,
		Active = swallowClicks == true,
	}, {
		create("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Theme.Colors.Background, Theme.Colors.SkyBottom),
		}),
		Clay.cloud(0.18, 0.03, 0.1),
		Clay.cloud(0.13, 0.8, 0.08),
		Clay.cloud(0.16, 0.72, 0.8),
		Clay.cloud(0.12, 0.3, 0.84),
	})
end

return Clay
