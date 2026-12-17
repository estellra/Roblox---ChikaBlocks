--!strict
-- Wires the shared queue (Matchmaking/GlobalQueue, docs/PHASE9.md, M38) to Roblox: MemoryStore sorted maps, teleports,
-- the loops, and the match server's side. It knows nothing about any mode: a mode registers what GlobalQueue needs
-- (name, groupSize, group) and what to do around it (startMatch on the match server, onMatched/onDropped in the lobby).
--
-- Lobby (a public or VIP server): publish() puts a player in a mode's shared queue; a heartbeat every
-- HEARTBEAT_SECONDS keeps their entry and teleports them once a pass claims it. A public server also tries every
-- PASS_SECONDS to hold each mode's lock and, while it does, runs that mode's pass.
-- Match server (a reserved server, MatchServer.role): reads its match record, sends away anyone not in it, waits for
-- the players and their data, then calls the mode's startMatch; after ARRIVAL_TIMEOUT it sends those who came back.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require("./DataService")
local GlobalQueue = require("../Matchmaking/GlobalQueue")
local MatchServer = require("../Matchmaking/MatchServer")
local Teleport = require("../Matchmaking/Teleport")

local MM = Config.MATCHMAKING
local LIST_PAGE = 200
local LIST_PAGES = 5 -- at most 1000 waiting entries per mode are read in one pass
local WARN_EVERY = 60
local RETURN_MESSAGE = "This match is over. Rejoin to keep playing."

-- What a mode registers. The first three are GlobalQueue.Mode.
export type Mode = {
	name: string,
	groupSize: number,
	group: (entries: { GlobalQueue.Entry }, now: number) -> { { GlobalQueue.Entry } },
	-- Match server: everyone is in and loaded.
	startMatch: (players: { Player }, record: GlobalQueue.MatchRecord) -> (),
	-- Match server: someone never came. Default: send those who came back to the lobby.
	onCancelled: ((players: { Player }, record: GlobalQueue.MatchRecord) -> ())?,
	-- Lobby: a pass claimed the player and their teleport starts now. What it returns goes as their TeleportData (for
	-- analytics or the UI only: clients can change it).
	onMatched: ((player: Player) -> { [string]: any }?)?,
	-- Lobby: the player is no longer in the shared queue though nobody cancelled (entry expired, teleport failed).
	onDropped: ((player: Player, why: string) -> ())?,
}

-- "cancelled": out of the queue. "claimed": too late, the player is being teleported to their match.
export type CancelResult = "cancelled" | "claimed"

local MatchmakingService = {}

local queue: GlobalQueue.GlobalQueue
local role: MatchServer.Role
local modes: { [string]: Mode } = {}
local waiting: { [Player]: string } = {} -- mode name of each player in a shared queue
local teleporting: { [Player]: string } = {} -- mode name of each player on their way to a match
local leading: { [string]: boolean } = {}
local hosted: { server: MatchServer.MatchServer, record: GlobalQueue.MatchRecord }? = nil
local lastWarn: { [string]: number } = {}

local function warnSometimes(what: string, err: any)
	local now = os.clock()
	if now - (lastWarn[what] or -math.huge) >= WARN_EVERY then
		lastWarn[what] = now
		warn(`[ChikaBlock] matchmaking {what} failed: {err}`)
	end
end

-- Sorted maps, not hash maps: listing a hash map walks its partitions page by page, mostly empty pages that each cost
-- request units (Studio hit the limit with one entry). GetRangeAsync returns up to LIST_PAGE items in one call.
local sortedMaps: { [string]: MemoryStoreSortedMap } = {}
local function sortedMap(name: string): MemoryStoreSortedMap
	local map = sortedMaps[name]
	if not map then
		map = MemoryStoreService:GetSortedMap(name)
		sortedMaps[name] = map
	end
	return map
end

