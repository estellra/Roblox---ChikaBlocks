--!strict
-- Redeem codes: answers RedeemCode. Checks the code against the server-only catalog (RedeemCatalog) with the rule in
-- Shared.RedeemCodes, gives the rewards and answers with RedeemResult. Guessing is slowed down: after too many codes
-- that don't exist, the player has to wait a while before trying again.
-- ARG codes (PHASE10) come first: an open one answers with the Echo's line ("echo": no reward, nothing recorded, so it
-- can be typed again); one not open yet answers and counts exactly like a code that doesn't exist.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arg = require("../Arg")
local ArgService = require("./ArgService")
local DataService = require("./DataService")
local GameService = require("./GameService")
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require("../PlayerData")
local Progression = require(ReplicatedStorage.Shared.Progression)
local RateLimiter = require("../Util/RateLimiter")
local RedeemCatalog = require("../RedeemCatalog")
local RedeemCodes = require(ReplicatedStorage.Shared.RedeemCodes)
local RewardService = require("./RewardService")
local RoomService = require("./RoomService")

local MISSES = 5 -- wrong codes allowed in MISS_WINDOW_SECONDS before the cooldown
local MISS_WINDOW_SECONDS = 60
local COOLDOWN_SECONDS = 30

local RedeemService = {}

local catalog = RedeemCatalog :: { [string]: RedeemCodes.Entry }
local requests = RateLimiter.new(5, 5, os.clock) -- beyond this the request is dropped (the client waits for one at a time)
local misses = RateLimiter.new(MISSES, MISS_WINDOW_SECONDS, os.clock)
local blockedUntil: { [Player]: number } = {}

-- How each kind of reward is given. A new kind needs an entry here and in RedeemCodes.REWARD_KINDS.
local GRANTS: { [RedeemCodes.RewardKind]: (data: PlayerData.PlayerData, amount: number) -> () } = {
	exp = function(data, amount)
		Progression.addExp(data, amount)
	end,
	rotations = function(data, amount)
		PlayerData.addRotations(data, amount)
	end,
	revive = function(data, amount)
		for _ = 1, amount do
			PlayerData.addReviveToken(data, #data.reviveTokens) -- the top tier, which pays for any revive
		end
	end,
}

local function redeem(player: Player, raw: unknown): RedeemCodes.Result
	local now = os.clock()
	local blocked = blockedUntil[player]
	if blocked and blocked > now then
		return { status = "cooldown", retryIn = math.ceil(blocked - now) }
	end
	local data = DataService.get(player)
	if not data then
		return { status = "unavailable" }
	end
	local code = RedeemCodes.clean(raw)
	local result: RedeemCodes.Result
	if Arg.isCode(code) then
		local line, found = Arg.enterCode(data.arg, code, os.time())
		result = if line then { status = "echo", line = line } else { status = "invalid" }
		for _, egg in found do
			ArgService.found(player, data, egg.id, egg.opened)
		end
	else
		result = RedeemCodes.redeem(data.redeemed, code, os.time(), catalog, function(reward: RedeemCodes.Reward)
			GRANTS[reward.kind](data, reward.amount)
		end)
	end
	if result.status == "invalid" and not misses:allow(player) then
		blockedUntil[player] = now + COOLDOWN_SECONDS
		return { status = "cooldown", retryIn = COOLDOWN_SECONDS }
	end
	if result.status == "ok" then
		RewardService.sync(player, data) -- the EXP may have reached a level milestone
		GameService.sendProfile(player)
		RoomService.refresh(player) -- the level others see may have gone up
	end
	return result
end

function RedeemService.start(_self: any)
	for _, kind in RedeemCodes.REWARD_KINDS do
		assert(GRANTS[kind], `RedeemService can't give rewards of kind {kind}`)
	end
	for code in catalog do
		assert(not Arg.isCode(code), `{code} is both a redeem code and an ARG code`)
	end
	Net.RedeemCode.OnServerEvent:Connect(function(player: Player, raw: unknown)
		if requests:allow(player) then
			Net.RedeemResult:FireClient(player, redeem(player, raw))
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		requests:forget(player)
		misses:forget(player)
		blockedUntil[player] = nil
	end)
end

return RedeemService
