--!strict
-- Wearing cosmetics: checks EquipCosmetic, saves the choice, sends the profile back and mirrors the block skin
-- onto the Player as an attribute, so an opponent's client can draw their board with it. Also keeps the items the
-- wardrobe has shown (SeenCosmetics), for the menu's "New!".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local DataService = require("./DataService")
local GameService = require("./GameService")
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require("../PlayerData")
local RateLimiter = require("../Util/RateLimiter")
local Validate = require("../Util/Validate")

local DATA_WAIT_SECONDS = 60 -- how long a joining player's data may take before others see them as classic

local CosmeticService = {}

local limiter = RateLimiter.new(5, 5, os.clock)

local function publish(player: Player, data: PlayerData.PlayerData)
	player:SetAttribute("BlockSkin", Cosmetics.equipped(data.cosmetics.equipped, "BlockSkin"))
end

local function onPlayerAdded(player: Player)
	local data = DataService.waitForData(player, DATA_WAIT_SECONDS)
	if data then
		publish(player, data)
		if not data.cosmetics.seen then -- tracking starts now: what they have already isn't new
			data.cosmetics.seen = Cosmetics.visibleSet(data.cosmetics.owned)
			GameService.sendProfile(player)
		end
	end
end

function CosmeticService.start(_self: any)
	Net.EquipCosmetic.OnServerEvent:Connect(function(player: Player, slot: unknown, id: unknown)
		if not limiter:allow(player) then
			return
		end
		local slotName, itemId = Validate.string(slot, 32), Validate.string(id, 64)
		local data = DataService.get(player)
		if not data or not slotName or not itemId then
			return
		end
		if not Cosmetics.canEquip(data.cosmetics.owned, slotName, itemId) then
			return
		end
		data.cosmetics.equipped[slotName] = itemId
		publish(player, data)
		GameService.sendProfile(player)
	end)

	Net.SeenCosmetics.OnServerEvent:Connect(function(player: Player)
		local data = DataService.get(player)
		if not data or not limiter:allow(player) then
			return
		end
		data.cosmetics.seen = Cosmetics.visibleSet(data.cosmetics.owned)
		GameService.sendProfile(player)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
	end)
end

return CosmeticService
