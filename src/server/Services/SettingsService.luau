--!strict
-- The Settings panel's sound sliders: checks SetVolume and saves the level. Nothing is sent back, the client
-- already plays at the new level; the next Profile carries the saved one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require("./DataService")
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require("../PlayerData")
local RateLimiter = require("../Util/RateLimiter")

local SettingsService = {}

local limiter = RateLimiter.new(10, 5, os.clock) -- a slider is saved on release, a gamepad press at a time

function SettingsService.start(_self: any)
	Net.SetVolume.OnServerEvent:Connect(function(player: Player, channel: unknown, level: unknown)
		local data = DataService.get(player)
		if data and limiter:allow(player) then
			PlayerData.setVolume(data, channel, level)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
	end)
end

return SettingsService
