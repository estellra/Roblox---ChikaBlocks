--!strict
-- Opens and closes the Liminal Lobby (PHASE10) and tells the server what happens there: entering it (ArgReport
-- "lobby") and reading the house drawing ("house_drawing"); the server decides whether either counts. Opened only
-- through the menu's door (MenuController.setSilent), with the notes of the ArgState at that moment.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require("../Util/Audio")
local GameController = require("./GameController")
local LiminalView = require("../Views/LiminalView")

export type Lobby = LiminalView.Lobby

local LobbyController = {}

local view: LiminalView.LiminalView? = nil
local onClosed: (() -> ())? = nil
local onPlay: (() -> ())? = nil
local ambientBefore: string? = nil

function LobbyController.close()
	if view and view:isOpen() then
		view:close()
		Audio.setAmbient(ambientBefore)
		local callback = onClosed
		onClosed = nil
		if callback then
			callback()
		end
	end
end

-- Opens the Lobby with `lobby`'s notes; `closed` runs when the player goes back, `play` when they start the
-- Pacifist game from it (Chapter 05).
function LobbyController.open(lobby: Lobby, closed: () -> (), play: (() -> ())?)
	if not view or view:isOpen() then
		return
	end
	onClosed, onPlay = closed, play
	ambientBefore = select(2, Audio.extras())
	Audio.setAmbient("wind") -- no music here, only the wind
	local profile = GameController.getProfile()
	view:open(lobby, GameController.getBest(), if profile then profile.level else 1)
	Net.ArgReport:FireServer("lobby")
end

function LobbyController.isOpen(): boolean
	return view ~= nil and view:isOpen()
end

-- For the Studio debug bridge.
function LobbyController.describe(): string
	return if view then view:describe() else "not started"
end

-- For the Studio debug bridge: as if the player pressed note `id`.
function LobbyController.press(id: number): boolean
	return view ~= nil and view:press(id)
end

-- For the Studio debug bridge: into the memory, and the ember to (x, y) as shares of the screen.
function LobbyController.remember()
	if view then
		view:debugRemember()
	end
end
function LobbyController.light(x: number, y: number)
	if view then
		view:debugLight(x, y)
	end
end

function LobbyController.start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	view = LiminalView.new(playerGui, LobbyController.close, function(note: LiminalView.Note)
		if note.drawing then
			Net.ArgReport:FireServer("house_drawing")
		end
	end, function()
		local play = onPlay
		if view and play then
			view:close()
			Audio.setAmbient(ambientBefore)
			onClosed = nil
			play()
		end
	end)
end

return LobbyController
