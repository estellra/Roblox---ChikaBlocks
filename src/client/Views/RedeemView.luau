--!strict
-- Enter code screen over the menu (layers in assets/redeem/): the "ENTER CODE" art (title, mascot, input bar,
-- Submit, sparkles and clouds), and under it a line that says what happened, or a card with what the code gave.
-- The art is the mockup's layers, placed by their pixels in it (ART) and scaled together. It only draws what
-- RedeemController hands it; Submit calls `onSubmit(code)`. Closing works by the X button, Escape and gamepad B.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local Clay = require("./Clay")
local RedeemCodes = require(ReplicatedStorage.Shared.RedeemCodes)
local Theme = require("./Theme")
local create = require("./Create")

-- The mockup's pixels around every layer; each layer below is placed by its own pixels in the same picture.
local ART = { x = 358, y = 346, w = 1290, h = 405 }
local ART_MAX_WIDTH = 900
local STATUS_ROOM = 190 -- height kept under the art for the reward card
local CLOSE_SIZE = 44
local MASCOT_HOME = UDim2.fromScale((474 - ART.x) / ART.w, (346 - ART.y) / ART.h) -- where place() puts it
local OPEN_START_SCALE = 0.94

local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.ButtonB] = true,
}

local IDLE_TEXT = "Enter a code to claim rewards!"
local MESSAGES: { [string]: string } = {
	invalid = "Hmm, that code doesn't exist. Check the spelling?",
	used = "You've already claimed this one.",
	expired = "This code has expired. Watch for the next one!",
	unavailable = "Still loading your save. Try again in a moment.",
}
local REWARD_NAMES: { [string]: string } = { exp = "EXP", rotations = "Rotations", revive = "Revives" }
-- An ARG code's answer (MOCKUP_CH05 A3): a light violet mist, the art a little cooler, a smoky violet ring, dust rising.
local ECHO_MIST = Color3.fromHex("#221830")
local ECHO_MIST_TRANSPARENCY = 0.78
local ECHO_TINT = Color3.fromHex("#e2dbef") -- the art's layers, a little less saturated
local ECHO_RING = Color3.fromHex("#a795d4")
local ECHO_DUST = { "#f7b6cf", "#c9b6f2", "#9fd8ff", "#fff1b8" }
local DUST_COUNT = 7

local RedeemView = {}
RedeemView.__index = RedeemView

export type RedeemView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		column: Frame,
		art: Frame,
		input: TextBox,
		submit: ImageButton,
		ring: Frame,
		ringStroke: UIStroke,
		mascot: ImageLabel,
		mist: Frame,
		tinted: { ImageLabel }, -- the art's layers cooled by an ARG code (not Submit, which refreshSubmit tints)
		note: TextLabel,
		noteStroke: UIStroke,
		noteLimit: UISizeConstraint,
		card: Frame,
		cardStroke: UIStroke,
		cardLabel: TextLabel,
		cardTitle: TextLabel,
		cardLine: TextLabel,
		rewards: Frame,
		pop: UIScale,
		busy: boolean,
		onClose: () -> (),
		onSubmit: (code: string) -> (),
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
	},
	RedeemView
))

-- A layer's place in the art from its pixels in the mockup.
local function place(instance: GuiObject, x: number, y: number, w: number, h: number, z: number)
	instance.Position = UDim2.fromScale((x - ART.x) / ART.w, (y - ART.y) / ART.h)
	instance.Size = UDim2.fromScale(w / ART.w, h / ART.h)
	instance.ZIndex = z
end

local function image(name: string, id: string, x: number, y: number, w: number, h: number, z: number): ImageLabel
	local label = create("ImageLabel", { Name = name, BackgroundTransparency = 1, Image = id })
	place(label, x, y, w, h, z)
	return label
end

local function text(name: string, font: Font, size: number, color: Color3, order: number): TextLabel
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

