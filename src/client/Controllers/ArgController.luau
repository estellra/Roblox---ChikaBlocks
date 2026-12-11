--!strict
-- The client's side of the ARG (PHASE10). Keeps the ArgState the server sends (only what the current chapter needs),
-- plays the server's ArgEvents, and reports what only the client can see with ArgReport. No words or shapes of the
-- story live here: they arrive with the events that use them.
--
-- Events: "line" { text }; "rotate" { text } (the music cuts while the line shows); "silence" (the menu goes quiet
-- until the Music slider is raised again); "forgotten_move" { text, pieces, shows } (faded pieces on the board, one
-- after another, until the player touches anything).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local EchoLine = require("../Views/EchoLine")
local GameController = require("./GameController")
local MenuController = require("./MenuController")
local Net = require(ReplicatedStorage.Shared.Net)
local Pieces = require(ReplicatedStorage.Shared.Pieces)

local ECHO_SHOW_SECONDS = 2.5 -- a faded piece stays this long
local ECHO_GAP_SECONDS = 2 -- between one faded piece and the next
local LINE_AFTER_SHOWS = 2 -- the Forgotten Move's line comes with this faded piece

local ArgController = {}

local state: any = nil -- the latest ArgState
local echo: EchoLine.EchoLine? = nil
local stateChanged = Instance.new("BindableEvent")
local lastInput = os.clock()
local idleReported = false -- The Forgotten Move was reported for this stretch without input
local echoToken = 0 -- bumped by any input: faded pieces still to come never show
local hushToken = 0
local silent = false

ArgController.stateChanged = stateChanged.Event -- fires with the new state

function ArgController.getState(): any
	return state
end

-- Tells the server something only the client sees has happened; the server decides whether it counts.
function ArgController.report(id: string)
	Net.ArgReport:FireServer(id)
end

-- Minutes the player's clock is ahead of UTC, from their computer's time zone.
local function offsetMinutes(): number
	local now = DateTime.now()
	local here = now:ToLocalTime()
	local asUtc = DateTime.fromUniversalTime(here.Year, here.Month, here.Day, here.Hour, here.Minute, here.Second)
	return math.round((asUtc.UnixTimestamp - now.UnixTimestamp) / 60)
end

function ArgController.showLine(text: string): number
	Audio.play("knock")
	return if echo then echo:show(text) else 0
end

-- Rotate Secret: the music stops short while the line shows.
local function playRotate(text: string)
	hushToken += 1
	local token = hushToken
	Audio.setHushed(true)
	task.delay(ArgController.showLine(text), function()
		if hushToken == token then
			Audio.setHushed(false)
		end
	end)
end

local function setSilent(on: boolean)
	silent = on
	MenuController.setSilent(on)
	Audio.setAmbient(if on then "whisper" else nil)
end

local function stopEcho()
	echoToken += 1
	local board = GameController.getBoardView()
	if board then
		board:clearEcho()
	end
end

-- The Forgotten Move: the pieces of a shape the Echo half remembers, one at a time where each once went.
local function playForgottenMove(data: any)
	stopEcho()
	local token = echoToken
	local pieces = data.pieces
	local start = math.random(1, #pieces)
	for i = 1, data.shows do
		local board = GameController.getBoardView()
		if echoToken ~= token or not board then
			return
		end
		local placed = pieces[(start + i - 2) % #pieces + 1]
		local piece = Pieces.BY_ID[placed.id]
		board:flashEcho(placed.cells, if piece then piece.color else 1, ECHO_SHOW_SECONDS)
		Audio.play("knock")
		if i == LINE_AFTER_SHOWS and echo then
			echo:show(data.text)
		end
		task.wait(ECHO_SHOW_SECONDS + 1.8 + ECHO_GAP_SECONDS) -- shown, faded out, then a pause
	end
end

-- Whether a normal solo run is being played on screen, so standing still there can mean The Forgotten Move.
local function playingSolo(): boolean
	return not MenuController.isOpen()
		and not GameController.isCoop()
		and GameController.getRunMode() == "normal"
		and GameController.getTutorial() == nil
		and GameController.getRunId() > 0
		and not GameController.getSession().isOver
		and not GameController.isPaused()
end

local function onInput()
	lastInput = os.clock()
	idleReported = false
	stopEcho()
end

-- Once a second: report a long stillness in a solo run, and leave the silence when the music comes back.
local function tick()
	if silent and Audio.getVolume("music") > 0 then
		setSilent(false)
	end
	local move = state and state.eggs.forgotten_move
	if move and not idleReported and os.clock() - lastInput >= move.idleSeconds and playingSolo() then
		idleReported = true
		ArgController.report("forgotten_move")
	end
end

-- For the Studio debug bridge.
function ArgController.describe(): string
	if not state then
		return "no ArgState yet"
	end
	local notes = {}
	for _, note in state.notes do
		table.insert(notes, tostring(note.id))
	end
	local eggs = {}
	for id in state.eggs do
		table.insert(eggs, id)
	end
	table.sort(eggs)
	local hushed, ambient = Audio.extras()
	return `chapter={state.chapter} lobby={state.lobby} ended={state.ended} notes={table.concat(notes, ",")} eggs={table.concat(
		eggs,
		","
	)} offset={offsetMinutes()} echo={if echo and echo:isShowing() then echo.label.Text else "none"} silent={silent} hushed={hushed} ambient={ambient or "none"} idle={math.floor(
		os.clock() - lastInput
	)} solo={playingSolo()}`
end

-- For the Studio debug bridge: as if the player had been still for a long time.
function ArgController.debugIdle()
	lastInput = -math.huge
	idleReported = false
end

function ArgController.start(_self: any)
	echo = EchoLine.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
	Net.ArgState.OnClientEvent:Connect(function(newState: any)
		state = newState
		stateChanged:Fire(newState)
	end)
	Net.ArgEvent.OnClientEvent:Connect(function(name: string, data: any)
		local text = if typeof(data) == "table" and typeof(data.text) == "string" then data.text else nil
		if name == "line" and text then
			ArgController.showLine(text)
		elseif name == "rotate" and text then
			playRotate(text)
		elseif name == "silence" then
			setSilent(true)
		elseif name == "forgotten_move" and text and typeof(data.pieces) == "table" and #data.pieces > 0 then
			task.spawn(playForgottenMove, data)
		end
	end)
	UserInputService.InputBegan:Connect(onInput)
	GameController.onMovePlayed(onInput)
	Net.ArgClock:FireServer(offsetMinutes()) -- answered with ArgState
	while true do
		task.wait(1)
		tick()
	end
end

return ArgController
