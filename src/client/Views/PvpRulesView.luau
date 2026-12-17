--!strict
-- The PVP rules page (M33): every rule of a match with its number, from PvpTutorial.rules() (so from Config), on a
-- cream card that scrolls, over whatever opened it (the queue screen's Rules, the match pause panel's Rules). Under the
-- rules, the switch for the in-match tips. Closing works by the X button, Escape or Backspace, and the gamepad B button.
-- It only draws and reports presses; PvpTutorialController decides what they mean.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local CARD_WIDTH = 560
local MARGIN = 16 -- kept free around the card
local CLOSE_SIZE = 44
local BUTTON_HEIGHT = 48 + Theme.Spacing.ButtonLip
local OPEN_START_SCALE = 0.94
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

export type Rule = { title: string, text: string }

export type Callbacks = {
	onClose: () -> (),
	onToggleHints: () -> (),
}

local PvpRulesView = {}
PvpRulesView.__index = PvpRulesView

export type PvpRulesView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		card: Frame,
		pop: UIScale,
		list: ScrollingFrame,
		hintsRoot: Frame,
		closeButton: GuiButton,
		callbacks: Callbacks,
		keyConnection: RBXScriptConnection?,
		closedAt: number,
	},
	PvpRulesView
))

local function text(name: string, order: number, font: Font, size: number, color: Color3): TextLabel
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
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
end

function PvpRulesView.new(playerGui: PlayerGui, callbacks: Callbacks): PvpRulesView
	local colors, fonts = Theme.Colors, Theme.Fonts

	local backdrop = create("ScreenGui", {
		Name = "PvpRulesBackdrop",
		DisplayOrder = 23,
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
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it: the dim covers a notch too

	local list = create("ScrollingFrame", {
		Name = "Rules",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 1, -(40 + BUTTON_HEIGHT + 20)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = colors.TextMuted,
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = true, -- a gamepad scrolls it with the stick once selected
	}, {
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }),
		create("UIPadding", { PaddingRight = UDim.new(0, 12) }),
	})

	local hintsRoot = Clay.button({
		name = "Hints",
		text = "Match tips: On",
		style = "secondary",
		order = 3,
		size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
	})

	local closeButton = Clay.iconButton({ name = "Close", image = Theme.Images.Close })
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE)
	closeButton.Position = UDim2.new(1, 10, 0, -6)
	closeButton.ZIndex = 5

	local heading = create("TextLabel", {
		Name = "Heading",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = Theme.TextSize.Title,
		TextColor3 = colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "PVP rules",
	})
	closeButton.Parent = heading

	local pop = create("UIScale", { Name = "Pop" })
	local card = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -2 * MARGIN, 1, -2 * MARGIN),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		pop,
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UISizeConstraint", { MaxSize = Vector2.new(CARD_WIDTH, 720) }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 16),
			PaddingBottom = UDim.new(0, 16),
			PaddingLeft = UDim.new(0, 20),
			PaddingRight = UDim.new(0, 20),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
		heading,
		list,
		hintsRoot,
	})
	local gui = create("ScreenGui", {
		Name = "PvpRules",
		DisplayOrder = 24,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { card })

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		card = card,
		pop = pop,
		list = list,
		hintsRoot = hintsRoot,
		closeButton = closeButton,
		callbacks = callbacks,
		keyConnection = nil,
		closedAt = -math.huge,
	}, PvpRulesView)
	closeButton.Activated:Connect(callbacks.onClose)
	Clay.face(hintsRoot).Activated:Connect(callbacks.onToggleHints)
	backdrop.Parent = playerGui
	gui.Parent = playerGui
	return self
end

-- Fills the page with `rules` (title and text each).
function PvpRulesView.setRules(self: PvpRulesView, rules: { Rule })
	for _, child in self.list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local colors, fonts = Theme.Colors, Theme.Fonts
	for index, rule in rules do
		local title = text("Title", 1, fonts.Title, 18, colors.Text)
		title.Text = rule.title
		local body = text("Text", 2, fonts.Body, 16, colors.TextMuted)
		body.Text = rule.text
		create("Frame", {
			Name = `Rule{index}`,
			LayoutOrder = index,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = self.list,
		}, {
			create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
			title,
			body,
		})
	end
end

-- What the tips switch says: on or off.
function PvpRulesView.setHints(self: PvpRulesView, on: boolean)
	Clay.face(self.hintsRoot).Text = if on then "Match tips: On" else "Match tips: Off"
end

function PvpRulesView.open(self: PvpRulesView)
	self.list.CanvasPosition = Vector2.zero
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	self.pop.Scale = 1
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.list
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self.callbacks.onClose()
			end
		end)
	end
end

function PvpRulesView.close(self: PvpRulesView)
	if not self.gui.Enabled then
		return
	end
	self.closedAt = os.clock()
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
end

-- Open, or closed so recently that the key that closed it may still be heard by the screen under it.
function PvpRulesView.isOpen(self: PvpRulesView): boolean
	return self.gui.Enabled or os.clock() - self.closedAt < 0.2
end

-- For the Studio debug bridge.
function PvpRulesView.describe(self: PvpRulesView): string
	local rules = 0
	for _, child in self.list:GetChildren() do
		if child:IsA("Frame") then
			rules += 1
		end
	end
	return `rules open={self.gui.Enabled} entries={rules} tips="{Clay.face(self.hintsRoot).Text}" card={self.card.AbsoluteSize.X // 1}x{self.card.AbsoluteSize.Y // 1} canvas={self.list.AbsoluteCanvasSize.Y // 1}`
end

return PvpRulesView