function RedeemView.new(playerGui: PlayerGui, onClose: () -> (), onSubmit: (code: string) -> ()): RedeemView
	local colors, fonts, images = Theme.Colors, Theme.Fonts, Theme.Images

	local backdrop = create("ScreenGui", {
		Name = "RedeemBackdrop",
		DisplayOrder = 12,
		ResetOnSpawn = false,
		Enabled = false,
	}, {
		Clay.sky("Fill", true),
		create("Frame", {
			Name = "Mist",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = ECHO_MIST,
			BackgroundTransparency = ECHO_MIST_TRANSPARENCY,
			BorderSizePixel = 0,
			ZIndex = 2,
			Visible = false,
		}),
	})
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	-- The input bar, with a real text box over the field (it hides the placeholder drawn in the picture) and a
	-- ring over the field's edge that turns red, green or purple with the answer.
	local ringStroke = create("UIStroke", { Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local ring = create("Frame", { Name = "Ring", BackgroundTransparency = 1, Visible = false }, {
		create("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
		ringStroke,
	})
	place(ring, 445, 548, 813, 134, 2)
	local input = create("TextBox", {
		Name = "Code",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = fonts.Title,
		TextColor3 = colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = "Type code here...",
		PlaceholderColor3 = Color3.fromHex("#a597b0"),
		Text = "",
	})
	place(input, 560, 566, 672, 102, 2)
	local submit = create("ImageButton", {
		Name = "Submit",
		BackgroundTransparency = 1,
		Image = images.RedeemSubmit,
	})
	place(submit, 1280, 548, 279, 136, 3)
	local mascot = image("Mascot", images.RedeemMascot, 474, 346, 203, 195, 5)

	local art = create("Frame", {
		Name = "Art",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(ART_MAX_WIDTH, ART_MAX_WIDTH * ART.h / ART.w), -- set by layout()
		BackgroundTransparency = 1,
	}, {
		image("Bar", images.RedeemBar, 413, 516, 1174, 208, 1),
		ring,
		input,
		submit,
		image("DecorLeft", images.RedeemDecorLeft, 358, 453, 383, 298, 4),
		image("DecorRight", images.RedeemDecorRight, 1258, 403, 390, 345, 4),
		mascot,
		image("Title", images.RedeemTitle, 709, 403, 601, 91, 5),
	})

	-- Under the art: one line (what to do, or what went wrong) or a card with what the code gave.
	local noteStroke = create("UIStroke", {
		Thickness = Theme.Stroke.Button,
		Color = colors.RankDown,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, -- around the pill, not the letters
		Enabled = false,
	})
	local noteLimit = create("UISizeConstraint") -- as wide as the column at most, so a long line wraps (see layout)
	local note = create("TextLabel", {
		Name = "Note",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = colors.Panel,
		BackgroundTransparency = 1,
		FontFace = fonts.Title,
		TextSize = 20,
		TextColor3 = colors.Text,
		TextWrapped = true,
		Text = IDLE_TEXT,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		noteLimit,
		create("UIPadding", {
			PaddingLeft = UDim.new(0, 18),
			PaddingRight = UDim.new(0, 18),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
		}),
		noteStroke,
	})

	local cardStroke = create("UIStroke", { Thickness = Theme.Stroke.Panel, Color = colors.Outline })
	local cardLabel = text("Label", fonts.Label, 13, colors.Title, 1)
	local cardTitle = text("Title", fonts.Title, 24, colors.Text, 2)
	local cardLine = text("Line", fonts.Body, 15, colors.TextMuted, 3)
	local rewards = create("Frame", {
		Name = "Rewards",
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	})
	local card = create("Frame", {
		Name = "Card",
		LayoutOrder = 3,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
		Visible = false,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		cardStroke,
		create("UISizeConstraint", { MaxSize = Vector2.new(620, math.huge) }),
		create("UIPadding", {
			PaddingLeft = UDim.new(0, 18),
			PaddingRight = UDim.new(0, 18),
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 14),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
		cardLabel,
		cardTitle,
		cardLine,
		rewards,
	})

	local pop = create("UIScale", { Name = "Pop" })
	local column = create("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(ART_MAX_WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
		}),
		pop,
		art,
		note,
		card,
	})

	local closeButton = Clay.iconButton({ name = "Close", image = images.Close })
	closeButton.Position = UDim2.fromOffset(12, 12)
	closeButton.Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE)
	local content = create("Frame", {
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, { column, closeButton })
	local gui = create("ScreenGui", {
		Name = "Redeem",
		DisplayOrder = 13,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = false,
	}, { content })

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		column = column,
		art = art,
		input = input,
		submit = submit,
		ring = ring,
		ringStroke = ringStroke,
		mascot = mascot,
		mist = backdrop:FindFirstChild("Mist") :: Frame,
		tinted = {},
		note = note,
		noteStroke = noteStroke,
		noteLimit = noteLimit,
		card = card,
		cardStroke = cardStroke,
		cardLabel = cardLabel,
		cardTitle = cardTitle,
		cardLine = cardLine,
		rewards = rewards,
		pop = pop,
		busy = false,
		onClose = onClose,
		onSubmit = onSubmit,
		keyConnection = nil,
		connections = {},
	}, RedeemView)

	for _, child in art:GetChildren() do
		if child:IsA("ImageLabel") then
			table.insert(self.tinted, child)
		end
	end

	local function trySubmit()
		if not self.busy and input.Text ~= "" then
			self.onSubmit(input.Text)
		end
	end
	table.insert(self.connections, closeButton.Activated:Connect(onClose))
	table.insert(self.connections, submit.Activated:Connect(trySubmit))
	table.insert(
		self.connections,
		input.FocusLost:Connect(function(enterPressed: boolean)
			if enterPressed then
				trySubmit()
			end
		end)
	)
	-- Typing keeps the box to what a code can be, and takes back the last answer.
	table.insert(
		self.connections,
		input:GetPropertyChangedSignal("Text"):Connect(function()
			local cleaned = RedeemCodes.clean(input.Text)
			if cleaned ~= input.Text then
				input.Text = cleaned
				input.CursorPosition = #cleaned + 1
				return
			end
			if not self.busy then
				self:showIdle()
			end
			self:refreshSubmit()
		end)
	)
	table.insert(
		self.connections,
		content:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:layout()
		end)
	)
	table.insert(
		self.connections,
		art:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			input.TextSize = math.max(math.floor(art.AbsoluteSize.Y * 0.16), 14)
		end)
	)

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	self:refreshSubmit()
	return self
