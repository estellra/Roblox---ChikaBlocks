--!strict
-- The wardrobe over the menu, in the same style as the Support screen: a cream card on the sky with one tab
-- per cosmetic slot and a grid of cards, each with a preview and a button to wear it. It only draws what
-- CosmeticController hands it; pressing a card's button calls `onEquip(slot, id)` and the server does the rest.
-- Closing works by the X button, Escape or Backspace, and the gamepad B button; L1 and R1 change tabs. The ARG's
-- secret items get a moonlit card with "★ A gift from River?" and a soft flash when worn (MOCKUP_CH05 B7).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Audio = require("../Util/Audio")
local Block = require("./Block")
local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local TITLE = "Cosmetic"
local USE = "Use"
local IN_USE = "In use"
local GIFT = "★ A gift from River?"
local EQUIPPED = "★ Equipped"
local DEFAULT_DESCRIPTION = "Default"
local MOON_TOP = Color3.fromHex("#ffffff") -- a secret card's moonlight, top to bottom
local MOON_BOTTOM = Color3.fromHex("#e6dffa")
local MOON_LINE = Color3.fromHex("#c7bce8")
local MOON_INK = Color3.fromHex("#7362b0")
local MOON_BADGE = Color3.fromHex("#8c79cc")
local CLOSE_SIZE = 44
local OPEN_START_SCALE = 0.94 -- the card grows from this as the screen opens
local TAB_HEIGHT = 44 + Theme.Spacing.ButtonLip
local TAB_WIDTH = 88 -- five fit one row on a wide card; a phone wraps them
local CARD_HEIGHT = 214
local PREVIEW_COLORS = { 1, 5, 8 } -- the three blocks a block skin's card shows
local PREVIEW_BLOCK = 36
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}
local TAB_KEYS: { [Enum.KeyCode]: number } = { [Enum.KeyCode.ButtonL1] = -1, [Enum.KeyCode.ButtonR1] = 1 }
-- What the cards of the other slots show: a swatch, and a few marks on it.
local SWATCHES: { [string]: { color: string, text: string, ink: string } } = {
	sky = { color = "#bfe6ff", text = "☁", ink = "#ffffff" },
	moonlit = { color = "#0b1e4d", text = "◐  ★", ink = "#fffbe6" },
	cream = { color = "#fffbf3", text = "▦", ink = "#cfe3f2" },
	sketchbook = { color = "#fbf5e8", text = "▦", ink = "#c2b6e8" },
	pop = { color = "#faf8ff", text = "Combo x3", ink = "#e0a93a" },
	paperstars = { color = "#f1edfc", text = "★ ☆ ★", ink = "#8c79cc" },
	classicSfx = { color = "#faf8ff", text = "♪", ink = "#4e3d4a" },
	musicbox = { color = "#f6f3ff", text = "♪ ♫ ♪", ink = "#8c79cc" },
}

type Card = { item: Cosmetics.Item, frame: Frame, button: Frame }

local function moonGradient(): UIGradient
	return create("UIGradient", { Color = ColorSequence.new(MOON_TOP, MOON_BOTTOM), Rotation = 90 })
end

local WardrobeView = {}
WardrobeView.__index = WardrobeView

export type WardrobeView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		pop: UIScale,
		tabs: { [string]: Frame }, -- slot id -> tab button
		cards: { Card },
		slot: Cosmetics.Slot, -- the tab shown
		wardrobe: Cosmetics.Wardrobe,
		onClose: () -> (),
		keyConnection: RBXScriptConnection?,
		connections: { RBXScriptConnection },
	},
	WardrobeView
))

-- Three blocks of the skin side by side.
local function blockPreview(skin: string): Frame
	local row = create("Frame", {
		Name = "Preview",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, PREVIEW_BLOCK + 12),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	})
	for order, color in PREVIEW_COLORS do
		local block = create("Frame", {
			Name = "Block",
			LayoutOrder = order,
			Size = UDim2.fromOffset(PREVIEW_BLOCK, PREVIEW_BLOCK),
			BorderSizePixel = 0,
		}, { create("UICorner", { CornerRadius = Theme.Radius.Cell }) })
		Block.decorate(block)
		Block.paint(block, color, skin)
		block.Parent = row
	end
	return row
end

-- A swatch for an item of the other slots (see SWATCHES).
local function swatchPreview(id: string): Frame
	local swatch = SWATCHES[id] or { color = "#ffffff", text = "", ink = "#4e3d4a" }
	return create("Frame", {
		Name = "Preview",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, PREVIEW_BLOCK + 12),
		BackgroundColor3 = Color3.fromHex(swatch.color),
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Cell }),
		create("UIStroke", { Color = Theme.Colors.Outline, Thickness = 1, Transparency = 0.7 }),
		create("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Title,
			TextSize = 24,
			TextColor3 = Color3.fromHex(swatch.ink),
			Text = swatch.text,
		}),
	})
end

