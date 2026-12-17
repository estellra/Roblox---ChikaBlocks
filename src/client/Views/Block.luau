--!strict
-- The look of one block. In the classic skin, as in the mockups: a pastel fill, an edge in a darker tone of the same
-- color and a small white shine in the top left corner. In an image skin (see Cosmetics/BlockSkins) the frame is
-- see-through and a face image, a bit bigger than the block, stands in for all three. Empty board cells are plain.
-- Callers create the Frame (with its size and corners); decorate() adds the parts, paint() colors them.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local BlockSkins = require("../Cosmetics/BlockSkins")
local Theme = require("./Theme")
local create = require("./Create")

local SHINE_TRANSPARENCY = 0.4
-- Empty cells on a board paper (BoardView.setPaper): a cream wash that lets the paper show (the Sketchbook manifest).
local PAPER_EMPTY = Color3.fromHex("#efe3cb")
local PAPER_EMPTY_TRANSPARENCY = 0.72
local EDGE_THICKNESS = 2

local Block = {}

local function parts(block: Frame): (UIStroke, Frame, ImageLabel)
	return block:FindFirstChild("Edge") :: UIStroke,
		block:FindFirstChild("Shine") :: Frame,
		block:FindFirstChild("Face") :: ImageLabel
end

-- Image skins whose atlas was asked for. Each is fetched the first time a block is painted in it, not all at start.
local fetched: { [string]: boolean } = {}

-- Fetches a skin's atlas through `face`, which shows it (PreloadAsync fails on a bare image id string). If it can't
-- be had (taken down, or too slow), the skin's blocks are drawn classic from then on.
local function fetch(id: string, face: ImageLabel)
	if fetched[id] then
		return
	end
	fetched[id] = true
	task.spawn(function()
		ContentProvider:PreloadAsync({ face }, function(_, status: Enum.AssetFetchStatus)
			if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
				warn(`Block skin {id} failed to load ({status.Name}); drawing it as classic`)
				BlockSkins.broken[id] = true
				Block.repaint(Players.LocalPlayer:WaitForChild("PlayerGui"))
			end
		end)
	end)
end

-- The image skin this block is drawn in: its own (an opponent's), or the local player's. Nil for classic.
local function imageSkin(block: Frame): (BlockSkins.ImageSkin?, string)
	local id = (block:GetAttribute("Skin") :: string?) or BlockSkins.equipped
	local art = BlockSkins.images[id]
	return if BlockSkins.broken[id] then nil else art, id
end

-- Applies the block's fade to whatever it shows now.
local function applyFade(block: Frame)
	local transparency = (block:GetAttribute("Fade") :: number?) or 0
	local edge, shine, face = parts(block)
	local paper = block:GetAttribute("Paper") and block:GetAttribute("Color") == 0
	block.BackgroundTransparency = if face.Visible
		then 1
		elseif paper then math.max(transparency, PAPER_EMPTY_TRANSPARENCY)
		else transparency
	edge.Transparency = transparency
	shine.BackgroundTransparency = math.max(SHINE_TRANSPARENCY, transparency)
	face.ImageTransparency = transparency
end

function Block.decorate(block: Frame)
	create("UIStroke", {
		Name = "Edge",
		Thickness = EDGE_THICKNESS,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Theme.Colors.Outline,
		Enabled = false,
		Parent = block,
	})
	create("Frame", {
		Name = "Shine",
		Position = UDim2.fromScale(0.16, 0.14),
		Size = UDim2.fromScale(0.3, 0.13),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = SHINE_TRANSPARENCY,
		BorderSizePixel = 0,
		Visible = false,
		Parent = block,
	}, { create("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	create("ImageLabel", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = block,
	})
end

-- Colors the block as piece color `color` (1..Config.COLOR_COUNT, or PVP garbage), or as an empty cell for 0.
-- `skin` draws it in someone else's block skin; without it the local player's is used.
function Block.paint(block: Frame, color: number, skin: string?)
	block:SetAttribute("Color", color) -- for repaint() and accent()
	block:SetAttribute("Skin", skin)
	local edge, shine, face = parts(block)
	local art, id = imageSkin(block)
	art = if color ~= 0 then art else nil
	face.Visible = art ~= nil
	edge.Enabled = color ~= 0 and art == nil
	shine.Visible = edge.Enabled
	if art then
		local offset = art.offsets[color]
		face.Image = art.image
		fetch(id, face)
		face.ImageRectOffset = Vector2.new(offset[1], offset[2])
		face.ImageRectSize = Vector2.new(art.tile, art.tile)
		face.Size = UDim2.fromScale(art.faceScale, art.faceScale)
	elseif color == 0 then
		block.BackgroundColor3 = if block:GetAttribute("Paper") then PAPER_EMPTY else Theme.Colors.CellEmpty
	else
		block.BackgroundColor3 = Theme.Colors.Pieces[color]
		edge.Color = Theme.Colors.PieceOutlines[color]
	end
	applyFade(block)
end

-- Repaints every block already painted under `root`, after the local player's skin changed.
function Block.repaint(root: Instance)
	for _, child in root:GetDescendants() do
		local color = child:GetAttribute("Color")
		if child:IsA("Frame") and typeof(color) == "number" then
			Block.paint(child, color, child:GetAttribute("Skin") :: string?)
		end
	end
end

-- Fades the whole block (fill, edge, shine and face); 0 is solid, 1 invisible.
function Block.setTransparency(block: Frame, transparency: number)
	block:SetAttribute("Fade", transparency)
	applyFade(block)
end

-- Turns a painted block white as it goes (a cleared cell).
function Block.flash(block: Frame, info: TweenInfo)
	local edge, _, face = parts(block)
	if face.Visible then
		block.BackgroundColor3 = Color3.new(1, 1, 1) -- still see-through; the tween brings it in
	end
	TweenService:Create(block, info, { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0 }):Play()
	TweenService:Create(edge, info, { Transparency = 1 }):Play()
	TweenService:Create(face, info, { ImageTransparency = 1 }):Play()
end

-- Outlines a filled block in `color`, `thickness` wide, then settles back to its normal edge over `info`.
function Block.accent(block: Frame, color: Color3, thickness: number, info: TweenInfo)
	local edge = parts(block)
	local value = block:GetAttribute("Color") :: number
	local art = imageSkin(block)
	edge.Color, edge.Thickness = color, thickness
	edge.Enabled, edge.Transparency = true, 0
	TweenService:Create(edge, info, {
		Color = if art then Color3.fromHex(art.outlines[value]) else Theme.Colors.PieceOutlines[value],
		Thickness = EDGE_THICKNESS,
		Transparency = if art then 1 else 0, -- an image skin has no edge of its own
	}):Play()
end

return Block