end

-- As wide as the screen allows, leaving room under the art for the reward card.
function RedeemView.layout(self: RedeemView)
	local size = (self.gui:FindFirstChild("Content") :: Frame).AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local width = math.max(math.min(size.X * 0.92, (size.Y - STATUS_ROOM) * ART.w / ART.h, ART_MAX_WIDTH), 280)
	self.column.Size = UDim2.fromOffset(width, 0)
	self.art.Size = UDim2.fromOffset(width, math.floor(width * ART.h / ART.w))
	self.noteLimit.MaxSize = Vector2.new(width, math.huge)
end

function RedeemView.refreshSubmit(self: RedeemView)
	local off = self.busy or self.input.Text == ""
	self.submit.ImageTransparency = if off then 0.35 else 0
	self.submit.ImageColor3 = if off then Color3.fromRGB(200, 200, 200) else Color3.new(1, 1, 1)
end

-- The ARG code's look on (an answer from someone else) or off.
local function setEcho(self: RedeemView, on: boolean)
	self.mist.Visible = on
	for _, layer in self.tinted do
		layer.ImageColor3 = if on then ECHO_TINT else Color3.new(1, 1, 1)
	end
	self.input.BackgroundColor3 = if on then ECHO_TINT else Color3.new(1, 1, 1)
end

local function setNote(self: RedeemView, message: string, isError: boolean, echo: boolean?)
	setEcho(self, echo == true)
	self.card.Visible = false
	self.note.Visible = true
	self.note.Text = message
	self.note.TextColor3 = if isError
		then Theme.Colors.RankDown
		elseif echo then Color3.fromHex("#52436b")
		else Theme.Colors.Text
	self.note.BackgroundColor3 = if echo then Color3.fromHex("#f4effa") else Theme.Colors.Panel
	self.note.BackgroundTransparency = if isError or echo then 0 else 1
	self.noteStroke.Enabled = isError or echo == true
	self.noteStroke.Color = if echo then Color3.fromHex("#c9b6f2") else Theme.Colors.RankDown
end

-- A few specks of pastel dust drifting up from the field and fading.
local function dust(self: RedeemView)
	if GuiService.ReducedMotionEnabled then
		return
	end
	for i = 1, DUST_COUNT do
		local size = math.random(4, 8)
		local x = 0.2 + 0.6 * (i - 0.5) / DUST_COUNT + (math.random() - 0.5) * 0.06
		local speck = create("Frame", {
			Name = "Dust",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.6 + math.random() * 0.15),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = Color3.fromHex(ECHO_DUST[(i - 1) % #ECHO_DUST + 1]),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = self.art,
		}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local seconds = 2.6 + math.random() * 1.4
		local rise =
			TweenService:Create(speck, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = speck.Position - UDim2.fromScale((math.random() - 0.5) * 0.04, 0.35 + math.random() * 0.2),
				BackgroundTransparency = 1,
			})
		rise.Completed:Once(function()
			speck:Destroy()
		end)
		task.delay(i * 0.12, function()
			rise:Play()
		end)
	end
end

local function setRing(self: RedeemView, color: Color3?)
	self.ring.Visible = color ~= nil
	if color then
		self.ringStroke.Color = color
		self.ringStroke.Thickness = math.max(math.floor(self.art.AbsoluteSize.Y * 0.012), 2)
	end
end

local function playMascot(self: RedeemView, happy: boolean)
	local mascot = self.mascot
	if happy then
		mascot.Position = MASCOT_HOME
		TweenService:Create(
			mascot,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true),
			{ Position = MASCOT_HOME - UDim2.fromScale(0, 0.05) }
		):Play()
	else
		mascot.Rotation = 0
		TweenService:Create(
			mascot,
			TweenInfo.new(0.08, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true),
			{ Rotation = 8 }
		):Play()
	end
