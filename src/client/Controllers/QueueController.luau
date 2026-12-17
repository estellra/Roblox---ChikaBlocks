--!strict
-- The client side of the ranked queue (docs/PHASE6.md, M27): the queue screen opened from the menu's Ranked button.
-- Opening it asks the server to put the player in the queue (Net.PvpQueue); closing it takes them out. The server
-- answers with Net.PvpQueueState (queued since when, how many others are waiting, or why the player can't join). When
-- a pair is made the match starts and PvpRunController takes over the screen (the menu's screens are dismissed).
-- After QUEUE_OFFER_SECONDS with nobody to play, the screen offers practice against the bot and inviting friends.
-- The shared queue (docs/PHASE9.md): after a few seconds the server searches all servers (`global`); once paired the
-- screen says the match was found (`matched`) while the player is teleported. On the match server the same screen
-- waits for the opponent (showArrival); Cancel there goes back to a public server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require("../Views/Format")
local GameController = require("./GameController")
local Net = require(ReplicatedStorage.Shared.Net)
local PvpTutorialHooks = require("../Util/PvpTutorialHooks")
local QueueView = require("../Views/QueueView")

local PVP = Config.PVP
local CLOCK_SECONDS = 0.25

-- Why a player can't queue, as the screen says it (see RankedRules.Refusal).
local REFUSALS: { [string]: string } = {
	off = "Ranked isn't open yet.",
	private = "Ranked isn't available in private servers.",
	tutorial = "Finish the tutorial to play ranked.",
	level = `Reach level {PVP.MIN_LEVEL} to play ranked.`,
	busy = "Leave your room first.",
	loading = "Loading your data…",
}

type QueueState = {
	queued: boolean,
	since: number?,
	others: number,
	refusal: string?,
	global: boolean,
	matched: boolean,
}

local IDLE: QueueState = table.freeze({ queued = false, others = 0, global = false, matched = false })

local QueueController = {}

local view: QueueView.QueueView? = nil
local onClosed: (() -> ())? = nil
local state: QueueState = IDLE
local notice: string? = nil -- said above the status until the player leaves the screen (e.g. after a match fell through)
local arrival = false -- on a match server, waiting for the opponent
local pending: (() -> ())? = nil -- an open asked for before start() built the screen (controllers start in any order)
local offerDismissed = false
local canInviteFriends = false
local clockToken = 0

--- Whether the Ranked button shows: the server says ranked is open here (on, and not a private server, which only the
--- server can tell).
function QueueController.isAvailable(): boolean
	return ReplicatedStorage:GetAttribute("RankedOpen") == true
end

--- Calls `callback` when isAvailable() may have changed (the server's attribute arrives after the client starts).
function QueueController.onAvailabilityChanged(callback: () -> ())
	ReplicatedStorage:GetAttributeChangedSignal("RankedOpen"):Connect(callback)
end

--- Why the Ranked button is locked for this player, as the menu says it, or nil when they can queue. The server checks
--- again when they join (RankedRules.Refusal); this only keeps the button honest for the two cases the client knows.
function QueueController.lockReason(): string?
	local profile = GameController.getProfile()
	if not profile then
		return nil
	end
	if not profile.tutorialDone then
		return REFUSALS.tutorial
	end
	if profile.level < PVP.MIN_LEVEL then
		return REFUSALS.level
	end
	return nil
end

-- "0:12"
local function clockText(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- The season now, as Seasons.id names it (for a player who hasn't played ranked yet).
local function seasonNow(): string
	local date = os.date("!*t", math.floor(workspace:GetServerTimeNow())) :: any
	return string.format("%dM%02d", date.year, date.month)
end

local function render()
	local ui = view
	if not ui then
		return
	end
	local profile = GameController.getProfile()
	local rank = profile and (profile :: any).rank
	local tier = if rank then rank.tier else "Silver"
	local points = if rank then rank.rating else PVP.RATING.START
	local season = if rank and rank.season ~= "" then rank.season else seasonNow()
	local wins = if rank then rank.wins else 0
	local losses = if rank then rank.losses else 0
	local now = workspace:GetServerTimeNow()
	local waited = if state.queued and state.since then now - state.since else 0
	local status
	if state.refusal then
		status = REFUSALS[state.refusal] or "You can't play ranked right now."
	elseif state.matched then
		status = "Match found! Moving you to the match…"
	elseif arrival then
		status = "Match found! Waiting for your opponent…"
	elseif state.queued then
		status = if state.global then "Finding an opponent on all servers…" else "Finding an opponent…"
	else
		status = "Joining the queue…"
	end
	if notice and not state.matched and not arrival then
		status = `{notice} {status}`
	end
	local others = state.others
	local waitedLine = ""
	if state.queued then
		waitedLine = if state.global
			then `Waited {clockText(waited)} · searching all servers`
			else `Waited {clockText(waited)} · {others} other {if others == 1 then "player" else "players"} can be matched here`
	end
	ui:setState({
		tier = tier,
		rankLine = `{tier} · {Format.withCommas(points)}`,
		recordLine = if PVP.SEASONS_ENABLED then `{wins}W {losses}L · Season {season}` else `{wins}W {losses}L`,
		searching = state.queued or state.matched or arrival,
		status = status,
		waitedLine = waitedLine,
		offer = state.queued and waited >= PVP.QUEUE_OFFER_SECONDS and not offerDismissed,
		canInviteFriends = canInviteFriends,
	})
end

local function startClock()
	clockToken += 1
	local token = clockToken
	task.spawn(function()
		while token == clockToken and view and view:isOpen() do
			render()
			task.wait(CLOCK_SECONDS)
		end
	end)
end

local function onQueueState(newState: unknown)
	if typeof(newState) ~= "table" then
		return
	end
	local value = newState :: any
	state = {
		queued = value.queued == true,
		since = if typeof(value.since) == "number" then value.since else nil,
		others = if typeof(value.others) == "number" then value.others else 0,
		refusal = if typeof(value.refusal) == "string" then value.refusal else nil,
		global = value.global == true,
		matched = value.matched == true,
	}
	if state.matched and view and not view:isOpen() then
		-- Paired just as the player left the screen: they are going to the match all the same.
		view:open()
		startClock()
	end
	render()
end

--- Opens the screen and joins the queue; `closed` runs when the player goes back. `note` is said above the status.
function QueueController.open(closed: () -> (), note: string?)
	local ui = view
	if not ui then
		pending = function()
			QueueController.open(closed, note)
		end
		return
	end
	onClosed = closed
	offerDismissed = false
	state = IDLE
	notice = note
	arrival = false
	ui:open()
	render()
	startClock()
	Net.PvpQueue:FireServer(true)
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(Players.LocalPlayer)
		end)
		canInviteFriends = ok and can == true
		render()
	end)
end

--- On a match server: the screen waits for the opponent instead of the menu. Cancel goes back to a public server
--- (the server sends the player there); `closed` runs then.
function QueueController.showArrival(closed: () -> ())
	local ui = view
	if not ui then
		pending = function()
			QueueController.showArrival(closed)
		end
		return
	end
	onClosed = closed
	state = IDLE
	notice = nil
	arrival = true
	ui:open()
	render()
	startClock()
end

--- Leaves the queue and the screen (the X, Cancel, Escape); the menu comes back.
function QueueController.close()
	local ui = view
	if not ui or not ui:isOpen() then
		return
	end
	Net.PvpQueue:FireServer(false)
	ui:close()
	clockToken += 1
	local callback = onClosed
	onClosed = nil
	if callback then
		callback()
	end
end

--- Closes the screen without going back to the menu: a match is starting over it (the server has taken the player
--- out of the queue already).
function QueueController.dismiss()
	pending = nil
	onClosed = nil
	clockToken += 1
	if view and view:isOpen() then
		view:close()
	end
end

function QueueController.isOpen(): boolean
	return view ~= nil and view:isOpen()
end

--- For the Studio debug bridge.
function QueueController.describe(): string
	return if view
		then `{view:describe()} queued={state.queued} global={state.global} matched={state.matched} arrival={arrival} others={state.others} refusal={state.refusal}`
		else "not started"
end

--- Presses a button for the Studio debug bridge: "keep", "practice", "how", "rules" or "close". Practice offers the
--- PVP tutorial first to a player who hasn't had it.
function QueueController.press(button: string)
	if button == "keep" then
		offerDismissed = true
		render()
	elseif button == "practice" then
		local function practice()
			Net.PvpPractice:FireServer()
		end
		if not PvpTutorialHooks.offer(practice) then
			practice()
		end
	elseif button == "how" then
		PvpTutorialHooks.start()
	elseif button == "rules" then
		PvpTutorialHooks.openRules()
	elseif button == "close" then
		QueueController.close()
	end
end

function QueueController.start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	view = QueueView.new(playerGui, {
		onClose = function()
			if not PvpTutorialHooks.isRulesOpen() then -- Escape on the rules page over it closes only that
				QueueController.close()
			end
		end,
		onKeepWaiting = function()
			QueueController.press("keep")
		end,
		onPractice = function()
			QueueController.press("practice")
		end,
		onInviteFriends = function()
			pcall(function()
				SocialService:PromptGameInvite(Players.LocalPlayer)
			end)
		end,
		onHowItWorks = function()
			QueueController.press("how")
		end,
		onRules = function()
			QueueController.press("rules")
		end,
	})
	Net.PvpQueueState.OnClientEvent:Connect(onQueueState)
	GameController.onProfileChanged(function()
		render()
	end)
	local opening = pending
	pending = nil
	if opening then
		opening()
	end
end

return QueueController
