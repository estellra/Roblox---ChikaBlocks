--!strict
-- Main menu flow: shown when the game loads and whenever the player picks Menu on the game over panel.
-- A player who hasn't had the tutorial is taken from it straight into the tutorial.
-- Play starts the tutorial run until the player has finished it once, then normal runs; the Tutorial button
-- always starts the tutorial run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Net = require(ReplicatedStorage.Shared.Net)
local Progression = require(ReplicatedStorage.Shared.Progression)
local CoopController = require("./CoopController")
local CosmeticController = require("./CosmeticController")
local GameController = require("./GameController")
local LeaderboardController = require("./LeaderboardController")
local LobbyController = require("./LobbyController")
local MenuView = require("../Views/MenuView")
local PvpTutorialHooks = require("../Util/PvpTutorialHooks")
local QueueController = require("./QueueController")
local SettingsController = require("./SettingsController")
local RedeemController = require("./RedeemController")
local SupportController = require("./SupportController")
local Audio = require("../Util/Audio")

local MenuController = {}

local menu: MenuView.MenuView? = nil
local leaving = false -- the menu and its screens are being closed for a game: closing one must not bring the menu back

-- Leaves the menu and starts a run: `mode` if given, otherwise the tutorial until it has been done once.
function MenuController.play(mode: GameController.RunMode?)
	local profile = GameController.getProfile()
	local runMode: GameController.RunMode = mode or if profile and profile.tutorialDone then "normal" else "tutorial"
	MenuController.hide()
	GameController.startRun(runMode)
end

local function refresh(view: MenuView.MenuView)
	local profile = GameController.getProfile()
	if profile then
		view:setReady(
			GameController.getBest(),
			profile.level,
			profile.title,
			profile.exp / Progression.expToNext(profile.level)
		)
		view:setNewCosmetic(Cosmetics.hasNew(profile.cosmetics))
	end
end

function MenuController.show()
	if not menu or leaving then
		return
	end
	refresh(menu) -- the best may have gone up during the last run
	Audio.setMusic("menu")
	menu:show()
end

function MenuController.hide()
	if menu then
		menu:hide()
	end
end

-- A game starts that the player didn't ask for from the menu (a Co-op invitation was accepted): the menu and
-- whatever screen is open from it go away.
function MenuController.leaveForGame()
	leaving = true
	LeaderboardController.close()
	SupportController.close()
	RedeemController.close()
	LobbyController.close()
	CosmeticController.close()
	SettingsController.close()
	CoopController.dismiss()
	QueueController.dismiss()
	PvpTutorialHooks.closeAll() -- the rules page opened from the queue, or the tutorial popup
	leaving = false
	MenuController.hide()
end

-- Swaps the menu for the leaderboard screen; going back brings the menu back.
function MenuController.openLeaderboard()
	MenuController.hide()
	LeaderboardController.open(MenuController.show)
end

-- Swaps the menu for the Support screen; going back brings the menu back.
function MenuController.openSupport()
	MenuController.hide()
	SupportController.open(MenuController.show)
end

-- Swaps the menu for the Enter code screen; going back brings the menu back.
function MenuController.openCodes()
	MenuController.hide()
	RedeemController.open(MenuController.show)
end

-- Swaps the menu for the wardrobe; going back brings the menu back. Whatever it shows is seen from now on.
function MenuController.openWardrobe()
	if menu then
		menu:setNewCosmetic(false)
	end
	local profile = GameController.getProfile()
	if profile and Cosmetics.hasNew(profile.cosmetics) then
		Net.SeenCosmetics:FireServer()
	end
	MenuController.hide()
	CosmeticController.open(MenuController.show)
end

-- Swaps the menu for the Settings panel; going back brings the menu back.
function MenuController.openSettings()
	MenuController.hide()
	SettingsController.open(MenuController.show)
end

-- Swaps the menu for the Co-op screen; going back brings the menu back. A player who hasn't had the Co-op tutorial
-- is offered it first.
function MenuController.openCoop()
	local function open()
		MenuController.hide()
		CoopController.open(MenuController.show)
	end
	if CoopController.shouldOfferTutorial() then
		CoopController.offerTutorial(open)
	else
		open()
	end
end

-- Swaps the menu for the ranked queue screen (the player joins the queue); going back brings the menu back.
function MenuController.openRanked(note: string?)
	MenuController.hide()
	QueueController.open(MenuController.show, note)
end

-- The menu's Ranked button: a player who hasn't had the PVP tutorial is offered it first (M33).
local function pressRanked()
	if not PvpTutorialHooks.offer(MenuController.openRanked) then
		MenuController.openRanked()
	end
end

export type Lobby = LobbyController.Lobby

