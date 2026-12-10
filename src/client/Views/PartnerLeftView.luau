--!strict
-- The card over a Co-op run when the partner has gone: "Mochi left" (they left the room) or "Mochi lost connection"
-- (Roblox took them off the server), with both players' avatars, the Co-op score that stays locked, and Continue solo /
-- Back to menu. There is no waiting and no rejoin: the pieces are already all the player's when it opens. Upright
-- screens stack it; sideways ones put the avatars beside the title and the buttons side by side, and it shrinks to fit a
-- short screen. Escape, Backspace and the gamepad B button mean Continue solo. It only draws and reports presses;
-- CoopRunController decides what they mean.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Clay = require("./Clay")
local Format = require("./Format")
local Theme = require("./Theme")
local create = require("./Create")

local UPRIGHT_WIDTH, SIDEWAYS_WIDTH = 448, 620
local MARGIN = 8 -- pixels kept free above and below the panel when it has to shrink
local BUTTON_HEIGHT = 52 + Theme.Spacing.ButtonLip
local YOU_SIZE, PARTNER_SIZE, BADGE_SIZE = 64, 88, 36
local FACES_WIDTH = YOU_SIZE + PARTNER_SIZE - 16 -- the partner's circle covers a little of the player's
local HEAD_GAP = 20
local OPEN_START_SCALE = 0.94
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

export type How = "left" | "lost"

export type Request = {
	how: How,
	you: { name: string, userId: number? },
	partner: { name: string, userId: number? },
	countedScore: number, -- the Co-op score as it stays from now on
	onSolo: () -> (),
	onMenu: () -> (),
}

local PartnerLeftView = {}
PartnerLeftView.__index = PartnerLeftView

type Face = { circle: Frame, avatar: ImageLabel, initial: TextLabel }

export type PartnerLeftView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		panel: Frame,
		width: UISizeConstraint,
		pop: UIScale,
		head: Frame,
		headLayout: UIListLayout,
		words: Frame,
		title: TextLabel,
		body: TextLabel,
		chip: TextLabel,
		buttonsLayout: UIListLayout,
		soloRoot: Frame,
		menuRoot: Frame,
		soloFace: TextButton,
		you: Face,
		partner: Face,
		badge: Frame,
		badgeIcon: ImageLabel,
		badgeMark: TextLabel,
		request: Request?,
		keyConnection: RBXScriptConnection?,
		fitting: boolean,
	},
	PartnerLeftView
))

local function line(name: string, order: number, font: Font, size: number, color: Color3): TextLabel
	return create("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		Text = "",
	})
end

-- A round avatar with an initial under it, for a player with none (Blocky).
local function face(name: string, size: number, color: Color3, position: UDim2, z: number): Face
	local colors = Theme.Colors
	local initial = create("TextLabel", {
		Name = "Initial",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Title,
		TextSize = math.floor(size * 0.45),
		TextColor3 = colors.Text,
		ZIndex = z,
		Text = "",
	})
	local avatar = create("ImageLabel", {
		Name = "Avatar",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = z,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local circle = create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0, 1),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = z,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		initial,
		avatar,
	})
	return { circle = circle, avatar = avatar, initial = initial }
end

local function paint(target: Face, name: string, userId: number?)
	target.avatar.Image = Format.headshot(userId)
	target.initial.Text = string.upper(string.sub(name, 1, 1))
	target.initial.Visible = target.avatar.Image == ""
end

