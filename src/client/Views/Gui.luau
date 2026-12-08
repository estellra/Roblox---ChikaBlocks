--!strict
-- Builds the ScreenGuis and owns the responsive layout. Views only fill the areas handed out here.
--   Portrait  (narrow screens): HUD, board and tray stacked top to bottom, tray slots in a row
--   Landscape (wide screens):   board on the left; HUD above a column of tray slots on the right
-- A one-line hint (controls for keyboard and gamepad) sits under the tray in both layouts.
-- A PVP match uses the "match" variant of the landscape layout: under the HUD, the opponent's card (opponentArea), then
-- the tray as a row of three, then the hint. Portrait has no room for the opponent's card yet (mobile comes later).
-- On a short screen (a phone) the match's bar sits above the side column, in the free right part of Roblox's top bar,
-- and the opponent's card takes its room, split into a name bar and a bigger board (opponentArea's "Split").
-- The solo tutorial uses the "tutorial" variant of both layouts: a shorter bar (only the pause button) and, right above
-- the tray, an area for the tutorial's speech bubble (bubbleArea).
-- The PVP tutorial uses "matchTutorial": in landscape the match's side column with the bubble between the opponent's
-- card and the tray; in portrait the tutorial's layout with the match's full bar (score and clock), no opponent card.
-- The combo cheer ("Combo x3!", "Board clear!") pops up in cheerLayer: the free part of Roblox's top bar, right above
-- the game, so it takes no room from the board. Nothing in it takes input.
-- The layout is re-applied whenever the safe area changes size (rotation, window resize, device switch).

local Clay = require("./Clay")
local Theme = require("./Theme")
local create = require("./Create")

export type LayoutMode = "Portrait" | "Landscape"
export type Variant = "normal" | "match" | "tutorial" | "matchTutorial"

export type Gui = {
	hudArea: Frame,
	boardArea: Frame,
	trayArea: Frame,
	opponentArea: Frame, -- the opponent's card in a PVP match (landscape only)
	bubbleArea: Frame, -- above the tray, for the tutorial's speech bubble (the tutorial variant only)
	dragLayer: Frame, -- full-screen layer above everything in the game UI, for pieces being dragged
	cheerLayer: Frame, -- covers the free part of the top bar, for the combo cheer
	hint: TextLabel, -- keeps its space when empty, so the board doesn't resize as hints come and go
	overlay: ScreenGui, -- interactive panels over the game (game over); safe area, disabled until used
	overlayBackdrop: ScreenGui, -- full-screen dimmer under the overlay; disabled until used
	getMode: () -> LayoutMode,
	getVariant: () -> Variant,
	setVariant: (variant: Variant) -> (),
	onLayoutChanged: (callback: (mode: LayoutMode) -> ()) -> (),
	destroy: () -> (),
}

local LANDSCAPE_MIN_RATIO = 1.1 -- width / height of the safe area
local SHORT_HEIGHT = 400 -- a landscape safe area under this is a phone
local SHORT_HUD_PIXELS = 52 -- the match's bar there, fitting the top bar
-- Taken from a match board's width when the width is what limits it (a phone held upright, a 4:3 tablet): the IN
-- column's 30 px and 12 px gap on the left, as much on the right so the board stays centred.
local IN_ROOM = 88

