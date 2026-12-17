--!strict
-- The moment a Co-op game starts from the menu: a cream card on the sky that says who the partner is ("Mochi
-- joined!"), with both players' avatars (an initial for Blocky, who has none) and "Starting Co-op…". It only draws;
-- CoopRunController shows it and takes it away. Like the PVP VS screen, it shrinks to fit short screens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Clay = require("./Clay")
local Format = require("./Format")
local Theme = require("./Theme")
local create = require("./Create")

local CARD_PADDING = 24
local PLAYER_HEIGHT = 150
local CIRCLE_SIZE = 76
local STARTING_HEIGHT = 56
local MARGIN = 16 -- kept free around the card

export type Player = { name: string, userId: number? }

local CoopIntroView = {}
CoopIntroView.__index = CoopIntroView

type PlayerView = { avatar: ImageLabel, initial: TextLabel, name: TextLabel }

export type CoopIntroView = typeof(setmetatable(
	{} :: {
		backdrop: ScreenGui,
		gui: ScreenGui,
		card: Frame,
		fit: UIScale,
		title: TextLabel,
		players: { PlayerView },
	},
	CoopIntroView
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
		Text = "",
	})
end

-- One player's card: their avatar in a circle, their name under it.
local function playerCard(order: number, background: Color3, circleColor: Color3): (Frame, PlayerView)
	local colors = Theme.Colors
	local initial = create("TextLabel", {
		Name = "Initial",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Title,
		TextSize = 34,
		TextColor3 = colors.Text,
		Text = "",
	})
	local avatar = create("ImageLabel", {
		Name = "Avatar",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	local name = text("Name", 2, Theme.Fonts.Title, 24, colors.Text)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local root = create("Frame", {
		Name = `Player{order}`,
		LayoutOrder = order,
		Size = UDim2.new(0.4, 0, 0, PLAYER_HEIGHT),
		BackgroundColor3 = background,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Button }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
		create("Frame", {
			Name = "Circle",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(CIRCLE_SIZE, CIRCLE_SIZE),
			BackgroundColor3 = circleColor,
			BorderSizePixel = 0,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
			initial,
			avatar,
		}),
		name,
	})
	return root, { avatar = avatar, initial = initial, name = name }
end

-- The 2x2 of piece colors between the two players.
local function blocks(): Frame
	local cells = {}
	for index, color in { 5, 2, 4, 6 } do
		cells[index] = create("Frame", {
			Name = `Block{index}`,
			LayoutOrder = index,
			BackgroundColor3 = Theme.Colors.Pieces[color],
			BorderSizePixel = 0,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 5) }),
			create("UIStroke", { Color = Theme.Colors.Outline, Thickness = 2 }),
		})
	end
	return create("Frame", {
		Name = "Blocks",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(52, 52),
		BackgroundTransparency = 1,
	}, {
		create("UIGridLayout", {
			CellSize = UDim2.fromOffset(23, 23),
			CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		table.unpack(cells),
	})
end

function CoopIntroView.new(playerGui: PlayerGui): CoopIntroView
	local colors, fonts = Theme.Colors, Theme.Fonts
	local size = Config.GRID_SIZE

	local pill = create("Frame", {
		Name = "Kind",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(0, 36),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = colors.Lavender,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke", { Color = colors.Title, Thickness = Theme.Stroke.Pill }),
		create("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
		create("TextLabel", {
			Name = "Text",
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			FontFace = fonts.Label,
			TextSize = 17,
			TextColor3 = colors.Title,
			Text = "CO-OP ROOM",
		}),
	})
	local title = text("Title", 2, fonts.Title, 40, colors.Text)
	title.RichText = true
	local subtitle = text("Subtitle", 3, fonts.Label, 18, colors.TextMuted)
	subtitle.Text = `Sharing one {size}x{size} board together`

	local youCard, you = playerCard(1, colors.TraySlot, colors.Button)
	local partnerCard, partner = playerCard(3, colors.PartnerCard, colors.ButtonSecondary)
	local row = create("Frame", {
		Name = "Players",
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, PLAYER_HEIGHT + Theme.Stroke.Button * 2),
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0.04, 0),
		}),
		youCard,
		blocks(),
		partnerCard,
	})

	local starting = create("Frame", {
		Name = "Starting",
		LayoutOrder = 5,
		Size = UDim2.new(0.8, 0, 0, STARTING_HEIGHT),
		BackgroundColor3 = colors.ButtonSecondary,
		BorderSizePixel = 0,
	}, {
		create("UICorner", { CornerRadius = Theme.Radius.Button }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Button }),
		create("TextLabel", {
			Name = "Text",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = fonts.Title,
			TextSize = 24,
			TextColor3 = colors.Text,
			Text = "Starting Co-op…",
		}),
	})

	local fit = create("UIScale", { Name = "Fit" })
	local card = create("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.Panel,
		BorderSizePixel = 0,
	}, {
		fit,
		create("UISizeConstraint", { MaxSize = Vector2.new(560, math.huge) }),
		create("UICorner", { CornerRadius = Theme.Radius.Panel }),
		create("UIStroke", { Color = colors.Outline, Thickness = Theme.Stroke.Panel }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, CARD_PADDING),
			PaddingBottom = UDim.new(0, CARD_PADDING),
			PaddingLeft = UDim.new(0, CARD_PADDING),
			PaddingRight = UDim.new(0, CARD_PADDING),
		}),
		create("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
		}),
		pill,
		title,
		subtitle,
		row,
		starting,
	})

	-- Above the game and the menu, under the Co-op invitation cards; the sky swallows clicks meanwhile.
	local backdrop = create("ScreenGui", {
		Name = "CoopIntroBackdrop",
		DisplayOrder = 5,
		ResetOnSpawn = false,
		Enabled = false,
	}, { Clay.sky("Sky", true) })
	backdrop.IgnoreGuiInset = true
	backdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it
	local gui = create("ScreenGui", {
		Name = "CoopIntro",
		DisplayOrder = 6,
		ResetOnSpawn = false,
		Enabled = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	}, { card })
	backdrop.Parent = playerGui
	gui.Parent = playerGui

	local self = setmetatable({
		backdrop = backdrop,
		gui = gui,
		card = card,
		fit = fit,
		title = title,
		players = { you, partner },
	}, CoopIntroView)
	-- Shrinks the card to a short screen (a phone held sideways); deferred, since rescaling changes its size.
	local queued = false
	local function refit()
		queued = false
		local height = card.AbsoluteSize.Y / math.max(fit.Scale, 0.01)
		local room = gui.AbsoluteSize.Y - 2 * MARGIN
		local wanted = if height > 0 and room > 0 then math.min(1, room / height) else 1
		if math.abs(wanted - fit.Scale) > 0.01 then
			fit.Scale = wanted
		end
	end
	local function queue()
		if not queued then
			queued = true
			task.defer(refit)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
	return self
end

--- Shows the card for the player and their partner (the partner's name also heads it: "Mochi joined!").
function CoopIntroView.show(self: CoopIntroView, you: Player, partner: Player)
	local pink = Theme.Colors.ButtonShadow:ToHex()
	local safeName = string.gsub(partner.name, "[<>&]", "")
	self.title.Text = `<font color="#{pink}">{safeName}</font> joined!`
	for index, player in { you, partner } do
		local view = self.players[index]
		view.name.Text = player.name
		view.avatar.Image = Format.headshot(player.userId)
		view.initial.Text = string.upper(string.sub(player.name, 1, 1))
		view.initial.Visible = view.avatar.Image == ""
	end
	self.backdrop.Enabled = true
	self.gui.Enabled = true
end

function CoopIntroView.hide(self: CoopIntroView)
	self.backdrop.Enabled = false
	self.gui.Enabled = false
end

function CoopIntroView.isOpen(self: CoopIntroView): boolean
	return self.gui.Enabled
end

return CoopIntroView
