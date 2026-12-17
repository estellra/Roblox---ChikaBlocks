--!strict
-- The popup that offers the Co-op tutorial before a first Co-op game: Play tutorial, Skip, and a "Don't ask again"
-- box. When it comes up on accepting an invitation it says that playing the tutorial declines it. It sits over
-- everything, invitation cards included. Escape, Backspace and the gamepad B button close it without choosing.
-- It only draws and reports presses; CoopController decides what they mean. The PVP tutorial's popup is another one of
-- these with its own title and body (PvpTutorialController).
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local MAX_WIDTH = 360
local MARGIN = 8 -- pixels kept free above and below the panel when it has to shrink
local BUTTON_HEIGHT = 52 + Theme.Spacing.ButtonLip -- the face is above the minimum touch size; the lip comes on top
local CHECK_SIZE = 26
local OPEN_START_SCALE = 0.94
local DEFAULT_TITLE = "New to Co-op?"
local DEFAULT_BODY = "Play the tutorial first (2 min)"
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

export type Request = {
	declines: string?, -- who invited: playing the tutorial declines their invitation
	title: string?, -- default "New to Co-op?"
	body: string?, -- default "Play the tutorial first (2 min)"
	onPlay: (neverAgain: boolean) -> (),
	onSkip: (neverAgain: boolean) -> (),
	onClose: () -> (),
}

local CoopPromptView = {}
CoopPromptView.__index = CoopPromptView

export type CoopPromptView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		panel: Frame,
		pop: UIScale,
		title: TextLabel,
		body: TextLabel,
		note: TextLabel,
		check: TextLabel,
		playFace: TextButton,
		request: Request?,
		neverAgain: boolean,
		keyConnection: RBXScriptConnection?,
		fitting: boolean,
	},
	CoopPromptView
))

-- The Co-op and PVP tutorials each have a popup; one is open at a time (see open).
local shown: CoopPromptView? = nil

local function line(name: string, order: number, value: string, font: Font, size: number, color: Color3): TextLabel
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
		Text = value,
	})
end

-- The panel at its full size, or scaled down to fit a short screen (a phone held sideways).
local function fit(self: CoopPromptView)
	if self.fitting then
		return
	end
	self.fitting = true
	task.defer(function()
		self.fitting = false
		local scale = self.pop.Scale
		local height = self.panel.AbsoluteSize.Y / math.max(scale, 0.01)
		local room = self.gui.AbsoluteSize.Y - 2 * MARGIN
		local wanted = if height > 0 and room > 0 then math.min(1, room / height) else 1
		if math.abs(wanted - scale) > 0.001 then
			self.pop.Scale = wanted
		end
	end)
end

function CoopPromptView.new(playerGui: PlayerGui): CoopPromptView
	local colors, fonts = Theme.Colors, Theme.Fonts

	-- The dimmer covers the whole screen and swallows clicks; the panel sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "CoopPromptBackdrop",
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

	local title = line("Title", 1, DEFAULT_TITLE, fonts.Title, Theme.TextSize.Title, colors.Text)
	local body = line("Body", 2, DEFAULT_BODY, fonts.Body, 18, colors.TextMuted)
	local note = line("Note", 3, "", fonts.Body, 15, colors.Title)

	local playRoot = Clay.button({
		name = "PlayTutorial",
		text = "Play tutorial",
		style = "primary",
		order = 4,
		size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		textSize = Theme.TextSize.Label,
	})
	local skipRoot = Clay.button({
		name = "SkipTutorial",
		text = "Skip",
		style = "secondary",
		order = 5,
		size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		textSize = Theme.TextSize.Label,
	})

	local check = create("TextLabel", {
		Name = "Box",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(CHECK_SIZE, CHECK_SIZE),
		BackgroundColor3 = colors.TraySlot,
		BorderSizePixel = 0,
		FontFace = fonts.Title,
		TextSize = 20,
		TextColor3 = colors.Text,
		Text = "",
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 6) }),
		create("UIStroke", {
			Color = colors.Outline,
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border, -- not the check mark
		}),
	})
	-- The whole row is the checkbox, tall enough for a finger.
	local again = create("TextButton", {
		Name = "DontAskAgain",
		LayoutOrder = 6,
		Size = UDim2.new(1, 0, 0, Theme.MinTouchTarget.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
		check,
		create("TextLabel", {
			Name = "Label",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, CHECK_SIZE),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = fonts.Label,
			TextSize = 16,
			TextColor3 = colors.TextMuted,
			Text = "Don't ask again",
		}),
	})

	local pop = create("UIScale", {})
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
		create("UISizeConstraint", { MaxSize = Vector2.new(MAX_WIDTH, math.huge) }),
		pop,
		create("UIPadding", {
			PaddingTop = UDim.new(0, 20),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 20),
			PaddingRight = UDim.new(0, 20),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
		title,
		body,
		note,
		playRoot,
		skipRoot,
		again,
	})
	local gui = create("ScreenGui", {
		Name = "CoopPrompt",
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
		pop = pop,
		title = title,
		body = body,
		note = note,
		check = check,
		playFace = Clay.face(playRoot),
		request = nil,
		neverAgain = false,
		keyConnection = nil,
		fitting = false,
	}, CoopPromptView)

	self.playFace.Activated:Connect(function()
		self:press("play")
	end)
	Clay.face(skipRoot).Activated:Connect(function()
		self:press("skip")
	end)
	again.Activated:Connect(function()
		self:press("again")
	end)
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(self)
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(self)
	end)

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	return self
end

function CoopPromptView.open(self: CoopPromptView, request: Request)
	local other = shown
	if other and other ~= self and other:isOpen() then
		other:press("close") -- the newer question replaces it, as if the player had closed it
	end
	shown = self
	self.request = request
	self.title.Text = request.title or DEFAULT_TITLE
	self.body.Text = request.body or DEFAULT_BODY
	self.neverAgain = false
	self.check.Text = ""
	self.note.Text = if request.declines then `Playing the tutorial declines {request.declines}'s invite.` else ""
	self.note.Visible = request.declines ~= nil
	self.pop.Scale = 1
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	task.delay(Theme.Motion.Panel, function()
		fit(self) -- once the pop has settled at 1
	end)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.playFace
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self:press("close")
			end
		end)
	end
end

function CoopPromptView.close(self: CoopPromptView)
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

-- What a button does (also what the Studio debug bridge presses): "again" ticks the box; the others close the popup
-- and report the choice.
function CoopPromptView.press(self: CoopPromptView, button: "play" | "skip" | "again" | "close")
	local request = self.request
	if not request then
		return
	end
	if button == "again" then
		self.neverAgain = not self.neverAgain
		self.check.Text = if self.neverAgain then "✓" else ""
		return
	end
	local neverAgain = self.neverAgain
	self:close()
	if button == "play" then
		request.onPlay(neverAgain)
	elseif button == "skip" then
		request.onSkip(neverAgain)
	else
		request.onClose()
	end
end

function CoopPromptView.isOpen(self: CoopPromptView): boolean
	return self.gui.Enabled
end

-- For the Studio debug bridge.
function CoopPromptView.describe(self: CoopPromptView): string
	if not self:isOpen() then
		return "no popup"
	end
	return `popup note="{self.note.Text}" dontAskAgain={self.neverAgain} size={self.panel.AbsoluteSize.X // 1}x{self.panel.AbsoluteSize.Y // 1}`
end

return CoopPromptView