-- Sizes are scales of the parent (Root, or the side column in landscape).
local PORTRAIT = {
	hud = UDim2.fromScale(1, 0.12),
	board = UDim2.fromScale(1, 0.57),
	tray = UDim2.fromScale(1, 0.2),
	hint = UDim2.fromScale(1, 0.04),
	slot = UDim2.fromScale(0.3, 1),
}
local LANDSCAPE = {
	board = UDim2.fromScale(0.6, 1),
	side = UDim2.fromScale(0.36, 1),
	hud = UDim2.fromScale(1, 0.2),
	tray = UDim2.fromScale(1, 0.7),
	hint = UDim2.fromScale(1, 0.06),
	slot = UDim2.fromScale(1, 0.31),
}
-- The side column of a PVP match (shares of the side column, like LANDSCAPE's).
local LANDSCAPE_MATCH = {
	hud = UDim2.fromScale(1, 0.17),
	opponent = UDim2.fromScale(1, 0.48),
	tray = UDim2.fromScale(1, 0.25),
	hint = UDim2.fromScale(1, 0.04), -- with the three gaps (0.06) the shares come to 1
	slot = UDim2.fromScale(0.3, 1),
}

-- The PVP tutorial: portrait as the solo tutorial's but with room for the match's bar; landscape as a match's side
-- column, with the bubble (sized as LANDSCAPE_TUTORIAL's) taken from the opponent's card and the hint. In portrait the
-- bar keeps its right end clear for the tutorial's Skip (skipRoom, in pixels) and the board leaves its IN column
-- (garbage on its way) room on the left: half of the 88 px, past the column's 30 and its 12 px gap.
local PORTRAIT_MATCH_TUTORIAL = {
	hud = UDim2.fromScale(1, 0.1),
	skipRoom = 80,
	board = UDim2.new(1, -88, 0.52, 0),
	bubble = UDim2.fromScale(1, 0.12),
	tray = UDim2.fromScale(1, 0.19),
	hint = UDim2.fromScale(1, 0.03),
}
-- A short screen (a phone) has no room for a bubble row: it lays out as a match, and the bubble goes over the
-- opponent's card (see PvpTutorialController).
local LANDSCAPE_MATCH_TUTORIAL = {
	hud = 0.16,
	opponent = 0.38,
}

-- The solo tutorial (shares of Root in portrait, of the side column in landscape).
local PORTRAIT_TUTORIAL = {
	hud = UDim2.fromScale(1, 0.08),
	board = UDim2.fromScale(1, 0.54),
	bubble = UDim2.fromScale(1, 0.12),
	tray = UDim2.fromScale(1, 0.19),
	hint = UDim2.fromScale(1, 0.03),
}
-- Landscape gives the pause button and the bubble what they need in pixels and the tray all the rest, so the pieces
-- stay about as big as in a normal run, also on a phone.
local LANDSCAPE_TUTORIAL = {
	hudPixels = 44,
	bubbleShare = 0.22, -- of the side column's height, within these pixels
	bubbleMinPixels = 58,
	bubbleMaxPixels = 86,
	hintShare = 0.05,
	hintMinHeight = 360, -- a shorter screen (a phone) has no room for the controls line
}

local function area(name: string, layoutOrder: number): Frame
	return create("Frame", {
		Name = name,
		LayoutOrder = layoutOrder,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
end

local function listLayout(name: string, padding: UDim): UIListLayout
	return create("UIListLayout", {
		Name = name,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = padding,
	})
end

local Gui = {}

function Gui.create(playerGui: PlayerGui): Gui
	local spacing = Theme.Spacing

	-- Full-bleed background, drawn under the notch and the top bar.
	local background = create("ScreenGui", {
		Name = "Background",
		DisplayOrder = 0,
		ResetOnSpawn = false,
	}, { Clay.sky("Fill") })
	background.IgnoreGuiInset = true
	background.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	-- Interactive UI stays inside the area clear of device cutouts and Roblox's top bar.
	local hudArea = area("HudArea", 1)
	-- The portrait PVP tutorial keeps the bar's right end clear for the tutorial's Skip.
	local skipRoom = create("UIPadding", { Name = "SkipRoom", Parent = hudArea })
	local boardArea = area("BoardArea", 2)
	create("UIAspectRatioConstraint", {
		AspectRatio = 1,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		Parent = boardArea,
	})
	local trayArea = area("TrayArea", 3)
	local opponentArea = area("OpponentArea", 2)
	opponentArea.Visible = false
	local bubbleArea = area("BubbleArea", 2)
	local trayLayout = listLayout("Layout", spacing.TrayGap)
	trayLayout.Parent = trayArea
	local hint = create("TextLabel", {
		Name = "Hint",
		LayoutOrder = 4,
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Body,
		TextScaled = true,
		TextColor3 = Theme.Colors.TextMuted,
		Text = "",
	}, {
		create("UITextSizeConstraint", { MinTextSize = Theme.TextSize.HintMin, MaxTextSize = Theme.TextSize.HintMax }),
	})
	local sideColumn = area("SideColumn", 2)
	local sideLayout = listLayout("Layout", spacing.Gap)
	sideLayout.Parent = sideColumn
	local rootLayout = listLayout("Layout", spacing.Gap)
	local root = create("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		create("UIPadding", {
			PaddingTop = spacing.ScreenPadding,
			PaddingBottom = spacing.ScreenPadding,
			PaddingLeft = spacing.ScreenPadding,
			PaddingRight = spacing.ScreenPadding,
		}),
		rootLayout,
		hudArea,
		boardArea,
		trayArea,
		hint,
		sideColumn,
	})
	local dragLayer = create("Frame", {
		Name = "DragLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 100,
	})
	local gameGui = create("ScreenGui", {
		Name = "Game",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	}, { root, dragLayer })

	-- Non-interactive dimmer drawn under the notch and top bar; panels go in the safe-area overlay above it.
	local overlayBackdrop = create("ScreenGui", {
		Name = "OverlayBackdrop",
		DisplayOrder = 2,
		ResetOnSpawn = false,
		Enabled = false,
	})
	overlayBackdrop.IgnoreGuiInset = true
	overlayBackdrop.ScreenInsets = Enum.ScreenInsets.None -- after IgnoreGuiInset, which would reset it

	-- Under the menu and the panels (their dimmers reach over the top bar).
	local cheerLayer = create("Frame", {
		Name = "Layer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	})
	local cheers = create("ScreenGui", {
		Name = "Cheers",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets,
	}, { cheerLayer })

	local overlay = create("ScreenGui", {
		Name = "Overlay",
		DisplayOrder = 3,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	})

	local mode: LayoutMode = "Portrait"
	local variant: Variant = "normal"
	-- Landscape: a height-limited board (a phone) is square inside this anyway; only a width-limited one shrinks.
	local matchBoard = UDim2.new(LANDSCAPE.board.X.Scale, -IN_ROOM, LANDSCAPE.board.Y.Scale, 0)
	local slotSize = PORTRAIT.slot
	local listeners: { (mode: LayoutMode) -> () } = {}

	local function applyLayout()
		local size = root.AbsoluteSize
		mode = if size.Y > 0 and size.X / size.Y >= LANDSCAPE_MIN_RATIO then "Landscape" else "Portrait"
		bubbleArea.Parent = nil -- the tutorial branches put it back
		local room = if mode == "Portrait" and variant == "matchTutorial" then PORTRAIT_MATCH_TUTORIAL.skipRoom else 0
		skipRoom.PaddingRight = UDim.new(0, room)
		local short = size.Y < SHORT_HEIGHT
		local raised = mode == "Landscape" and short and (variant == "match" or variant == "matchTutorial")
		-- Bottom-aligned, a column holding more than its height pushes its first child (the bar) out above it.
		sideLayout.VerticalAlignment = if raised then Enum.VerticalAlignment.Bottom else Enum.VerticalAlignment.Center
		-- There the slots are small and each Rotate touch area (at least 44 px, centred on the slot's bottom corner)
		-- hangs below its slot: keep the slots at the top of the tray, with room under them, clear of the hint line.
		trayLayout.VerticalAlignment = if raised then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Center
		opponentArea:SetAttribute("Split", raised)
		trayLayout.Padding = spacing.TrayGap
		if mode == "Portrait" then
			local tutorial = variant == "tutorial" or variant == "matchTutorial"
			local sizes = if variant == "matchTutorial"
				then PORTRAIT_MATCH_TUTORIAL
				elseif tutorial then PORTRAIT_TUTORIAL
				else PORTRAIT
			rootLayout.FillDirection = Enum.FillDirection.Vertical
			sideColumn.Visible = false
			hudArea.Parent, hudArea.LayoutOrder, hudArea.Size = root, 1, sizes.hud
			boardArea.LayoutOrder, boardArea.Size = 2, sizes.board
			if variant == "match" then -- PORTRAIT_MATCH_TUTORIAL's board leaves the room already
				boardArea.Size = UDim2.new(1, -IN_ROOM, sizes.board.Y.Scale, 0)
			end
			if tutorial then
				bubbleArea.Parent, bubbleArea.LayoutOrder, bubbleArea.Size = root, 3, sizes.bubble
			end
			trayArea.Parent, trayArea.LayoutOrder, trayArea.Size = root, 4, sizes.tray
			hint.Parent, hint.LayoutOrder, hint.Size = root, 5, sizes.hint
			trayLayout.FillDirection = Enum.FillDirection.Horizontal
			slotSize = PORTRAIT.slot
			opponentArea.Visible = false
		elseif variant == "match" or (variant == "matchTutorial" and short) then
			rootLayout.FillDirection = Enum.FillDirection.Horizontal
			boardArea.LayoutOrder, boardArea.Size = 1, matchBoard
			sideColumn.Visible, sideColumn.Size = true, LANDSCAPE.side
			hudArea.Parent, hudArea.LayoutOrder, hudArea.Size = sideColumn, 1, LANDSCAPE_MATCH.hud
			opponentArea.Parent, opponentArea.LayoutOrder, opponentArea.Size = sideColumn, 2, LANDSCAPE_MATCH.opponent
			if raised then
				hudArea.Size = UDim2.new(1, 0, 0, SHORT_HUD_PIXELS)
				local share = LANDSCAPE_MATCH.hud.Y.Scale + spacing.Gap.Scale + LANDSCAPE_MATCH.opponent.Y.Scale
				opponentArea.Size = UDim2.fromScale(1, share)
			end
			opponentArea.Visible = true
			trayArea.Parent, trayArea.LayoutOrder, trayArea.Size = sideColumn, 3, LANDSCAPE_MATCH.tray
			hint.Parent, hint.LayoutOrder, hint.Size = sideColumn, 4, LANDSCAPE_MATCH.hint
			trayLayout.FillDirection = Enum.FillDirection.Horizontal
			-- Raised, each Rotate touch area also hangs half its width past its slot's right edge: the gap between slots
			-- makes room for it (the narrower slot share keeps the row inside the tray), so it covers none of the next slot.
			slotSize = if raised then UDim2.new(0.25, 0, 1, -Theme.MinTouchTarget.Y / 2) else LANDSCAPE_MATCH.slot
			trayLayout.Padding = if raised then UDim.new(0, Theme.MinTouchTarget.X / 2) else spacing.TrayGap
		elseif variant == "matchTutorial" then
			rootLayout.FillDirection = Enum.FillDirection.Horizontal
			boardArea.LayoutOrder, boardArea.Size = 1, matchBoard
			sideColumn.Visible, sideColumn.Size = true, LANDSCAPE.side
			local sizes = LANDSCAPE_TUTORIAL
			local bubblePixels =
				math.floor(math.clamp(size.Y * sizes.bubbleShare, sizes.bubbleMinPixels, sizes.bubbleMaxPixels))
			local shares = LANDSCAPE_MATCH_TUTORIAL
			local gapShare = spacing.Gap.Scale * 3
			hudArea.Parent, hudArea.LayoutOrder = sideColumn, 1
			hudArea.Size = UDim2.fromScale(1, shares.hud)
			opponentArea.Parent, opponentArea.LayoutOrder = sideColumn, 2
			opponentArea.Size = UDim2.fromScale(1, shares.opponent)
			opponentArea.Visible = true
			bubbleArea.Parent, bubbleArea.LayoutOrder = sideColumn, 3
			bubbleArea.Size = UDim2.new(1, 0, 0, bubblePixels)
			trayArea.Parent, trayArea.LayoutOrder = sideColumn, 4
			trayArea.Size = UDim2.new(1, 0, 1 - shares.hud - shares.opponent - gapShare, -bubblePixels)
			hint.Parent = nil -- no room for the controls line
			trayLayout.FillDirection = Enum.FillDirection.Horizontal
			slotSize = LANDSCAPE_MATCH.slot
		elseif variant == "tutorial" then
			rootLayout.FillDirection = Enum.FillDirection.Horizontal
			boardArea.LayoutOrder, boardArea.Size = 1, LANDSCAPE.board
			sideColumn.Visible, sideColumn.Size = true, LANDSCAPE.side
			local sizes = LANDSCAPE_TUTORIAL
			local bubblePixels =
				math.floor(math.clamp(size.Y * sizes.bubbleShare, sizes.bubbleMinPixels, sizes.bubbleMaxPixels))
			local roomForHint = size.Y >= sizes.hintMinHeight
			local hintShare = if roomForHint then sizes.hintShare else 0
			local gapShare = spacing.Gap.Scale * (if roomForHint then 3 else 2)
			hudArea.Parent, hudArea.LayoutOrder = sideColumn, 1
			hudArea.Size = UDim2.new(1, 0, 0, sizes.hudPixels)
			opponentArea.Visible = false
			bubbleArea.Parent, bubbleArea.LayoutOrder = sideColumn, 2
			bubbleArea.Size = UDim2.new(1, 0, 0, bubblePixels)
			trayArea.Parent, trayArea.LayoutOrder = sideColumn, 3
			trayArea.Size = UDim2.new(1, 0, 1 - hintShare - gapShare, -(sizes.hudPixels + bubblePixels))
			hint.Parent, hint.LayoutOrder = if roomForHint then sideColumn else nil, 4
			hint.Size = UDim2.fromScale(1, hintShare)
			trayLayout.FillDirection = Enum.FillDirection.Vertical
			slotSize = LANDSCAPE.slot
		else
			rootLayout.FillDirection = Enum.FillDirection.Horizontal
			boardArea.LayoutOrder, boardArea.Size = 1, LANDSCAPE.board
			sideColumn.Visible, sideColumn.Size = true, LANDSCAPE.side
			hudArea.Parent, hudArea.LayoutOrder, hudArea.Size = sideColumn, 1, LANDSCAPE.hud
			opponentArea.Visible = false
			trayArea.Parent, trayArea.LayoutOrder, trayArea.Size = sideColumn, 2, LANDSCAPE.tray
			hint.Parent, hint.LayoutOrder, hint.Size = sideColumn, 3, LANDSCAPE.hint
			trayLayout.FillDirection = Enum.FillDirection.Vertical
			slotSize = LANDSCAPE.slot
		end
		for _, child in trayArea:GetChildren() do
			if child:IsA("GuiObject") then
				child.Size = slotSize
			end
		end
		for _, listener in listeners do
			task.spawn(listener, mode)
		end
	end

	local connections = {
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout),
		-- Tray slots are created by TrayView; size them for the current layout as they arrive.
		trayArea.ChildAdded:Connect(function(child)
			if child:IsA("GuiObject") then
				child.Size = slotSize
			end
		end),
	}

	background.Parent = playerGui
	gameGui.Parent = playerGui
	cheers.Parent = playerGui
	overlayBackdrop.Parent = playerGui
	overlay.Parent = playerGui
	applyLayout()

	return {
		hudArea = hudArea,
		boardArea = boardArea,
		trayArea = trayArea,
		opponentArea = opponentArea,
		bubbleArea = bubbleArea,
		dragLayer = dragLayer,
		cheerLayer = cheerLayer,
		hint = hint,
		overlay = overlay,
		overlayBackdrop = overlayBackdrop,
		getMode = function(): LayoutMode
			return mode
		end,
		getVariant = function(): Variant
			return variant
		end,
		setVariant = function(newVariant: Variant)
			if variant ~= newVariant then
				variant = newVariant
				applyLayout()
			end
		end,
		onLayoutChanged = function(callback: (mode: LayoutMode) -> ())
			table.insert(listeners, callback)
		end,
		destroy = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(listeners)
			bubbleArea:Destroy() -- these two are not always in the tree
			hint:Destroy()
			background:Destroy()
			gameGui:Destroy()
			cheers:Destroy()
			overlayBackdrop:Destroy()
			overlay:Destroy()
		end,
	}
end

return Gui
