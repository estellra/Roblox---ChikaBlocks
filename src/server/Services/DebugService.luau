--!strict
-- Studio-only test hook. Creates ServerStorage.ChikaServerDebug (a BindableFunction) so playtests driven
-- through Studio MCP can read the server's copy of a run and compare it with the client's. Does nothing
-- outside Studio.
--
-- Commands: state [userId] | data [userId] | resetdata [userId] | events | addexp [userId] <exp>
--           | setbest [userId] <score>  (userId defaults to the first player; pass nil to skip it)
-- events lists the latest analytics events (onboarding steps and run summaries).
-- resetdata wipes the player's PlayerData_Dev profile (Studio's store) to replay the first-time flow.
-- addexp and setbest change progress the way a run would, claiming milestones and sending the profile.
-- fakepurchase [userId] [productId] [purchaseId] hands the real receipt handler a made-up receipt (default: the first
-- revive product; pass Config.ROTATION_PRODUCT for the rotation pack); the same purchaseId twice shows
-- that a purchase is granted once. A donation product counts as paid at the price Roblox lists for it.
-- boards writes the player's values, reads every leaderboard now (instead of within a minute) and lists them.
-- coopflags [userId] <coopGamesPlayed> <"00".."11"> sets the Co-op games played and the two Co-op tutorial flags (done,
-- rewarded), to try the popup and the reward again; it answers with what they were, to put back.
-- coop lists the Co-op invitations, rooms and rests, every player's CoopBusy and Level attributes, and their Co-op run.
-- coopbot [userId] [moves per second] pairs the player with a practice partner that plays on the server (it also
-- plays again when the game is over); coopbot nil nil afk / back / leave / lost idles it, wakes it, takes it out
-- of the room, or takes it out as if it had left the server.
-- pvpbot [userId] [moves per second] starts a practice PVP match against a bot that plays on the server (it also plays
-- again); pvpbot nil nil afk / back / leave as for coopbot; pvpbot nil <points> queue puts a bot with those rank points
-- in the ranked queue instead. pvp [userId] describes the player's match; pvp nil <n>
-- garbage puts n garbage lines in their queue; pvp nil nil cornered leaves them one move from being stuck; pvp nil nil
-- end ends the match now, as if the clock had run out. pvp nil <n> tutorial starts the PVP tutorial at lesson n; pvp nil
-- <n> lesson jumps to lesson n; pvp nil nil tutorialend ends its match lesson now.
-- pvpflags [userId] <pvp.games> <"000".."111"> sets the ranked games played and the PVP tutorial flags (done, rewarded,
-- hints off), to try the popup, the reward and the in-match tips again; it answers with what they were, to put back.
-- xserver [userId] nil "<args>" drives the shared queue (MatchmakingService.debug): "state", "queue", "fake <userId>",
-- "cancel", "match <userId> ...", "read".
-- arg [userId] nil "<args>" drives the ARG (ArgService): "state", "chapter <n>" (move there, finding nothing),
-- "find <egg>" (as if the server noticed it), "reset" (back to Chapter 01), "ending" (Pacifist long enough ago, then the
-- ending), "show <egg>" (plays rotate, silence or forgotten_move on the client without finding it), "turn <n>" (turns
-- slot 1 n times through the Rotate Secret hook; needs a normal solo run), "idle" (as if the solo run's last move was
-- long ago). Each answers with the state after it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ArgConfig = require("../ArgConfig")
local ArgService = require("./ArgService")
local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require("./DataService")
local GameService = require("./GameService")
local LeaderboardService = require("./LeaderboardService")
local MatchmakingService = require("./MatchmakingService")
local PurchaseService = require("./PurchaseService")
local PvpService = require("./PvpService")
local Progression = require(ReplicatedStorage.Shared.Progression)
local CoopService = require("./CoopService")
local RewardService = require("./RewardService")
local RoomService = require("./RoomService")

local SIZE = Config.GRID_SIZE

local DebugService = {}

local debugReceipts = 0

-- Paid revives per price tier, e.g. "1/0/2".
local function tokenSummary(data: any): string
	return table.concat(data.reviveTokens, "/")
end