-- GlobalQueue's store: MemoryStore sorted maps, without sort keys (items come back in key order).
local store: GlobalQueue.Store = {
	update = function(map: string, key: string, transform: (any) -> any, ttl: number): (boolean, any)
		local ok, result = pcall(function()
			return sortedMap(map):UpdateAsync(key, function(old: any): any
				return transform(old)
			end, ttl)
		end)
		if not ok then
			warnSometimes("update", result)
			return false, nil
		end
		return true, result
	end,
	get = function(map: string, key: string): (boolean, any)
		local ok, result = pcall(function()
			return (sortedMap(map):GetAsync(key))
		end)
		if not ok then
			warnSometimes("get", result)
			return false, nil
		end
		return true, result
	end,
	list = function(map: string): (boolean, { any })
		local values = {}
		local ok, err = pcall(function()
			local after: { key: string }? = nil
			for _ = 1, LIST_PAGES do
				local items = sortedMap(map):GetRangeAsync(Enum.SortDirection.Ascending, LIST_PAGE, after)
				for _, item in items do
					table.insert(values, item.value)
				end
				if #items < LIST_PAGE then
					break
				end
				after = { key = items[#items].key }
			end
		end)
		if not ok then
			warnSometimes("list", err)
			return false, {}
		end
		return true, values
	end,
}

-- Studio can't reserve servers: a made-up code lets the rest of the flow run (its teleport then fails, as in Studio).
local studioReservations = 0
local function reserve(): (boolean, string?, string?)
	if RunService:IsStudio() then
		studioReservations += 1
		return true, "studio", `studio-{studioReservations}`
	end
	local ok, accessCode, privateServerId = pcall(function()
		return TeleportService:ReserveServerAsync(game.PlaceId)
	end)
	if not ok then
		warnSometimes("reserve", accessCode)
		return false, nil, nil
	end
	return true, accessCode, privateServerId
end

local function dropped(player: Player, modeName: string, why: string)
	local onDropped = modes[modeName].onDropped
	if onDropped then
		onDropped(player, why)
	end
end

--- Sends players to a public server of this place (Roblox picks which), with `data` as their TeleportData (a hint
--- for the UI only: clients can change it). A player who can't be teleported is kicked with a message to rejoin.
function MatchmakingService.returnToLobby(players: { Player }, data: { [string]: any }?)
	if #players == 0 then
		return
	end
	if not Teleport.toPublic(players, game.PlaceId, data) then
		for _, player in players do
			if player.Parent == Players then
				player:Kick(RETURN_MESSAGE)
			end
		end
	end
end

-- A pass claimed the player: they go to their match.
local function goToMatch(player: Player, modeName: string, entry: GlobalQueue.Entry)
	waiting[player] = nil
	teleporting[player] = modeName
	local onMatched = modes[modeName].onMatched
	local data = if onMatched then onMatched(player) else nil
	task.spawn(function()
		local accessCode = entry.accessCode :: string
		if not Teleport.toReserved({ player }, game.PlaceId, accessCode, data) and player.Parent == Players then
			teleporting[player] = nil
			dropped(player, modeName, "teleport")
		end
	end)
end

--- Registers a mode (call from a service's init).
function MatchmakingService.register(mode: Mode)
	assert(modes[mode.name] == nil, `mode {mode.name} registered twice`)
	modes[mode.name] = mode
end

--- This server's role: "public", "private" (VIP) or "match".
function MatchmakingService.role(): MatchServer.Role
	return role
end

--- On a match server, where its match stands ("waiting" for players, "started", "over" after a timeout); nil elsewhere
--- or before its record is read.
function MatchmakingService.hostedPhase(): MatchServer.Phase?
	return if hosted then hosted.server.phase else nil
end

--- Whether the player is in a shared queue or on their way to a match.
function MatchmakingService.isQueued(player: Player): boolean
	return waiting[player] ~= nil or teleporting[player] ~= nil
end

--- Puts the player in the mode's shared queue; `since` is the os.time() they started waiting. False when they can't
--- be (not a lobby, already queued) or the store fails. May yield.
function MatchmakingService.publish(player: Player, modeName: string, rating: number, since: number): boolean
	assert(modes[modeName], `unknown mode {modeName}`)
	if role == "match" or MatchmakingService.isQueued(player) then
		return false
	end
	waiting[player] = modeName
	local ok = queue:publish(modeName, player.UserId, rating, since)
	if not ok and waiting[player] == modeName then
		waiting[player] = nil
	end
	return ok and waiting[player] == modeName
end

--- Takes the player out of their shared queue; "claimed" when a pass took them first (they are being teleported).
--- May yield.
function MatchmakingService.cancel(player: Player): CancelResult
	if teleporting[player] then
		return "claimed"
	end
	local modeName = waiting[player]
	if not modeName then
		return "cancelled"
	end
	waiting[player] = nil
	local status, entry = queue:cancel(modeName, player.UserId)
	if status == "claimed" and entry and player.Parent == Players then
		goToMatch(player, modeName, entry)
		return "claimed"
	end
	return "cancelled"
end

local function heartbeatAll()
	for player, modeName in table.clone(waiting) do
		if waiting[player] ~= modeName then
			continue
		end
		local status, entry = queue:heartbeat(modeName, player.UserId)
		if waiting[player] ~= modeName then
			continue -- cancelled or left meanwhile
		end
		if status == "claimed" and entry then
			goToMatch(player, modeName, entry)
		elseif status == "gone" or status == "cancelled" then
			waiting[player] = nil
			dropped(player, modeName, "expired")
		end -- "waiting", or "error": try again next time (the entry outlives two missed heartbeats)
	end
end

local function passAll()
	for name, mode in modes do
		leading[name] = queue:lead(name)
		if leading[name] then
			local ok, formed = queue:pass(mode)
			for _, match in formed do
				print(`[ChikaBlock] {name}: match {match.matchId} formed for {#match.group} players`)
			end
			if not ok then
				warnSometimes("pass", name)
			end
		end
	end
end

-- Match server: hosts the match of this record.
local function host(record: GlobalQueue.MatchRecord, mode: Mode)
	local server = MatchServer.new({ clock = os.clock, timeout = MM.ARRIVAL_TIMEOUT }, record.userIds)
	hosted = { server = server, record = record }

	local function playersOf(userIds: { number }): { Player }
		local out = {}
		for _, userId in userIds do
			local player = Players:GetPlayerByUserId(userId)
			if player then
				table.insert(out, player)
			end
		end
		return out
	end

	-- check() says "ready" and "timeout" once each, whoever calls it (an arrival or the loop below).
	local function step(): MatchServer.Phase
		local phase = server:check()
		if phase == "ready" then
			mode.startMatch(playersOf(server:present()), record)
		elseif phase == "timeout" then
			local present = playersOf(server:present())
			if mode.onCancelled then
				mode.onCancelled(present, record)
			else
				MatchmakingService.returnToLobby(present, { reason = "opponent_missing" })
			end
		end
		return phase
	end

	local seen: { [Player]: boolean } = {}
	local function onPlayer(player: Player)
		if seen[player] then
			return
		end
		seen[player] = true
		if not server:admits(player.UserId) then
			MatchmakingService.returnToLobby({ player })
			return
		end
		task.spawn(function()
			local data = DataService.waitForData(player, MM.ARRIVAL_TIMEOUT)
			if data and player.Parent == Players then
				server:arrive(player.UserId)
				step()
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		server:leave(player.UserId)
	end)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	while step() == "waiting" do
		task.wait(1)
	end
end

-- Match server: finds this server's record, then hosts it. Without one, everyone goes back to the lobby.
local function runMatchServer()
	local record: GlobalQueue.MatchRecord? = nil
	local deadline = os.clock() + MM.ARRIVAL_TIMEOUT
	while os.clock() < deadline do
		record = queue:record(game.PrivateServerId)
		if record then
			break
		end
		task.wait(1)
	end
	local mode = record and modes[record.mode]
	if record and mode then
		host(record, mode)
		return
	end
	warn(`[ChikaBlock] match server {game.PrivateServerId} has no usable match record`)
	Players.PlayerAdded:Connect(function(player: Player)
		MatchmakingService.returnToLobby({ player }, { reason = "no_match" })
	end)
	MatchmakingService.returnToLobby(Players:GetPlayers(), { reason = "no_match" })
end

function MatchmakingService.init(_self: any)
	role = MatchServer.role(game.PrivateServerId, game.PrivateServerOwnerId)
	queue = GlobalQueue.new({
		store = store,
		clock = os.time,
		jobId = if game.JobId ~= "" then game.JobId else "studio",
		reserve = reserve,
		settings = MM,
	})
end

function MatchmakingService.start(_self: any)
	ReplicatedStorage:SetAttribute("ServerRole", role) -- the client shows a match server's wait instead of the menu
	Players.PlayerRemoving:Connect(function(player: Player)
		local modeName = waiting[player]
		waiting[player] = nil
		teleporting[player] = nil
		if modeName then
			queue:cancel(modeName, player.UserId) -- a claim made meanwhile is left: the match server times out
		end
	end)
	Teleport.onFailed(function(player: Player, why: string)
		local modeName = teleporting[player]
		if modeName then
			teleporting[player] = nil
			dropped(player, modeName, `teleport {why}`)
		end
	end)

	if role == "match" then
		task.spawn(runMatchServer)
		return
	end
	task.spawn(function()
		while true do
			task.wait(MM.HEARTBEAT_SECONDS)
			heartbeatAll()
		end
	end)
	if role == "public" then
		task.spawn(function()
			while true do
				task.wait(MM.PASS_SECONDS)
				passAll()
			end
		end)
	end
end

-- Studio only (DebugService "xserver"): a "debug" mode that pairs anyone in order and starts nothing but a message.
local debugLog: { string } = {}
local function log(line: string)
	print(`[ChikaBlock] xserver: {line}`)
	table.insert(debugLog, line)
	if #debugLog > 20 then
		table.remove(debugLog, 1)
	end
end

local debugMode: Mode = {
	name = "debug",
	groupSize = 2,
	group = function(entries: { GlobalQueue.Entry }): { { GlobalQueue.Entry } }
		local groups = {}
		for i = 1, #entries - 1, 2 do
			table.insert(groups, { entries[i], entries[i + 1] })
		end
		return groups
	end,
	startMatch = function(players: { Player }, record: GlobalQueue.MatchRecord)
		log(`match started with {#players} of {#record.userIds}`)
	end,
	onCancelled = function(players: { Player }, _record: GlobalQueue.MatchRecord)
		log(`match cancelled, {#players} came; sending them back`)
		MatchmakingService.returnToLobby(players, { reason = "opponent_missing" })
	end,
	onMatched = function(player: Player): { [string]: any }?
		log(`{player.UserId} matched, teleporting`)
		return nil
	end,
	onDropped = function(player: Player, why: string)
		log(`{player.UserId} dropped: {why}`)
	end,
}

--- Studio debug: "state" | "queue" (puts the player in the debug mode's shared queue) | "fake <userId> [mode]
--- [rating]" (adds a waiting entry from a made-up server) | "cancel" | "match [mode] <userId> ..." (hosts a made-up
--- match here, as a match server would) | "read [mode]" (lists a mode's queue as stored). The mode defaults to "debug".
function MatchmakingService.debug(player: Player, args: string?): string
	if modes.debug == nil then
		MatchmakingService.register(debugMode)
	end
	local words = string.split(args or "state", " ")
	local command = words[1]
	if command == "queue" then
		return `publish: {MatchmakingService.publish(player, "debug", 1000, os.time())}`
	elseif command == "fake" then
		local userId = tonumber(words[2])
		local modeName = words[3] or "debug"
		if not userId or not modes[modeName] then
			return "fake <userId> [mode] [rating]"
		end
		local fake = GlobalQueue.new({
			store = store,
			clock = os.time,
			jobId = "fake",
			reserve = reserve,
			settings = MM,
		})
		return `fake publish: {fake:publish(modeName, userId, tonumber(words[4]) or 1000, os.time())}`
	elseif command == "cancel" then
		return `cancel: {MatchmakingService.cancel(player)}`
	elseif command == "match" then
		local modeName = if modes[words[2]] then words[2] else "debug"
		local userIds = {}
		for i = 2, #words do
			local userId = tonumber(words[i])
			if userId then
				table.insert(userIds, userId)
			end
		end
		if #userIds == 0 or hosted then
			return "match <userId> ... (once per server)"
		end
		role = "match"
		ReplicatedStorage:SetAttribute("ServerRole", role)
		task.spawn(host, { mode = modeName, userIds = userIds, createdAt = os.time() }, modes[modeName])
		return `hosting a match for {table.concat(userIds, ",")}`
	elseif command == "read" then
		local ok, values = store.list(GlobalQueue.queueMap(words[2] or "debug"))
		local lines = { `list ok={ok} n={#values}` }
		for _, value in values do
			table.insert(lines, `{value.userId} {value.state} job={value.jobId} match={value.matchId}`)
		end
		return table.concat(lines, "\n")
	end
	local waitingList = {}
	for who, modeName in waiting do
		table.insert(waitingList, `{who.UserId}:{modeName}`)
	end
	local leads = {}
	for name, on in leading do
		table.insert(leads, `{name}={on}`)
	end
	local match = if hosted
		then `{hosted.server.phase} present={table.concat(hosted.server:present(), ",")}`
		else "none"
	return `role={role} waiting={table.concat(waitingList, ",")} leading={table.concat(leads, ",")} match={match}\n{table.concat(
		debugLog,
		"\n"
	)}`
end

return MatchmakingService
