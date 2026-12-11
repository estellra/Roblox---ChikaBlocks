--!strict
-- The client's side of the ARG (PHASE10). Keeps the ArgState the server sends (only what the current chapter needs),
-- shows the server's ArgEvents, and reports what only the client can see with ArgReport. No words of the story live
-- here: they arrive with the events that use them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EchoLine = require("../Views/EchoLine")
local Net = require(ReplicatedStorage.Shared.Net)

local ArgController = {}

local state: any = nil -- the latest ArgState
local echo: EchoLine.EchoLine? = nil
local stateChanged = Instance.new("BindableEvent")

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
	return `chapter={state.chapter} lobby={state.lobby} ended={state.ended} notes={table.concat(notes, ",")} eggs={table.concat(
		eggs,
		","
	)} offset={offsetMinutes()} echo={if echo and echo:isShowing() then echo.label.Text else "none"}`
end

-- For the Studio debug bridge: shows a line as an ArgEvent "line" would.
function ArgController.showLine(text: string)
	if echo then
		echo:show(text)
	end
end

function ArgController.start(_self: any)
	echo = EchoLine.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
	Net.ArgState.OnClientEvent:Connect(function(newState: any)
		state = newState
		stateChanged:Fire(newState)
	end)
	Net.ArgEvent.OnClientEvent:Connect(function(name: string, data: any)
		if name == "line" and typeof(data) == "table" and typeof(data.text) == "string" then
			ArgController.showLine(data.text)
		end
	end)
	Net.ArgClock:FireServer(offsetMinutes()) -- answered with ArgState
end

return ArgController
