--!strict
-- Sound settings on this client: plays at the profile's volume levels and opens the Settings panel, from the menu
-- (MenuController) or the pause panel (GameController). A slider changes the sound right away; once it settles the
-- level is saved with SetVolume. After the player has moved a slider, this client's level wins over a Profile that
-- may have left the server before the save arrived.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require("../Util/Audio")
local GameController = require("./GameController")
local Net = require(ReplicatedStorage.Shared.Net)
local SettingsView = require("../Views/SettingsView")

local SettingsController = {}

local view: SettingsView.SettingsView? = nil
local onClosed: (() -> ())? = nil
local changed: { [Audio.Channel]: boolean } = {} -- channels the player has set during this session
local commitLevel: ((channel: Audio.Channel, level: number) -> ())? = nil

function SettingsController.close()
	if view and view:isOpen() then
		view:close()
		local callback = onClosed
		onClosed = nil
		if callback then
			callback()
		end
	end
end

-- Opens the panel; `closed` runs when the player goes back.
function SettingsController.open(closed: () -> ())
	if view then
		onClosed = closed
		view:setLevels({ music = Audio.getVolume("music"), sfx = Audio.getVolume("sfx") })
		view:open()
	end
end

-- For the Studio debug bridge: as if the player had let go of a slider at `level`.
function SettingsController.debugSet(channel: Audio.Channel, level: number)
	if commitLevel then
		commitLevel(channel, level)
	end
end

-- A faint line in the open panel (the Lobby's hint, PHASE10); nothing when it is closed.
function SettingsController.whisper(line: string)
	if view and view:isOpen() then
		view:whisper(line)
	end
end

function SettingsController.isOpen(): boolean
	return view ~= nil and view:isOpen()
end

function SettingsController.start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local function preview(channel: Audio.Channel, level: number)
		Audio.setVolume(channel, level)
		if channel == "sfx" then
			Audio.play("click") -- so the player hears the new level
		end
	end
	local function commit(channel: Audio.Channel, level: number)
		Audio.setVolume(channel, level)
		changed[channel] = true
		Net.SetVolume:FireServer(channel, level)
	end
	commitLevel = commit
	view = SettingsView.new(playerGui, SettingsController.close, preview, commit)

	local function apply(profile: GameController.Profile)
		local volume = profile.volume
		if not volume then
			return
		end
		for _, channel in { "music", "sfx" } :: { Audio.Channel } do
			if not changed[channel] then
				Audio.setVolume(channel, volume[channel])
			end
		end
		if view and not view:isOpen() then
			view:setLevels({ music = Audio.getVolume("music"), sfx = Audio.getVolume("sfx") })
		end
	end
	GameController.onProfileChanged(apply)
	local profile = GameController.getProfile()
	if profile then
		apply(profile)
	end
	GameController.onSettingsRequested(SettingsController.open)
end

return SettingsController
