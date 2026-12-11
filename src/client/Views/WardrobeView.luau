--!strict
-- The wardrobe over the menu, in the same style as the Support screen: a cream card on the sky with one tab
-- per cosmetic slot and a grid of cards, each with a preview and a button to wear it. It only draws what
-- CosmeticController hands it; pressing a card's button calls `onEquip(slot, id)` and the server does the rest.
-- Closing works by the X button, Escape or Backspace, and the gamepad B button.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Audio = require("../Util/Audio")
local Block = require("./Block")
local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

local TITLE = "Wardrobe"
local USE = "Use"
local IN_USE = "In use"
local CLOSE_SIZE = 44
local OPEN_START_SCALE = 0.94 -- the card grows from this as the screen opens
local TAB_HEIGHT = 44 + Theme.Spacing.ButtonLip
local CARD_HEIGHT = 154
local PREVIEW_COLORS = { 1, 5, 8 } -- the three blocks a block skin's card shows
local PREVIEW_BLOCK = 36
local CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

type Card = { item: Cosmetics.Item, frame: Frame, button: Frame }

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

local function newCard(item: Cosmetics.Item, order: number): Card
	local button = Clay.button({
		name = "Use",
		text = USE,
		style = "primary",
		order = 3,
		size = UDim2.new(1, 0, 0, TAB_HEIGHT),
		textSize = Theme.TextSize.Label,
	})
	local frame = create("Frame", {
		Name = item.id,
		LayoutOrder = order,
		BackgroundColor3 = Theme.Colors.TraySlot,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = Theme.Colors.Outline, Thickness = Theme.Stroke.Pill }),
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
		button,
	})
	return { item = item, frame = frame, button = button }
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
		}),
	})
	for order, slot in Cosmetics.SLOTS do
		local tab = Clay.button({
			name = slot.id,
			text = slot.name,
			order = order,
			style = "secondary",
			size = UDim2.fromOffset(120, TAB_HEIGHT),
			textSize = Theme.TextSize.Label,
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
		if
			card.frame.Visible
			and self.gui.Enabled
			and item.slot == "BlockSkin"
			and not card.frame:FindFirstChild("Preview")
		then
			blockPreview(item.id).Parent = card.frame -- on first sight, so a skin's atlas is fetched only once someone looks
		end
		Clay.face(card.button).Text = if inUse then IN_USE else USE
		Clay.setStyle(card.button, if inUse then "reward" else "primary")
		Clay.setEnabled(card.button, Cosmetics.canEquip(self.wardrobe.owned, item.slot, item.id))
	end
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
		for _, card in self.cards do
			if card.frame.Visible then
				GuiService.SelectedObject = Clay.face(card.button)
				break
			end
		end
	end
	if not self.keyConnection then
		self.keyConnection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and CLOSE_KEYS[input.KeyCode] then
				self.onClose()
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