local function newCard(item: Cosmetics.Item, order: number): Card
	local button = Clay.button({
		name = "Use",
		text = USE,
		style = "primary",
		order = 3,
		size = UDim2.new(1, 0, 0, TAB_HEIGHT),
		textSize = Theme.TextSize.Label,
	})
	local secret = item.source == "secret"
	local frame = create("Frame", {
		Name = item.id,
		LayoutOrder = order,
		BackgroundColor3 = if secret then Color3.new(1, 1, 1) else Theme.Colors.TraySlot,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", {
			Color = if secret then MOON_LINE else Theme.Colors.Outline,
			Thickness = Theme.Stroke.Pill,
		}),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
		create("TextLabel", {
			Name = "ItemName",
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Label,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Theme.Colors.Text,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = item.name,
		}),
		create("TextLabel", {
			Name = "Description",
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Body,
			TextSize = 13,
			TextColor3 = if secret then MOON_INK else Theme.Colors.TextMuted,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = item.description or DEFAULT_DESCRIPTION,
		}),
		button,
	})
	button.LayoutOrder = 4
	if secret then
		moonGradient().Parent = frame
		create("Frame", {
			Name = "Gift",
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Parent = frame,
		}, {
			create("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right }),
			create("TextLabel", {
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = MOON_BADGE,
				FontFace = Theme.Fonts.Label,
				TextSize = 12,
				TextColor3 = Color3.fromHex("#fbfaff"),
				Text = GIFT,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
			}),
		})
	end
	return { item = item, frame = frame, button = button }
end

-- Wearing a secret item: a flash of moonlight over its card and "★ Equipped" rising from it.
local function equipFlash(card: Card, over: GuiObject)
	local flash = create("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.25,
		ZIndex = 10,
	}, { create("UICorner", { CornerRadius = Theme.Radius.Button }) })
	local toast = create("TextLabel", {
		Name = "Equipped",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromHex("#5c4e8e"),
		BackgroundTransparency = 0.12,
		FontFace = Theme.Fonts.Label,
		TextSize = 13,
		TextColor3 = Color3.fromHex("#fbfaff"),
		Text = EQUIPPED,
		ZIndex = 11,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
	})
	-- On `over` (the panel, which has no layout), placed over the card.
	local holder = create("Frame", {
		Name = "EquipFx",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, { flash, toast })
	holder.Parent = over
	holder.Position = UDim2.fromOffset(
		card.frame.AbsolutePosition.X - over.AbsolutePosition.X,
		card.frame.AbsolutePosition.Y - over.AbsolutePosition.Y
	)
	holder.Size = UDim2.fromOffset(card.frame.AbsoluteSize.X, card.frame.AbsoluteSize.Y)
	local fade = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(flash, fade, { BackgroundTransparency = 1 }):Play()
	local rise = TweenService:Create(
		toast,
		TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.fromScale(0.5, 0.2), BackgroundTransparency = 1, TextTransparency = 1 }
	)
	rise.Completed:Once(function()
		holder:Destroy()
	end)
	rise:Play()
end

function WardrobeView.new(
	playerGui: PlayerGui,
	onClose: () -> (),
	onEquip: (slot: Cosmetics.Slot, id: string) -> ()
): WardrobeView
	local colors = Theme.Colors

	-- Opaque full-screen sky over the menu; the card sits in the safe area above it.
	local backdrop = create("ScreenGui", {
		Name = "WardrobeBackdrop",
		DisplayOrder = 12,
		ResetOnSpawn = false,
		Enabled = false,
	}, { Clay.sky("Fill", true) })
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	local header = create("TextLabel", {
		Name = "Heading",
		LayoutOrder = 1,
		Size = UDim2.new(1, -(CLOSE_SIZE + 8) * 2, 0, 44), -- clear of the close button, and centered
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Title,
		TextSize = Theme.TextSize.Title,
		TextColor3 = colors.Text,
		Text = TITLE,
	})

	local tabs: { [string]: Frame } = {}
	local tabRow = create("Frame", {
		Name = "Tabs",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, TAB_HEIGHT),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			Wraps = true,
		}),
	})
	tabRow.AutomaticSize = Enum.AutomaticSize.Y
	for order, slot in Cosmetics.SLOTS do
		local tab = Clay.button({
			name = slot.id,
			text = slot.name,
			order = order,
			style = "secondary",
			size = UDim2.fromOffset(TAB_WIDTH, TAB_HEIGHT),
			textSize = Theme.TextSize.Label - 2,
		})
		tab.Parent = tabRow
		tabs[slot.id] = tab
	end

	local content = create("ScrollingFrame", {
		Name = "Content",
		LayoutOrder = 3,
		Size = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = colors.TextMuted,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false, -- the cards' buttons take the gamepad's selection and scroll it
	}, {
		create("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		create("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			CellSize = UDim2.new(0.5, -6, 0, CARD_HEIGHT),
			CellPadding = UDim2.fromOffset(8, 8),
		}),
		create("UIPadding", { -- room for the cards' outlines and the scroll bar
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
			PaddingLeft = UDim.new(0, 3),
			PaddingRight = UDim.new(0, 10),
		}),
	})
	local cards: { Card } = {}
	for order, item in Cosmetics.ITEMS do
		local card = newCard(item, order)
		card.frame.Parent = content
		table.insert(cards, card)
	end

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
		Size = UDim2.new(0.94, 0, 1, -16),
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		pop,
		create("UISizeConstraint", { MaxSize = Vector2.new(520, math.huge) }),
		create("Frame", {
			Name = "Body",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			create("UIPadding", {
				PaddingTop = UDim.new(0, 12),
				PaddingBottom = UDim.new(0, 12),
				PaddingLeft = UDim.new(0, 12),
				PaddingRight = UDim.new(0, 12),
			}),
			create("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 8),
			}),
			header,
			tabRow,
			content,
		}),
		closeButton, -- on top of the body, outside its layout
	})
	local gui = create("ScreenGui", {
		Name = "Wardrobe",
		DisplayOrder = 13,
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
		tabs = tabs,
		cards = cards,
		slot = Cosmetics.SLOTS[1].id,
		wardrobe = { owned = {}, equipped = {} },
		onClose = onClose,
		keyConnection = nil,
		connections = {},
	}, WardrobeView)

	for _, slot in Cosmetics.SLOTS do
		table.insert(
			self.connections,
			Clay.face(tabs[slot.id]).Activated:Connect(function()
				self.slot = slot.id
				self:render()
			end)
		)
	end
	for _, card in cards do
		table.insert(
			self.connections,
			Clay.face(card.button).Activated:Connect(function()
				if Cosmetics.equipped(self.wardrobe.equipped, card.item.slot) ~= card.item.id then
					onEquip(card.item.slot, card.item.id)
					if card.item.source == "secret" and not GuiService.ReducedMotionEnabled then
						equipFlash(card, panel)
					end
				end
			end)
		)
	end
	table.insert(self.connections, closeButton.Activated:Connect(onClose))

	backdrop.Parent = playerGui
	gui.Parent = playerGui
	self:render()
	return self
