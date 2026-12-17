--!strict
-- The client's side of the ARG (PHASE10). Keeps the ArgState the server sends (only what the current chapter needs),
-- plays the server's ArgEvents, and reports what only the client can see with ArgReport. No words or shapes of the
-- story live here: they arrive with the events that use them.
--
-- Events: "line" { text }; "rotate" { text } (the music cuts while the line shows); "silence" (the menu goes quiet
-- until the Music slider is raised again); "quiet" { text } (a faint line in Settings: the Lobby's hint);
-- "forgotten_move" { text, pieces, shows } (faded pieces on the board, one after another, until the player touches
-- anything); "wrong_piece" { slot, text } (a piece that doesn't belong covers that tray slot until picked up);
-- "board_remembers" { cells } (a shape flashes on the new board); "third_player" { piece?, text?, toast? } or { done }
-- (Co-op: faded pieces that stay until a move, the music hushed); "invite" { id, name, seconds } (an invitation that
-- looks like a Duel's, worn and old, answered with ArgAccept); "missing_floor" { cells } (in that match, where the
-- floor goes, as a dashed outline); "missing_wrong" { text, cells } (a line and where the piece goes); "remembered"
-- { text } (the match's quiet end: the line and Continue, back to the menu);
-- "pacifist" { text, invite, wrong, pause, house, hints, hintSeconds } (Block Rain, after its invitation; a
-- finished house is reported as "ending"); "ending" { first, lines, picture, music } (the picture and the last words,
-- with the music box as the picture appears).
-- After the ending, while the Moonlit Keepsake wallpaper is worn, the menu is the Keepsake Menu (state.keepsake, house);
-- state.musicBox is the Music Box Sfx set (Audio.setMusicBox).
-- Once the Lobby is open, the menu also goes quiet whenever Music is at 0, with the Lobby's door.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Audio = require("../Util/Audio")
local BlockRainView = require("../Views/BlockRainView")
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local CoopInviteView = require("../Views/CoopInviteView")
local CornerToast = require("../Views/CornerToast")
local CosmeticController = require("./CosmeticController")
local DragController = require("./DragController")
local EchoLine = require("../Views/EchoLine")
local GameController = require("./GameController")
local StrayPiece = require("../Views/StrayPiece")
local MenuController = require("./MenuController")
local SettingsController = require("./SettingsController")
local Net = require(ReplicatedStorage.Shared.Net)
local Pieces = require(ReplicatedStorage.Shared.Pieces)
local PvpRunController = require("./PvpRunController")
local RememberedView = require("../Views/RememberedView")

local ECHO_SHOW_SECONDS = 2.5 -- a faded piece stays this long
local ECHO_GAP_SECONDS = 2 -- between one faded piece and the next
local LINE_AFTER_SHOWS = 2 -- the Forgotten Move's line comes with this faded piece
local REMEMBER_SECONDS = 0.5 -- The Board Remembers' shape stays this long
local HINT_SECONDS = 2.5 -- where ■■■'s floor goes stays this long
local REMEMBERED_DELAY = 0.6 -- the last move shows before the match's quiet end
local STRAY_HIDE_DELAY = 0.5 -- the real piece is hidden once it has popped into its slot

local ArgController = {}

local state: any = nil -- the latest ArgState
local echo: EchoLine.EchoLine? = nil
local rememberedView: RememberedView.RememberedView? = nil
local toast: CornerToast.CornerToast? = nil -- the Third Player's notices
local stateChanged = Instance.new("BindableEvent")
local lastMove = os.clock() -- the last piece placed (or start): The Forgotten Move counts from here
local idleReported = false -- The Forgotten Move was reported for this stretch without a move
local echoToken = 0 -- bumped by any input: faded pieces still to come never show
local hushToken = 0
local silenceHeard = false -- the Silence Secret happened and the music hasn't come back since
local silent = false -- the menu's quiet look is on
local door = false -- with the Lobby's door
local thirdPlaying = false -- the Third Player's faded pieces are on the board
local stray: StrayPiece.StrayPiece? = nil -- the Wrong Piece, over the slot straySlot
local straySlot = 0
local strayText = ""
local invites: CoopInviteView.CoopInviteView? = nil
local rain: BlockRainView.BlockRainView? = nil
local pacifistAt = -math.huge -- when Pacifist's line came
local endingAt = -math.huge -- when the ending's words came

local ENDING_RETRY_SECONDS = 3 -- the server may not take "ending" yet (ArgConfig.ENDING_MIN_SECONDS)
local ENDING_TRIES = 15
local MEMORY_WAIT_SECONDS = 3 -- a memory run lost without Pacifist goes back to the menu after this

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

local function lobbyNow(): MenuController.Lobby
	return {
		notes = state.notes,
		seenChapter = state.seenChapter,
		ended = state.ended,
		memory = state.memory,
		chapter = state.chapter,
		text = state.lobbyText,
	}
end

-- Pacifist: its line, then ■■■'s invitation to Block Rain.
local function playPacifist(data: any)
	local view = rain
	if not view or view:isOpen() or typeof(data.house) ~= "table" then
		return
	end
	pacifistAt = os.clock()
	task.delay(ArgController.showLine(data.text), function()
		view:invite(tostring(data.invite), {
			house = data.house,
			hintSeconds = tonumber(data.hintSeconds) or 20,
			hints = if typeof(data.hints) == "table" then data.hints else {},
			wrong = tostring(data.wrong),
			pause = tostring(data.pause),
		})
	end)
end

-- The house is whole: tell the server, again until it answers with the ending.
local function reportEnding()
	local since = os.clock()
	for _ = 1, ENDING_TRIES do
		if endingAt >= since then
			return
		end
		ArgController.report("ending")
		task.wait(ENDING_RETRY_SECONDS)
	end
end

-- The menu after the ending: the Keepsake Menu while the Moonlit Keepsake is worn, the Sky menu otherwise. The
-- board's paper while River's Sketchbook is worn (its image comes with the keepsake ones, after the ending).
local function updateMenu()
	local profile = GameController.getProfile()
	local equipped = if profile then profile.cosmetics.equipped else {}
	local keepsake = if state then state.keepsake else nil
	local worn = keepsake ~= nil and Cosmetics.equipped(equipped, "Wallpaper") == "moonlit"
	MenuController.setKeepsake(if worn then keepsake else nil, if worn and state then state.house else nil)
	CosmeticController.setKeepsake(keepsake)
	local board = GameController.getBoardView()
	if board then
		local sketchbook = keepsake ~= nil and Cosmetics.equipped(equipped, "BoardTheme") == "sketchbook"
		board:setPaper(if sketchbook and keepsake then keepsake.board else "")
	end
end

-- The menu's quiet look: after the Silence Secret, and whenever Music is at 0 once the Lobby is open (with its door).
local function updateQuiet()
	local quiet = Audio.getVolume("music") == 0
	if not quiet then
		silenceHeard = false
	end
	local lobby = state ~= nil and state.lobby
	local wantSilent = quiet and (silenceHeard or lobby)
	local wantDoor = wantSilent and lobby
	if wantSilent == silent and wantDoor == door then
		return
	end
	silent, door = wantSilent, wantDoor
	MenuController.setSilent(silent, if door then lobbyNow else nil)
	if not MenuController.isLobbyOpen() then -- the Lobby plays its own wind
		Audio.setAmbient(if silent then "whisper" else nil)
	end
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
	if not thirdPlaying then -- the Third Player's pieces stay until somebody places one
		stopEcho()
	end
end

-- The Wrong Piece is gone; the real piece under it shows again.
local function clearStray()
	local current = stray
	if not current then
		return
	end
	stray = nil
	current:vanish()
	local views = GameController.getViews()
	if views then
		views.tray:setHidden(straySlot, false)
	end
end

local function playWrongPiece(data: any)
	local views = GameController.getViews()
	local slot = data.slot
	if not views or typeof(slot) ~= "number" or not GameController.getSession().tray[slot] then
		return
	end
	clearStray()
	straySlot, strayText = slot, data.text
	local current = StrayPiece.new(views.gui.dragLayer, views.tray:center(slot), views.tray:cellSize(slot) * 0.8)
	stray = current
	task.delay(STRAY_HIDE_DELAY, function()
		if stray == current then
			views.tray:setHidden(slot, true)
		end
	end)
end

-- Picking up the Wrong Piece: it trails behind the pointer and, let go, isn't taken: "Not there." With keys or a
-- gamepad there is nothing to trail, so it answers at once.
local function pickStray(slot: number, isTouch: boolean): boolean
	local current = stray
	if not current or slot ~= straySlot then
		return false
	end
	local function letGo()
		ArgController.showLine(strayText)
		clearStray()
	end
	if isTouch or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		current:follow(isTouch, letGo)
	else
		letGo()
	end
	return true
end

-- The Third Player: the Echo's pieces stay on the board, the music hushed, until a move or the end of its play.
local function playThird(data: any)
	local board = GameController.getBoardView()
	if data.done then
		if thirdPlaying then
			thirdPlaying = false
			Audio.setHushed(false)
			if board then
				board:fadeEcho()
			end
		end
		return
	end
	if not thirdPlaying then
		thirdPlaying = true
		Audio.setHushed(true)
		if board then
			board:clearEcho()
		end
	end
	local placed = data.piece
	if board and typeof(placed) == "table" and typeof(placed.cells) == "table" then
		local piece = Pieces.BY_ID[placed.id]
		board:addEcho(placed.cells, if piece then piece.color else 1)
		Audio.play("knock")
	end
	if typeof(data.text) == "string" then
		if data.toast and toast then
			toast:show(data.text)
		elseif echo then
			echo:show(data.text)
		end
	end
end

local function setHint(cells: any)
	local board = GameController.getBoardView()
	if board then
		board:setHint(if typeof(cells) == "table" then cells else nil)
	end
end

local function flash(cells: any, pieceId: string, seconds: number)
	local board = GameController.getBoardView()
	if board and typeof(cells) == "table" then
		local piece = Pieces.BY_ID[pieceId]
		board:flashEcho(cells, if piece then piece.color else 1, seconds)
	end
end

-- Once a second: report a long stillness in a solo run, and leave the silence when the music comes back.
local function tick()
	updateQuiet()
	local move = state and state.eggs.forgotten_move
	if move and not idleReported and os.clock() - lastMove >= move.idleSeconds + 1 and playingSolo() then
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
	)} offset={offsetMinutes()} echo={if echo and echo:isShowing() then echo.label.Text else "none"} silent={silent} door={door} hushed={hushed} ambient={ambient or "none"} idle={math.floor(
		os.clock() - lastMove
	)} solo={playingSolo()}`
end

-- For the Studio debug bridge: Block Rain's state, or a block dropped at (x, y) when given, or "pause".
function ArgController.debugRain(id: string?, x: number?, y: number?): string
	local view = rain
	if not view then
		return "not started"
	end
	if id == "pause" then -- as if the pause button were pressed
		view:pause()
	elseif id and x and y then
		return tostring(view:debugDrop(x, y)) .. " " .. view:describe()
	end
	return view:describe()
end

-- For the Studio debug bridge: as if the player had been still for a long time.
function ArgController.debugIdle()
	lastMove = -math.huge
	idleReported = false
end

function ArgController.start(_self: any)
	echo = EchoLine.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
	rememberedView = RememberedView.new(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
	toast = CornerToast.new(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
	Net.ArgState.OnClientEvent:Connect(function(newState: any)
		state = newState
		Audio.setMusicBox(if typeof(newState.musicBox) == "table" then newState.musicBox else nil)
		stateChanged:Fire(newState)
		updateMenu()
	end)
	GameController.onProfileChanged(updateMenu)
	rain = BlockRainView.new(
		Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui,
		ArgController.showLine,
		function()
			task.spawn(reportEnding)
		end,
		function()
			if rain then
				rain:close()
			end
			GameController.requestMenu()
		end
	)
	-- A memory run lost with a line cleared (or not in Chapter 05): no Pacifist, back to the menu.
	GameController.onMemoryOver(function()
		task.wait(MEMORY_WAIT_SECONDS)
		if not (rain and rain:isOpen()) and os.clock() - pacifistAt > MEMORY_WAIT_SECONDS * 2 then
			GameController.requestMenu()
		end
	end)
	Net.ArgEvent.OnClientEvent:Connect(function(name: string, data: any)
		local text = if typeof(data) == "table" and typeof(data.text) == "string" then data.text else nil
		if name == "line" and text then
			ArgController.showLine(text)
		elseif name == "rotate" and text then
			playRotate(text)
		elseif name == "silence" then
			silenceHeard = true
			updateQuiet()
		elseif name == "quiet" and text then
			SettingsController.whisper(text)
		elseif name == "forgotten_move" and text and typeof(data.pieces) == "table" and #data.pieces > 0 then
			task.spawn(playForgottenMove, data)
		elseif name == "wrong_piece" and text then
			playWrongPiece(data)
		elseif name == "board_remembers" then
			flash(data.cells, if typeof(data.id) == "string" then data.id else "T4_4", REMEMBER_SECONDS)
		elseif name == "third_player" and typeof(data) == "table" then
			playThird(data)
		elseif name == "missing_floor" then
			setHint(data.cells)
		elseif name == "missing_wrong" and text then
			ArgController.showLine(text)
			setHint(data.cells)
			flash(data.cells, "I4_H", HINT_SECONDS)
		elseif name == "remembered" and text then
			setHint(nil)
			Audio.play("knock")
			task.delay(REMEMBERED_DELAY, function()
				if rememberedView then
					rememberedView:show(text, function()
						PvpRunController.press("menu")
					end)
				end
			end)
		elseif name == "invite" and typeof(data.id) == "number" and invites then
			invites:add(data.id, tostring(data.name), tonumber(data.seconds) or 30, true, true)
		elseif name == "pacifist" and text then
			playPacifist(data)
		elseif name == "ending" and typeof(data) == "table" and typeof(data.picture) == "table" and rain then
			endingAt = os.clock()
			rain:showEnding(data)
		end
	end)
	invites = CoopInviteView.new(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui, function(id, accept)
		if accept then
			Net.ArgAccept:FireServer(id)
		end
	end)
	-- Over the score area like a real invitation (CoopController), never over the board or the pause button.
	task.spawn(function()
		local views = GameController.getViews()
		while not views do
			task.wait()
			views = GameController.getViews()
		end
		local hud, cards = views.gui.hudArea, invites :: CoopInviteView.CoopInviteView
		local function place()
			cards:setAnchor(hud.AbsolutePosition, hud.AbsoluteSize)
		end
		hud:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
		hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		place()
	end)
	DragController.setPickGuard(pickStray)
	GameController.onSessionReplaced(function()
		lastMove = os.clock() -- a new run or a revive starts the stillness over, as on the server
		idleReported = false
		setHint(nil)
		clearStray()
		playThird({ done = true })
	end)
	UserInputService.InputBegan:Connect(onInput)
	-- Only a placed piece ends the stillness: clicks, keys and touches alone don't (they still clear faded pieces).
	GameController.onMovePlayed(function()
		lastMove = os.clock()
		idleReported = false
		onInput()
	end)
	Net.ArgClock:FireServer(offsetMinutes()) -- answered with ArgState
	while true do
		task.wait(1)
		tick()
	end
end

return ArgController
