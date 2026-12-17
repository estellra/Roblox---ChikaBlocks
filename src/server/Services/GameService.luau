--!strict
-- Owns every player's run on the server. The rules (validation, rate limits, outcomes) live in GameRuns;
-- this service wires them to the remotes, to player lifetime, to the saved data (best score, games
-- played, tutorial progress, EXP and level), to milestone rewards (RewardService) and to analytics
-- (Telemetry decides what to log). A run's EXP is credited as its score grows, so a run left halfway
-- still counts.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CoopRuns = require("../CoopRuns")
local Arg = require("../Arg")
local ArgContent = require("../ArgContent")
local ArgService = require("./ArgService")
local DataService = require("./DataService")
local GameRuns = require("../GameRuns")
local LeaderboardService = require("./LeaderboardService")
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require("../PlayerData")
local Progression = require(ReplicatedStorage.Shared.Progression)
local RateLimiter = require("../Util/RateLimiter")
local RewardService = require("./RewardService")
local Seasons = require("../Seasons")
local Telemetry = require("../Telemetry")

local IS_STUDIO = RunService:IsStudio()
local DATA_WAIT_SECONDS = 15 -- how long a request waits for the player's saved data to load
local MAX_RECENT_EVENTS = 50 -- analytics events kept in Studio for the debug bridge
local RUN_FLUSH_GAP_SECONDS = 20 -- at least this long between a player's leaderboard writes after runs
local CUSTOM_FIELDS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

export type Profile = {
	best: number,
	gamesPlayed: number,
	tutorialDone: boolean,
	coopTutorialDone: boolean, -- no popup offering the Co-op tutorial
	pvpTutorialDone: boolean, -- no popup offering the PVP tutorial
	pvpTutorialCompleted: boolean, -- played to the end (the in-match tips stop)
	pvpHints: boolean, -- the in-match tips are on
	level: number,
	exp: number,
	rotations: number, -- bought rotations left
	donated: number, -- Robux given through donation products
	title: string?,
	rank: Rank, -- ranked PVP
	cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string }, seen: { [string]: boolean }? },
	volume: PlayerData.Volume,
}

-- The player's rank, for the menu and the queue screen.
export type Rank = {
	rating: number,
	tier: string,
	wins: number,
	losses: number,
	draws: number,
	season: string, -- "" before the first ranked game
	seasonGames: number,
}

-- What a finished run earned, for the game over panel.
export type RunRewards = {
	expGained: number,
	levelBefore: number,
	expBefore: number,
	level: number,
	exp: number,
	titles: { string }, -- unlocked during the run, in rank order
	rotations: number?, -- given for completing the tutorial the first time, with `revives`
	revives: number?,
}

-- Progress during the player's current run.
type RunProgress = { expGranted: number, levelBefore: number, expBefore: number, titles: { string } }

local GameService = {}

local runs: GameRuns.GameRuns
local telemetry: Telemetry.Telemetry
local profileLimiter = RateLimiter.new(2, 1, os.clock)
local readyLimiter = RateLimiter.new(1, 5, os.clock)
local skipLimiter = RateLimiter.new(1, 2, os.clock)
local runProgress: { [Player]: RunProgress } = {}
local waitingToStart: { [Player]: true } = {} -- cleared when waitForData returns, which it does when they leave
local gameOverListeners: { (player: Player, runId: number) -> () } = {}
local tutorialDoneListeners: { (player: Player) -> () } = {}
local recentEvents: { string } = {}

local function remember(line: string)
	if IS_STUDIO then
		table.insert(recentEvents, line)
		if #recentEvents > MAX_RECENT_EVENTS then
			table.remove(recentEvents, 1)
		end
	end
end

-- Analytics calls must never break the game, so failures are only reported in Studio.
local function logSafely(what: string, call: () -> ())
	local ok, err = pcall(call)
	if not ok and IS_STUDIO then
		warn(`[ChikaBlock] analytics {what} failed: {err}`)
	end
end