end

-- Shows the tab's cards, each with what its button can do. The one in use is gold; one not owned can't be pressed.
-- A secret item shows once owned; a tab shows once it has something to choose between.
function WardrobeView.render(self: WardrobeView)
	local shown: { [string]: number } = {}
	for _, item in Cosmetics.ITEMS do
		if Cosmetics.isVisible(self.wardrobe.owned, item.id) then
			shown[item.slot] = (shown[item.slot] or 0) + 1
		end
	end
	for id, tab in self.tabs do
		Clay.setStyle(tab, if id == self.slot then "primary" else "secondary")
		tab.Visible = id == Cosmetics.SLOTS[1].id or (shown[id] or 0) > 1
	end
	for _, card in self.cards do
		local item = card.item
		local inUse = Cosmetics.equipped(self.wardrobe.equipped, item.slot) == item.id
		card.frame.Visible = item.slot == self.slot and Cosmetics.isVisible(self.wardrobe.owned, item.id)
		if card.frame.Visible and self.gui.Enabled and not card.frame:FindFirstChild("Preview") then
			-- On first sight, so a skin's atlas is fetched only once someone looks.
			local preview = if item.slot == "BlockSkin" then blockPreview(item.id) else swatchPreview(item.id)
			preview.Parent = card.frame
		end
		Clay.face(card.button).Text = if inUse then IN_USE else USE
		Clay.setStyle(card.button, if inUse then "reward" else "primary")
		Clay.setEnabled(card.button, Cosmetics.canEquip(self.wardrobe.owned, item.slot, item.id))
	end
end

-- Selects the first card's button of the tab shown, for a gamepad.
function WardrobeView.selectFirst(self: WardrobeView)
	for _, card in self.cards do
		if card.frame.Visible then
			GuiService.SelectedObject = Clay.face(card.button)
			return
		end
	end
end

-- Shows the next (+1) or previous (-1) tab that is visible, wrapping round.
function WardrobeView.stepTab(self: WardrobeView, step: number)
	local visible = {}
	local at = 1
	for _, slot in Cosmetics.SLOTS do
		if self.tabs[slot.id].Visible then
			table.insert(visible, slot.id)
			if slot.id == self.slot then
				at = #visible
			end
		end
	end
	self.slot = visible[(at - 1 + step) % #visible + 1]
	self:render()
	self:selectFirst()
end

function WardrobeView.setWardrobe(self: WardrobeView, wardrobe: Cosmetics.Wardrobe)
	self.wardrobe = wardrobe
	self:render()
end

function WardrobeView.open(self: WardrobeView)
	Audio.play("open")
	self.backdrop.Enabled = true
	self.gui.Enabled = true
	Clay.popIn(self.pop, OPEN_START_SCALE, Theme.Motion.Panel)
	self:render()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		self:selectFirst()
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed then
				return
			elseif CLOSE_KEYS[input.KeyCode] then
				self.onClose()
			elseif TAB_KEYS[input.KeyCode] then
				self:stepTab(TAB_KEYS[input.KeyCode])
			end
		end)
	end
end

function WardrobeView.close(self: WardrobeView)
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

function WardrobeView.isOpen(self: WardrobeView): boolean
	return self.gui.Enabled
end

return WardrobeView
