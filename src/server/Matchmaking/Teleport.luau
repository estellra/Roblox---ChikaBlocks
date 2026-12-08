--!strict
-- Teleports for the shared queue (docs/PHASE9.md, M38), the way the roblox-teleport-matchmaking skill makes them:
-- TeleportAsync is tried ATTEMPTS times; a teleport that still fails after it started (TeleportInitFailed) is tried
-- again INIT_RETRIES times when the failure is transient. TeleportService doesn't work in Studio: every call fails.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local ATTEMPTS = 3
local RETRY_DELAY = 1
local FLOOD_DELAY = 15
local INIT_RETRIES = 2

local Teleport = {}

local initRetries: { [Player]: number } = {}
local failed: ((player: Player, why: string) -> ())? = nil

local function attempt(placeId: number, players: { Player }, options: TeleportOptions): (boolean, string?)
	local ok, result = false, nil
	for try = 1, ATTEMPTS do
		ok, result = pcall(function()
			return TeleportService:TeleportAsync(placeId, players, options)
		end)
		if ok then
			return true, nil
		end
		if try < ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	warn(`[ChikaBlock] teleport failed: {result}`)
	return false, tostring(result)
end

local function options(data: { [string]: any }?): TeleportOptions
	local teleportOptions = Instance.new("TeleportOptions")
	if data then
		teleportOptions:SetTeleportData(data)
	end
	return teleportOptions
end

--- Sends the players to the reserved server with this access code. False when it couldn't start.
function Teleport.toReserved(
	players: { Player },
	placeId: number,
	accessCode: string,
	data: { [string]: any }?
): boolean
	local teleportOptions = options(data)
	teleportOptions.ReservedServerAccessCode = accessCode
	return (attempt(placeId, players, teleportOptions))
end

--- Sends the players to a public server of the place; Roblox's matchmaking picks which. False when it couldn't start.
function Teleport.toPublic(players: { Player }, placeId: number, data: { [string]: any }?): boolean
	return (attempt(placeId, players, options(data)))
end

--- Who to tell when a player's teleport failed for good after it started (one listener).
function Teleport.onFailed(callback: (player: Player, why: string) -> ())
	failed = callback
end

TeleportService.TeleportInitFailed:Connect(
	function(player: Player, result: Enum.TeleportResult, message: string, placeId: number, teleportOptions: any)
		local tries = (initRetries[player] or 0) + 1
		local transient = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
		if transient and tries <= INIT_RETRIES then
			initRetries[player] = tries
			task.wait(if result == Enum.TeleportResult.Flooded then FLOOD_DELAY else RETRY_DELAY)
			if player.Parent == Players then
				attempt(placeId, { player }, teleportOptions)
			end
			return
		end
		initRetries[player] = nil
		warn(`[ChikaBlock] teleport of {player.UserId} failed [{result.Name}]: {message}`)
		if failed and player.Parent == Players then
			failed(player, result.Name)
		end
	end
)

Players.PlayerRemoving:Connect(function(player: Player)
	initRetries[player] = nil
end)

return Teleport
