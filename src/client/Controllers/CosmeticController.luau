--!strict
-- Cosmetics on this client: wears the block skin named by the profile, and opens the wardrobe from the menu. Wearing
-- something only asks the server (EquipCosmetic); the new Profile it answers with is what changes the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require("../Util/Audio")
local Block = require("../Views/Block")
local BlockSkins = require("../Cosmetics/BlockSkins")
local ComboPopup = require("../Views/ComboPopup")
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

-- The keepsake images (sent after the ending), for the Moonlit Keepsake and River's Sketchbook cards.
function CosmeticController.setKeepsake(keepsake: { pc: string, board: string }?)
	if view then
		view:setPictures(if keepsake then keepsake.pc else "", if keepsake then keepsake.board else "")
	end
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
		ComboPopup.style = Cosmetics.equipped(profile.cosmetics.equipped, "ComboFx")
		Audio.wearMusicBox(Cosmetics.equipped(profile.cosmetics.equipped, "Sfx") == "musicbox")
		-- BoardTheme "sketchbook": ArgController, which has its image (sent after the ending only).
		wardrobe:setWardrobe(profile.cosmetics)
	end
	GameController.onProfileChanged(apply)
	local profile = GameController.getProfile()
	if profile then
		apply(profile)
	end
end

return CosmeticController