-- Upright: everything stacked and centred. Sideways: avatars beside the words, buttons side by side.
local function layOut(self: PartnerLeftView)
	local size = self.gui.AbsoluteSize
	local sideways = size.X > size.Y
	self.width.MaxSize = Vector2.new(if sideways then SIDEWAYS_WIDTH else UPRIGHT_WIDTH, math.huge)
	self.headLayout.FillDirection = if sideways then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	self.words.Size = if sideways then UDim2.new(1, -(FACES_WIDTH + HEAD_GAP), 0, 0) else UDim2.fromScale(1, 0)
	local align = if sideways then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	self.title.TextXAlignment = align
	self.body.TextXAlignment = align
	self.buttonsLayout.FillDirection = if sideways then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	-- Sideways, Back to menu comes first and Continue solo, the bigger one, last.
	self.menuRoot.LayoutOrder = if sideways then 1 else 2
	self.soloRoot.LayoutOrder = if sideways then 2 else 1
	self.menuRoot.Size = if sideways then UDim2.new(0.42, -8, 0, BUTTON_HEIGHT) else UDim2.new(1, 0, 0, BUTTON_HEIGHT)
	self.soloRoot.Size = if sideways then UDim2.new(0.58, -8, 0, BUTTON_HEIGHT) else UDim2.new(1, 0, 0, BUTTON_HEIGHT)
end

-- The panel at its full size, or scaled down to fit a short screen (a phone held sideways).
local function fit(self: PartnerLeftView)
	if self.fitting then
		return
	end
	self.fitting = true
	task.defer(function()
		self.fitting = false
		layOut(self)
		local scale = self.pop.Scale
		local height = self.panel.AbsoluteSize.Y / math.max(scale, 0.01)
		local room = self.gui.AbsoluteSize.Y - 2 * MARGIN
		local wanted = if height > 0 and room > 0 then math.min(1, room / height) else 1
		if math.abs(wanted - scale) > 0.001 then
			self.pop.Scale = wanted
		end
	end)
end

function PartnerLeftView.new(playerGui: PlayerGui): PartnerLeftView
	local colors, fonts = Theme.Colors, Theme.Fonts

	-- The dimmer covers the whole screen and swallows clicks; the panel sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "PartnerLeftBackdrop",
		DisplayOrder = 21,
		ResetOnSpawn = false,
		Enabled = false,
	}, {
		create("Frame", {
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = colors.Overlay,
			BackgroundTransparency = Theme.Transparency.Overlay,
			BorderSizePixel = 0,
			Active = true,
		}),
	})
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	local you = face("You", YOU_SIZE, colors.Button, UDim2.fromScale(0, 1), 1)
	local partner = face("Partner", PARTNER_SIZE, colors.MedalSilver, UDim2.new(0, YOU_SIZE - 16, 1, 0), 2)
	partner.avatar.ImageTransparency = 0.45 -- greyed out: they are gone
	partner.initial.TextTransparency = 0.45
	local badgeIcon = create("ImageLabel", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.6, 0.6),
		BackgroundTransparency = 1,
		Image = Theme.Images.Home,
		ZIndex = 4,
	})
	local badgeMark = create("TextLabel", {
		Name = "Mark",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 22,
		TextColor3 = colors.Text,
		Text = "!",
		ZIndex = 4,
	})
	local badge = create("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 4, 1, 2),
		Size = UDim2.fromOffset(BADGE_SIZE, BADGE_SIZE),
		BorderSizePixel = 0,
		ZIndex = 3,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		badgeIcon,
		badgeMark,
	})
	badge.Parent = partner.circle
	local faces = create("Frame", {
		Name = "Faces",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(FACES_WIDTH, PARTNER_SIZE),
		BackgroundTransparency = 1,
	}, { you.circle, partner.circle })

	local title = line("Title", 1, fonts.Title, Theme.TextSize.Title, colors.Text)
	local body = line("Body", 2, fonts.Body, 18, colors.TextMuted)
	body.Text = "Your score no longer counts for Co-op from here."
	local words = create("Frame", {
		Name = "Words",
		LayoutOrder = 2,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		title,
		body,
	})
	local headLayout = create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, HEAD_GAP),
	})
	local head = create("Frame", {
		Name = "Head",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, { headLayout, faces, words })

	-- The score that stays: a lavender chip edged in the title purple.
	local chip = create("TextLabel", {
		Name = "Locked",
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = colors.Lavender,
		BorderSizePixel = 0,
		FontFace = fonts.Label,
		TextSize = 17,
		TextColor3 = colors.Text,
		RichText = true,
		Text = "",
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 16) }),
		create("UIStroke", {
			Color = colors.Title,
			Thickness = Theme.Stroke.Pill,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
		}),
	})
	local hint = line("Hint", 3, fonts.Body, 15, colors.TextMuted)
	hint.Text = "Play on solo and all 4 pieces are yours."

	local soloRoot = Clay.button({ name = "ContinueSolo", text = "Continue solo", style = "primary" })
	local menuRoot = Clay.button({ name = "BackToMenu", text = "Back to menu", style = "secondary" })
	local buttonsLayout = create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 16),
	})
	local buttons = create("Frame", {
		Name = "Buttons",
		LayoutOrder = 4,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, { buttonsLayout, soloRoot, menuRoot })

	local pop = create("UIScale", {})
	local width = create("UISizeConstraint", { MaxSize = Vector2.new(UPRIGHT_WIDTH, math.huge) })
	local panel = create("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		width,
		pop,
		create("UIPadding", {
			PaddingTop = UDim.new(0, 26),
			PaddingBottom = UDim.new(0, 22),
			PaddingLeft = UDim.new(0, 26),
			PaddingRight = UDim.new(0, 26),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
		}),
		head,
		chip,
		hint,
		buttons,
	})
	local gui = create("ScreenGui", {
		Name = "PartnerLeft",
		DisplayOrder = 22,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { panel })

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		panel = panel,
		width = width,
		pop = pop,
		head = head,
		headLayout = headLayout,
		words = words,
		title = title,
		body = body,
		chip = chip,
		buttonsLayout = buttonsLayout,
		soloRoot = soloRoot,
		menuRoot = menuRoot,
		soloFace = Clay.face(soloRoot),
		you = you,
		partner = partner,
		badge = badge,
		badgeIcon = badgeIcon,
		badgeMark = badgeMark,
		request = nil,
		keyConnection = nil,
		fitting = false,
	}, PartnerLeftView)

	self.soloFace.Activated:Connect(function()
		self:press("solo")
	end)
	Clay.face(menuRoot).Activated:Connect(function()
		self:press("menu")
	end)
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(self)
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(self)
	end)
	layOut(self)

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	return self
end