end

function RedeemView.showIdle(self: RedeemView)
	setRing(self, nil)
	setNote(self, IDLE_TEXT, false)
end

function RedeemView.setBusy(self: RedeemView, busy: boolean)
	self.busy = busy
	if busy then
		setRing(self, nil)
		setNote(self, "Checking your code…", false)
	end
	self:refreshSubmit()
end

-- A line that isn't one of the server's answers (no answer at all, for instance).
function RedeemView.showError(self: RedeemView, message: string)
	setRing(self, Theme.Colors.RankDown)
	setNote(self, message, true)
	Audio.play("invalid")
	playMascot(self, false)
end

-- Someone else's line instead of an answer (an ARG code, PHASE10): no shake, no reward, the mascot still; the screen
-- goes a little misty and violet, and the line sits in a soft box under the bar (MOCKUP_CH05 A3).
function RedeemView.showEcho(self: RedeemView, line: string)
	setRing(self, ECHO_RING)
	setNote(self, line, false, true)
	dust(self)
	Audio.play("knock")
end

function RedeemView.showResult(self: RedeemView, result: RedeemCodes.Result)
	if result.status == "echo" and result.line then
		self:showEcho(result.line)
		return
	elseif result.status ~= "ok" then
		local message = if result.status == "cooldown"
			then `Too many tries. Try again in {result.retryIn or 30} s.`
			else MESSAGES[result.status] or MESSAGES.invalid
		self:showError(message)
		return
	end
	local egg = result.egg
	local colors = Theme.Colors
	setEcho(self, false)
	setRing(self, if egg then colors.Title else colors.ExpFill)
	self.note.Visible = false
	self.card.Visible = true
	self.card.BackgroundColor3 = if egg then colors.Lavender else colors.Panel
	self.cardStroke.Color = if egg then colors.Title else colors.Outline
	self.cardLabel.Text = if egg then "SECRET FOUND" else "GIFT CLAIMED"
	self.cardTitle.Text = if egg then egg.title else "Here's your gift!"
	self.cardLine.Text = if egg then egg.line else ""
	self.cardLine.Visible = egg ~= nil
	for _, child in self.rewards:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, reward in result.rewards or {} do
		local pill = Clay.pill({
			name = `Reward{index}`,
			text = `+{reward.amount} {REWARD_NAMES[reward.kind] or reward.kind}`,
			style = "reward",
			order = index,
		})
		pill.Parent = self.rewards
	end
	self.rewards.Visible = #(result.rewards or {}) > 0
	Audio.play("newBest")
	playMascot(self, true)
end

function RedeemView.open(self: RedeemView)
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	self.input.Text = ""
	self:setBusy(false)
	self:showIdle()
	self:layout()
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = self.input
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self.onClose()
			end
		end)
	end
end

function RedeemView.close(self: RedeemView)
	self.backdrop.Enabled = false
	self.gui.Enabled = false
	self.input:ReleaseFocus()
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.gui) then
		GuiService.SelectedObject = nil
	end
	if self.keyConnection then
		self.keyConnection:Disconnect()
		self.keyConnection = nil
	end
end

function RedeemView.setCode(self: RedeemView, code: string)
	self.input.Text = code
end

function RedeemView.isOpen(self: RedeemView): boolean
	return self.gui.Enabled
end

-- For the Studio debug bridge.
function RedeemView.describe(self: RedeemView): string
	local rewards = {}
	for _, child in self.rewards:GetChildren() do
		if child:IsA("Frame") then
			table.insert(rewards, Clay.pillLabel(child).Text)
		end
	end
	local note = if self.note.Visible then self.note.Text else ""
	local card = if self.card.Visible then self.cardTitle.Text else ""
	return `code="{self.input.Text}" busy={self.busy} note="{note}" card="{card}" rewards={table.concat(rewards, ", ")}`
end

return RedeemView