local analyticsSink: Telemetry.Sink = {
	onboardingStep = function(player: Player, step: number, name: string)
		remember(`onboarding {step} {name} ({player.Name})`)
		logSafely(name, function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
		end)
	end,
	funnel = function(player: Player, funnel: string, session: string, step: number, name: string)
		remember(`{funnel} {step} {name} [{session}] ({player.Name})`)
		logSafely(funnel, function()
			AnalyticsService:LogFunnelStepEvent(player, funnel, session, step, name)
		end)
	end,
	custom = function(player: Player, name: string, value: number, fields: { string })
		local customFields = {}
		for i, field in fields do
			customFields[CUSTOM_FIELDS[i]] = field
		end
		remember(`{name}={value} [{table.concat(fields, ",")}] ({player.Name})`)
		logSafely(name, function()
			AnalyticsService:LogCustomEvent(player, name, value, customFields)
		end)
	end,
}

local function profileOf(player: Player, data: PlayerData.PlayerData): Profile
	return {
		best = math.max(runs:getBest(player), data.bestScore),
		gamesPlayed = data.gamesPlayed,
		tutorialDone = data.tutorialDone,
		coopTutorialDone = PlayerData.coopTutorialDone(data),
		pvpTutorialDone = PlayerData.pvpTutorialDone(data),
		pvpTutorialCompleted = data.pvpTutorialRewarded,
		pvpHints = not data.pvpHintsOff,
		level = data.level,
		exp = data.exp,
		rotations = data.rotations,
		donated = data.robuxDonated,
		-- After the ARG's ending the title reads ArgContent.TITLE; the leaderboard keeps the milestone title.
		title = if data.arg.chapter >= Arg.ENDED then ArgContent.TITLE else Progression.title(data.milestonesClaimed),
		rank = {
			rating = data.pvp.rating,
			tier = Seasons.tier(Config.PVP.TIERS, data.pvp.rating),
			wins = data.pvp.wins,
			losses = data.pvp.losses,
			draws = data.pvp.draws,
			season = data.pvp.season,
			seasonGames = data.pvp.seasonGames,
		},
		cosmetics = data.cosmetics,
		volume = data.volume,
	}
end

-- Credits the EXP the run's score has earned since the last move and claims any milestone reached.
local function creditProgress(player: Player, data: PlayerData.PlayerData, score: number)
	local progress = runProgress[player]
	local gained = 0
	if progress then
		local earned = Progression.expForScore(score)
		if earned > progress.expGranted then
			gained = earned - progress.expGranted
			Progression.addExp(data, gained)
			progress.expGranted = earned
		end
	end
	LeaderboardService.recordRun(data, score, gained)
	for _, milestone in RewardService.sync(player, data) do
		if progress then
			table.insert(progress.titles, milestone.title)
		end
	end
end

local function rewardsOf(progress: RunProgress, data: PlayerData.PlayerData): RunRewards
	return {
		expGained = progress.expGranted,
		levelBefore = progress.levelBefore,
		expBefore = progress.expBefore,
		level = data.level,
		exp = data.exp,
		titles = progress.titles,
	}
end

local function notifyGameOver(player: Player, runId: number)
	for _, listener in gameOverListeners do
		task.spawn(listener, player, runId)
	end
end

local function notifyTutorialDone(player: Player)
	for _, listener in tutorialDoneListeners do
		task.spawn(listener, player)
	end
end