function PartnerLeftView.open(self: PartnerLeftView, request: Request)
	self.request = request
	local lost = request.how == "lost"
	self.title.Text = if lost then `{request.partner.name} lost connection` else `{request.partner.name} left`
	self.chip.Text = `Co-op score locked at <b>{Format.withCommas(request.countedScore)}</b>`
	paint(self.you, request.you.name, request.you.userId)
	paint(self.partner, request.partner.name, request.partner.userId)
	-- Gold with the home icon: they went back to the menu. Coral with "!": the connection went.
	self.badge.BackgroundColor3 = if lost then Theme.Colors.Pieces[8] else Theme.Colors.Reward
	self.badgeIcon.Visible = not lost
	self.badgeMark.Visible = lost
	layOut(self)
	self.pop.Scale = 1
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	task.delay(Theme.Motion.Panel, function()
		fit(self) -- once the pop has settled at 1
	end)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.soloFace
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self:press("solo")
			end
		end)
	end
end

function PartnerLeftView.close(self: PartnerLeftView)
	self.request = nil
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

-- What a button does (also what the Studio debug bridge presses): closes the card and reports the choice.
function PartnerLeftView.press(self: PartnerLeftView, button: "solo" | "menu")
	local request = self.request
	if not request then
		return
	end
	self:close()
	if button == "solo" then
		request.onSolo()
	else
		request.onMenu()
	end
end

function PartnerLeftView.isOpen(self: PartnerLeftView): boolean
	return self.gui.Enabled
end

-- For the Studio debug bridge.
function PartnerLeftView.describe(self: PartnerLeftView): string
	if not self:isOpen() then
		return "closed"
	end
	return `"{self.title.Text}" scale={math.floor(self.pop.Scale * 100) / 100} size={self.panel.AbsoluteSize.X // 1}x{self.panel.AbsoluteSize.Y // 1}`
end

return PartnerLeftView