local function keys(set: { [string]: boolean }): string
	local list = {}
	for key in set do
		table.insert(list, key)
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- The rank data, for `data`.
local function pvpSummary(pvp: any): string
	if typeof(pvp) ~= "table" then
		return "pvp=missing"
	end
	local pending = if pvp.pending
		then `{pvp.pending.id}(+{pvp.pending.win}/{pvp.pending.draw}/{pvp.pending.loss})`
		else "none"
	local last = if pvp.lastSeason then `{pvp.lastSeason.id}:{pvp.lastSeason.tier}` else "none"
	local medals = {}
	for season, medal in pvp.medals do
		table.insert(medals, `{season}:{medal.tier}`)
	end
	table.sort(medals)
	return `pvp rating={pvp.rating} peak={pvp.peak} games={pvp.games} W{pvp.wins} L{pvp.losses} D{pvp.draws} season={if pvp.season
			== ""
		then "none"
		else pvp.season} seasonGames={pvp.seasonGames} pending={pending} lastSeason={last} medals={if #medals > 0
		then table.concat(medals, ",")
		else "none"}`
end

local function describe(player: Player): string
	local state = GameService.getRuns():peek(player)
	if not state then
		return `no run for {player.Name}`
	end
	local snapshot = state.session
	local rows = {}
	for y = 0, SIZE - 1 do
		local row = table.create(SIZE)
		for x = 0, SIZE - 1 do
			row[x + 1] = if snapshot.cells[y * SIZE + x + 1] == 0 then "." else "#"
		end
		rows[y + 1] = table.concat(row)
	end
	local tray = {}
	for i, id in snapshot.tray do
		tray[i] = if id then id else "-"
	end
	return `run={state.runId} score={snapshot.score} over={snapshot.isOver} moves={snapshot.moveCount} best={state.best} tray={table.concat(
		tray,
		","
	)}\n{table.concat(rows, "\n")}`
end

