--!strict
-- Cosmetics on this client: wears the block skin named by the profile, and opens the wardrobe from the menu. Wearing
-- something only asks the server (EquipCosmetic); the new Profile it answers with is what changes the screen.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Block = require("../Views/Block")
local BlockSkins = require("../Cosmetics/BlockSkins")
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local GameController = require("./GameController")
local Net = require(ReplicatedStorage.Shared.Net)
local WardrobeView = require("../Views/WardrobeView")

local CosmeticController = {}

local view: WardrobeView.WardrobeView? = nil
local onClosed: (() -> ())? = nil

function CosmeticController.close()
	if view and view:isOpen() then
		view:close()
		local callback = onClosed
		onClosed = nil
		if callback then
			callback()
		end
	end
end

-- Opens the wardrobe; `closed` runs when the player goes back.
function CosmeticController.open(closed: () -> ())
	if view then
		onClosed = closed
		view:open()
	end
end

function CosmeticController.isOpen(): boolean
	return view ~= nil and view:isOpen()
end

function CosmeticController.start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local wardrobe = WardrobeView.new(playerGui, CosmeticController.close, function(slot: Cosmetics.Slot, id: string)
		Net.EquipCosmetic:FireServer(slot, id)
	end)
	view = wardrobe

	local function apply(profile: GameController.Profile)
		local skin = Cosmetics.equipped(profile.cosmetics.equipped, "BlockSkin")
		if skin ~= BlockSkins.equipped then
			BlockSkins.equipped = skin
			Block.repaint(playerGui) -- the menu's floating blocks, and a board left from the last run
		end
		wardrobe:setWardrobe(profile.cosmetics)
	end
	GameController.onProfileChanged(apply)
	local profile = GameController.getProfile()
	if profile then
		apply(profile)
	end

	-- Fetch the atlases up front: a block in an image skin is blank until its image arrives.
	local images = {}
	for _, skin in BlockSkins.images do
		table.insert(images, skin.image)
	end
	ContentProvider:PreloadAsync(images)
end

return CosmeticController