-- The player has completed the tutorial: marks it done, grants the reward the first time and tells the client
-- what it earned (RunRewards, for the "Tutorial complete" panel).
local function completeTutorial(player: Player, data: PlayerData.PlayerData, runId: number)
	local progress: RunProgress = { expGranted = 0, levelBefore = data.level, expBefore = data.exp, titles = {} }
	PlayerData.markTutorialDone(data)
	local first = PlayerData.claimTutorialReward(data)
	if first then
		-- Level EXP only: it isn't score, so the weekly boards don't count it.
		progress.expGranted = Config.TUTORIAL.REWARD_EXP
		Progression.addExp(data, progress.expGranted)
		PlayerData.addRotations(data, Config.TUTORIAL.REWARD_ROTATIONS)
		for _ = 1, Config.TUTORIAL.REWARD_REVIVES do
			PlayerData.addReviveToken(data, #data.reviveTokens) -- the top tier, which pays for any revive
		end
	end
	for _, milestone in RewardService.sync(player, data) do
		table.insert(progress.titles, milestone.title)
	end
	local rewards = rewardsOf(progress, data)
	if first then
		rewards.rotations, rewards.revives = Config.TUTORIAL.REWARD_ROTATIONS, Config.TUTORIAL.REWARD_REVIVES
	end
	Net.RunRewards:FireClient(player, runId, rewards)
	Net.Profile:FireClient(player, profileOf(player, data))
	notifyTutorialDone(player) -- also when it was skipped before: the level may have gone up
end

function GameService.init(_self: any)
	local Shared = ReplicatedStorage.Shared
	runs = GameRuns.new({
		GameSession = require(Shared.GameSession),
		Generator = require(Shared.Generator),
		Rng = require(Shared.Rng),
		Tutorial = require(Shared.Tutorial),
		clock = os.clock,
		newSeed = function(): number
			return Random.new():NextInteger(1, 2 ^ 31 - 1)
		end,
	})
	telemetry = Telemetry.new(analyticsSink)
end

function GameService.start(_self: any)
	Net.RequestProfile.OnServerEvent:Connect(function(player: Player)
		if not profileLimiter:allow(player) then
			return
		end
		local data = DataService.waitForData(player, DATA_WAIT_SECONDS)
		if data then
			RewardService.sync(player, data) -- milestones reached before they existed; badges owed
			Net.Profile:FireClient(player, profileOf(player, data))
		end
	end)

	Net.SkipTutorial.OnServerEvent:Connect(function(player: Player)
		if not skipLimiter:allow(player) then
			return
		end
		local data = DataService.get(player)
		if data and PlayerData.markTutorialDone(data) then
			telemetry:tutorialSkipped(player, runs:tutorialLesson(player))
			Net.Profile:FireClient(player, profileOf(player, data))
			notifyTutorialDone(player)
		end
	end)

	Net.ClientReady.OnServerEvent:Connect(function(player: Player)
		if not readyLimiter:allow(player) then
			return
		end
		local data = DataService.waitForData(player, DATA_WAIT_SECONDS)
		if data then
			telemetry:menuShown(player, data)
		end
	end)

	Net.StartGame.OnServerEvent:Connect(function(player: Player, mode: unknown)
		-- The saved best decides "New best!", so the run starts once the data is in. One request waits for it; repeats
		-- sent meanwhile are dropped rather than each holding a thread.
		if waitingToStart[player] then
			return
		end
		waitingToStart[player] = true
		local data = DataService.waitForData(player, DATA_WAIT_SECONDS)
		waitingToStart[player] = nil
		if not data then
			return -- left, or kicked because the data couldn't load
		end
		runs:setBest(player, math.max(runs:getBest(player), data.bestScore))
		local previous = runs:summary(player)
		local state = runs:start(player, mode)
		if state then
			-- A run left without a move is a retried request rather than a real restart.
			if previous and not previous.isOver and not previous.completed and previous.moves > 0 then
				telemetry:runEnded(player, data, previous, "restart")
			end
			telemetry:runStarted(player, data)
			if state.tutorial then
				telemetry:tutorialStep(player, tostring(state.runId), state.tutorial.lesson)
			end
			runProgress[player] = { expGranted = 0, levelBefore = data.level, expBefore = data.exp, titles = {} }
			ArgService.runStarted(player, state.mode)
			Net.GameState:FireClient(player, state, "start")
			ArgService.runShown(player)
		end
	end)

	Net.PlacePiece.OnServerEvent:Connect(
		function(player: Player, runId: unknown, moveIndex: unknown, slot: unknown, x: unknown, y: unknown)
			local outcome = runs:place(player, runId, moveIndex, slot, x, y)
			if outcome.kind == "accepted" then
				local data = DataService.get(player)
				if data then
					-- A tutorial's or a memory run's score counts for nothing: no best, games played, leaderboards, EXP
					-- or milestones.
					if outcome.mode == "normal" then
						-- A run counts as played once, even if it is revived and ends again.
						if outcome.endsRun then
							PlayerData.recordRunEnd(data, outcome.score)
						else
							PlayerData.recordScore(data, outcome.score)
						end
						creditProgress(player, data, outcome.score)
					end
					telemetry:moveAccepted(player, data, outcome.linesCleared)
				end
				ArgService.moved(player, outcome.linesCleared)
				if outcome.isOver then
					ArgService.runEnded(player, outcome.endsRun, outcome.mode)
				end
				local summary = if outcome.endsRun then runs:summary(player) else nil
				if summary then
					telemetry:runEnded(player, data, summary, "gameover")
				end
				Net.MoveResult:FireClient(
					player,
					outcome.runId,
					outcome.moveIndex,
					outcome.score,
					outcome.set,
					outcome.isOver,
					outcome.best,
					outcome.tutorial
				)
				if outcome.set and not outcome.isOver then
					ArgService.dealt(player) -- after the set reached the client
				end
				local step = outcome.tutorial
				if step and step.event == "next" then
					telemetry:tutorialStep(player, tostring(outcome.runId), step.lesson)
				elseif step and step.event == "done" then
					telemetry:tutorialStep(player, tostring(outcome.runId), #Telemetry.TUTORIAL_STEPS)
					local finished = runs:summary(player)
					if finished then
						telemetry:runEnded(player, data, finished, "completed")
					end
					if data then
						completeTutorial(player, data, outcome.runId)
					end
				end
				local progress = runProgress[player]
				if outcome.isOver and data and progress and outcome.mode == "normal" then
					Net.RunRewards:FireClient(player, outcome.runId, rewardsOf(progress, data))
					Net.Profile:FireClient(player, profileOf(player, data))
					LeaderboardService.flush(player, data, RUN_FLUSH_GAP_SECONDS)
				end
				if outcome.isOver and outcome.mode == "normal" then -- a memory run is never revived
					notifyGameOver(player, outcome.runId)
				end
			elseif outcome.kind == "resync" then
				if IS_STUDIO then
					warn(`[ChikaBlock] rejected a move from {player.Name}; sending the full state`)
				end
				Net.GameState:FireClient(player, outcome.state, "resync")
			end
		end
	)

	Net.RotatePiece.OnServerEvent:Connect(function(player: Player, runId: unknown, moveIndex: unknown, slot: unknown)
		local data = DataService.get(player)
		local outcome = runs:rotate(player, runId, moveIndex, slot, if data then data.rotations else 0)
		if outcome.kind == "accepted" then
			ArgService.turned(player, slot :: number) -- accepted, so slot is a valid tray slot
			if outcome.charged then
				telemetry:rotationUsed(player, outcome.charged)
			end
			if outcome.charged == "paid" and data and PlayerData.useRotation(data) then
				Net.Profile:FireClient(player, profileOf(player, data))
			end
		elseif outcome.kind == "resync" then
			if IS_STUDIO then
				warn(`[ChikaBlock] rejected a rotation from {player.Name}; sending the full state`)
			end
			Net.GameState:FireClient(player, outcome.state, "resync")
			if data then
				Net.Profile:FireClient(player, profileOf(player, data)) -- the client may be wrong about its rotations
			end
		end
	end)

	Net.RequestState.OnServerEvent:Connect(function(player: Player)
		local state = runs:state(player)
		if state then
			Net.GameState:FireClient(player, state, "resync")
			if state.session.isOver and state.mode == "normal" then
				notifyGameOver(player, state.runId) -- the client may have missed the revive offer
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		local summary = runs:summary(player)
		if summary and not summary.isOver and not summary.completed then
			telemetry:runEnded(player, DataService.get(player), summary, "left")
		end
		runs:remove(player)
		runProgress[player] = nil
		profileLimiter:forget(player)
		readyLimiter:forget(player)
		skipLimiter:forget(player)
	end)
end

-- Called with the player and the run's id every time a run ends in game over (again after each revive).
function GameService.onGameOver(callback: (player: Player, runId: number) -> ())
	table.insert(gameOverListeners, callback)
end

-- The player is leaving their solo run for a Co-op room ("coop", the default) or a PVP match or the ranked queue
-- ("pvp"): the run is logged as ended that way and forgotten, so nothing of it lingers. A run that was already over
-- has been logged.
function GameService.abandonRun(player: Player, how: Telemetry.RunEnd?)
	local summary = runs:summary(player)
	if summary and not summary.isOver and not summary.completed then
		telemetry:runEnded(player, DataService.get(player), summary, how or "coop")
	end
	runs:remove(player)
	runProgress[player] = nil
	ArgService.runEnded(player, false, nil)
end

-- Called with the player once they have finished the tutorial (or skipped it), and again on every later completion.
function GameService.onTutorialDone(callback: (player: Player) -> ())
	table.insert(tutorialDoneListeners, callback)
end

-- One step of the revive funnel for the player's current offer.
function GameService.logRevive(player: Player, step: number)
	local summary = runs:summary(player)
	if summary then
		telemetry:reviveStep(player, `{summary.runId}.{summary.revives}`, step)
	end
end

-- One step of the revive funnel for a Co-op run's offer (`attempt` names the run and its revives so far).
function GameService.logCoopRevive(player: Player, attempt: string, step: number)
	telemetry:coopReviveStep(player, attempt, step)
end

-- One step of the rotation funnel for the player's current run.
function GameService.logRotation(player: Player, step: number)
	local summary = runs:summary(player)
	if summary then
		telemetry:rotationStep(player, tostring(summary.runId), step)
	end
end

-- One step of the rotation funnel for a player's Co-op run.
function GameService.logCoopRotation(player: Player, runId: number, step: number)
	telemetry:rotationStep(player, `c{runId}`, step)
end

-- A piece was unlocked for turning in a Co-op run; `how` is "free" or "paid".
function GameService.logCoopRotationUsed(player: Player, how: string)
	telemetry:rotationUsed(player, how, true)
end

-- One step of the donation funnel; `attempt` tells the purchase prompts apart.
function GameService.logDonate(player: Player, attempt: string, step: number)
	telemetry:donateStep(player, attempt, step)
end

-- One step of the Co-op invitation funnel, for the player who invited (the practice partner is not logged).
function GameService.logCoopInvite(player: any, inviteId: number, step: number)
	if typeof(player) == "Instance" then
		telemetry:coopInviteStep(player, tostring(inviteId), step)
	end
end

-- A Co-op move was turned down because the partner's got there first.
function GameService.logCoopConflict(player: any)
	if typeof(player) == "Instance" then
		telemetry:coopConflict(player)
	end
end

-- A Co-op run ended for this player (see Telemetry.RunEnd for how); the summary is the team's.
function GameService.logCoopRunEnded(player: Player, summary: CoopRuns.Summary, how: Telemetry.RunEnd)
	telemetry:runEnded(player, DataService.get(player), {
		mode = "coop",
		score = summary.score,
		moves = summary.moves,
		maxCombo = summary.maxCombo,
		isOver = summary.isOver,
	}, how)
end

-- A donation was granted: the Robux it counts for and the tier of its product.
function GameService.logDonated(player: Player, robux: number, tier: number)
	telemetry:donated(player, robux, tier)
end

-- Revives the player's finished run and sends them the new state. False when it can't be revived (the caller
-- has not spent anything yet).
function GameService.revive(player: Player, runId: number): boolean
	local before = runs:summary(player)
	local state = runs:revive(player, runId)
	if not before or not state then
		return false
	end
	telemetry:reviveStep(player, `{before.runId}.{before.revives}`, 4)
	ArgService.moved(player, 0) -- the run goes on: The Forgotten Move's stillness counts from here
	Net.GameState:FireClient(player, state, "revive")
	return true
end

-- Sends the player's current profile, e.g. after the Studio debug bridge resets it.
function GameService.sendProfile(player: Player)
	local data = DataService.get(player)
	if data then
		Net.Profile:FireClient(player, profileOf(player, data))
	end
end

-- For the Studio debug bridge: the latest analytics events, oldest first.
function GameService.getRecentEvents(): { string }
	return recentEvents
end

-- For the Studio debug bridge.
-- The analytics, for the services that log their own events (PvpService).
function GameService.getTelemetry(): Telemetry.Telemetry
	return telemetry
end

function GameService.getRuns(): GameRuns.GameRuns
	return runs
end

return GameService