function DebugService.start(_self: any)
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "ChikaServerDebug"
	bridge.OnInvoke = function(command: string, userId: number?, value: number?, extra: string?): string
		if command == "events" then -- needs no player: it also shows what was logged as one left
			local events = GameService.getRecentEvents()
			return if #events > 0 then table.concat(events, "\n") else "no analytics events yet"
		elseif command == "coop" then -- needs no player either
			local lines = { RoomService.describe() }
			for _, who in Players:GetPlayers() do
				table.insert(lines, CoopService.describe(who))
			end
			return table.concat(lines, "\n")
		end
		local player = if userId then Players:GetPlayerByUserId(userId) else Players:GetPlayers()[1]
		if not player then
			return "no player"
		end
		if command == "state" then
			return describe(player)
		elseif command == "data" then
			local data = DataService.get(player)
			if not data then
				return `{DataService.describeStore()} | no data loaded for {player.Name}`
			end
			return `{DataService.describeStore()} | version={data.version} best={data.bestScore} games={data.gamesPlayed} tutorialDone={data.tutorialDone} onboardingStep={data.onboardingStep} level={data.level} exp={data.exp}/{Progression.expToNext(
				data.level
			)} milestones={keys(data.milestonesClaimed)} badges={keys(data.badgesAwarded)} reviveTokens={tokenSummary(
				data
			)} rotations={data.rotations} donated={data.robuxDonated} coopBest={data.coopBest} coopGames={data.coopGamesPlayed} purchases={#data.purchaseIds} title={Progression.title(
				data.milestonesClaimed
			)} | {pvpSummary(data.pvp)}`
		elseif command == "resetdata" then
			local data = DataService.get(player)
			if not data then
				return "no data loaded"
			end
			data.bestScore, data.gamesPlayed, data.tutorialDone, data.onboardingStep = 0, 0, false, 0
			data.level, data.exp = 1, 0
			data.tutorialRewarded = false
			table.clear(data.milestonesClaimed)
			table.clear(data.badgesAwarded)
			data.reviveTokens = { 0, 0, 0 }
			data.rotations = 0
			data.robuxDonated = 0
			data.coopBest, data.coopGamesPlayed = 0, 0
			data.coopTutorialDone, data.coopTutorialRewarded = false, false
			table.clear(data.cosmetics.owned)
			table.clear(data.cosmetics.equipped)
			player:SetAttribute("BlockSkin", "classic")
			data.pvpTutorialDone, data.pvpTutorialRewarded, data.pvpHintsOff = false, false, false
			table.clear(data.purchaseIds)
			data.weekly.week, data.weekly.bestScore, data.weekly.exp = "", 0, 0
			GameService.getRuns():setBest(player, 0)
			GameService.sendProfile(player)
			RoomService.refresh(player) -- tutorialDone is false again, so the player can't be invited
			return `reset {player.Name}: best=0 games=0 tutorialDone=false onboardingStep=0 level=1 exp=0 milestones=none`
		elseif command == "coopflags" then
			local data = DataService.get(player)
			if not data then
				return "no data loaded"
			end
			local function flag(on: boolean): string
				return if on then "1" else "0"
			end
			local was =
				`coopGames={data.coopGamesPlayed} flags={flag(data.coopTutorialDone)}{flag(data.coopTutorialRewarded)}`
			if value then
				data.coopGamesPlayed = value
			end
			if extra then
				data.coopTutorialDone = string.sub(extra, 1, 1) == "1"
				data.coopTutorialRewarded = string.sub(extra, 2, 2) == "1"
			end
			GameService.sendProfile(player)
			return `was {was} | now coopGames={data.coopGamesPlayed} flags={flag(data.coopTutorialDone)}{flag(
				data.coopTutorialRewarded
			)} level={data.level} exp={data.exp}`
		elseif command == "pvpflags" then
			local data = DataService.get(player)
			if not data then
				return "no data loaded"
			end
			local function flag(on: boolean): string
				return if on then "1" else "0"
			end
			local function flags(): string
				return `pvpGames={data.pvp.games} flags={flag(data.pvpTutorialDone)}{flag(data.pvpTutorialRewarded)}{flag(
					data.pvpHintsOff
				)}`
			end
			local was = flags()
			if value then
				data.pvp.games = value
			end
			if extra then
				data.pvpTutorialDone = string.sub(extra, 1, 1) == "1"
				data.pvpTutorialRewarded = string.sub(extra, 2, 2) == "1"
				data.pvpHintsOff = string.sub(extra, 3, 3) == "1"
			end
			GameService.sendProfile(player)
			return `was {was} | now {flags()} level={data.level} exp={data.exp}`
		elseif command == "coopbot" then
			return CoopService.bot(player, extra or "start", value)
		elseif command == "pvpbot" then
			return PvpService.bot(player, extra or "start", value)
		elseif command == "pvp" then
			return PvpService.debug(player, extra, value)
		elseif command == "xserver" then
			return MatchmakingService.debug(player, extra)
		elseif command == "fakepurchase" then
			local productId = value or Config.REVIVE_PRODUCTS[1]
			debugReceipts += 1
			local decision = PurchaseService.process({
				PlayerId = player.UserId,
				ProductId = productId,
				CurrencySpent = PurchaseService.priceOf(productId),
				PurchaseId = extra or `debug-{debugReceipts}`,
			})
			local data = DataService.get(player)
			return `{decision} reviveTokens={if data then tokenSummary(data) else "?"} rotations={if data
				then data.rotations
				else "?"}`
		elseif command == "arg" then
			local words = string.split(extra or "state", " ")
			local sub = words[1]
			if sub == "chapter" then
				ArgService.debugChapter(player, tonumber(words[2]) or 1)
			elseif sub == "reset" then
				ArgService.debugChapter(player, 1, true)
			elseif sub == "find" then
				if not ArgService.discover(player, words[2] or "") then
					return `not found now: {words[2]} | {ArgService.describe(player)}`
				end
			elseif sub == "ending" then
				local data = DataService.get(player)
				if data then
					ArgService.debugChapter(player, 5)
					data.arg.found.pacifist = os.time() - ArgConfig.ENDING_MIN_SECONDS
					ArgService.discover(player, "ending")
				end
			elseif sub == "show" then
				if not ArgService.debugShow(player, words[2] or "") then
					return `nothing to show for "{words[2]}"`
				end
			elseif sub == "turn" then
				for _ = 1, tonumber(words[2]) or 1 do
					ArgService.turned(player, 1)
				end
			elseif sub == "idle" then
				ArgService.debugIdle(player)
			elseif sub ~= "state" then
				return `unknown arg command "{sub}"`
			end
			return ArgService.describe(player)
		elseif command == "boards" then
			local data = DataService.get(player)
			if data then
				LeaderboardService.flush(player, data)
				task.wait(2) -- the writes run on their own threads
			end
			LeaderboardService.refresh()
			return LeaderboardService.describe()
		elseif command == "addexp" or command == "setbest" then
			local data = DataService.get(player)
			if not data or not value then
				return "no data loaded, or no value given"
			end
			if command == "addexp" then
				Progression.addExp(data, value)
			else
				data.bestScore = value
				GameService.getRuns():setBest(player, value)
			end
			local claimed = {}
			for _, milestone in RewardService.sync(player, data) do
				table.insert(claimed, milestone.id)
			end
			GameService.sendProfile(player)
			return `level={data.level} exp={data.exp} best={data.bestScore} claimed now={table.concat(claimed, ",")}`
		end
		return `unknown command "{command}"`
	end
	bridge.Parent = ServerStorage
end

return DebugService