-- The Silence Secret's look on the menu, with the Liminal Lobby's door when `lobby` is given (see MenuView.setSilent):
-- pressing it swaps the menu for the Lobby, with the notes `lobby()` gives at that moment.
function MenuController.setSilent(on: boolean, lobby: (() -> Lobby)?)
	if menu then
		menu:setSilent(
			on,
			if lobby
				then function()
					MenuController.openLobby(lobby())
				end
				else nil
		)
	end
end

-- Swaps the menu for the Liminal Lobby; its Play button (Chapter 05) starts a memory run.
function MenuController.openLobby(lobby: Lobby)
	MenuController.hide()
	LobbyController.open(lobby, MenuController.show, function()
		MenuController.play("memory")
	end)
end

-- After the ending, while the Moonlit Keepsake is worn: the Keepsake Menu (see MenuView.setKeepsake).
function MenuController.setKeepsake(keepsake: MenuView.Keepsake?, house: { any }?)
	if menu then
		menu:setKeepsake(keepsake, house)
	end
end

-- For the Studio debug bridge: opens the Keepsake Menu's Polaroid (true), closes it (false) or neither (nil); returns
-- whether it is open.
function MenuController.debugPhoto(open: boolean?): boolean
	if not menu then
		return false
	end
	if open == true then
		menu:openPhoto()
	elseif open == false then
		menu:closePhoto()
	end
	return menu:isPhotoOpen()
end

-- For the Studio debug bridge (see MenuView.pressDoor).
function MenuController.debugPressDoor(): boolean
	return menu ~= nil and menu:pressDoor()
end

function MenuController.isLobbyOpen(): boolean
	return LobbyController.isOpen()
end

-- True on the menu, on screens opened from it (the leaderboard, the Support, Enter code, Liminal Lobby, wardrobe, Co-op and
-- queue screens) and
-- while the Co-op or PVP tutorial popup is up.
function MenuController.isOpen(): boolean
	return (menu ~= nil and menu:isOpen())
		or LeaderboardController.isOpen()
		or SupportController.isOpen()
		or RedeemController.isOpen()
		or LobbyController.isOpen()
		or CosmeticController.isOpen()
		or (SettingsController.isOpen() and not GameController.isPaused()) -- opened from the menu, not the pause panel
		or CoopController.isOpen()
		or CoopController.isPrompting()
		or PvpTutorialHooks.isPrompting()
		or QueueController.isOpen()
end

function MenuController.start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local view = MenuView.new(
		playerGui,
		function()
			MenuController.play()
		end,
		MenuController.openLeaderboard,
		function()
			MenuController.play("tutorial")
		end,
		MenuController.openSupport,
		MenuController.openCoop,
		pressRanked,
		MenuController.openWardrobe,
		MenuController.openSettings,
		MenuController.openCodes
	)
	-- A locked Ranked (level too low) still offers the PVP tutorial, which needs no level; then says why it is locked.
	view:setRankedLockedHandler(function(showNote: () -> ())
		if not PvpTutorialHooks.offer(showNote) then
			showNote()
		end
	end)
	local function refreshModes()
		view:setModes(QueueController.isAvailable(), CoopController.isAvailable())
		view:setRankedLock(QueueController.lockReason())
	end
	refreshModes()
	QueueController.onAvailabilityChanged(refreshModes)
	menu = view
	-- A player who hasn't had the tutorial goes straight into it, once, when their first Profile says so.
	local routed = false
	local function routeNewPlayer()
		local profile = GameController.getProfile()
		if routed or not profile then
			return
		end
		routed = true
		if not profile.tutorialDone then
			MenuController.leaveForGame() -- whatever they opened while the profile was loading
			MenuController.play("tutorial")
		end
	end
	GameController.onProfileChanged(function()
		refresh(view)
		view:setRankedLock(QueueController.lockReason())
		routeNewPlayer()
	end)
	GameController.onMenuRequested(MenuController.show)
	refresh(view) -- the profile may have arrived before this controller started
	-- Where the shared queue sent the player (docs/PHASE9.md): a match server waits for the opponent; back from one
	-- with Queue again (or after the match fell through), the queue screen opens again. TeleportData is only a hint.
	local hint = TeleportService:GetLocalPlayerTeleportData()
	if ReplicatedStorage:GetAttribute("ServerRole") == "match" then
		QueueController.showArrival(MenuController.show)
	elseif typeof(hint) == "table" and hint.requeue == true then
		MenuController.openRanked(if hint.reason == "opponent_missing" then "Your opponent couldn't join." else nil)
	else
		MenuController.show()
	end
	Net.ClientReady:FireServer()
	routeNewPlayer() -- after ClientReady, so the onboarding funnel logs the menu before the run
end

return MenuController
