--!strict
-- Opens the Enter code screen and talks to the server for it: Submit sends RedeemCode, and RedeemResult (or no
-- answer within ANSWER_SECONDS) says what to show. One code at a time: Submit waits while one is out.
-- Other places can open it too: RedeemController.open(closed).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local RedeemCodes = require(ReplicatedStorage.Shared.RedeemCodes)
local RedeemView = require("../Views/RedeemView")

local ANSWER_SECONDS = 10

local RedeemController = {}

local view: RedeemView.RedeemView? = nil
local onClosed: (() -> ())? = nil
local pending = 0 -- counts requests, so a late answer or timeout of an older one is ignored

function RedeemController.close()
	if view and view:isOpen() then
		view:close()
		local callback = onClosed
		onClosed = nil
		if callback then
			callback()
		end
	end
end

-- Opens the screen; `closed` runs when the player goes back.
function RedeemController.open(closed: () -> ())
	if not view then
		return
	end
	onClosed = closed
	pending += 1
	view:open()
end

function RedeemController.isOpen(): boolean
	return view ~= nil and view:isOpen()
end

-- For the Studio debug bridge.
function RedeemController.describe(): string
	return if view then view:describe() else "not started"
end

local function send(code: string)
	local redeem = view
	if not redeem then
		return
	end
	pending += 1
	local request = pending
	redeem:setBusy(true)
	Net.RedeemCode:FireServer(code)
	task.delay(ANSWER_SECONDS, function()
		if pending == request and redeem:isOpen() then
			redeem:setBusy(false)
			redeem:showError("Couldn't reach the server. Try again.")
		end
	end)
end

-- For the Studio debug bridge: types `code` into the open screen and submits it.
function RedeemController.submit(code: string)
	if view and view:isOpen() then
		view:setCode(code)
		send(code)
	end
end

function RedeemController.start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local redeem = RedeemView.new(playerGui, RedeemController.close, send)
	view = redeem
	Net.RedeemResult.OnClientEvent:Connect(function(result: RedeemCodes.Result)
		pending += 1
		if redeem:isOpen() then
			redeem:setBusy(false)
			redeem:showResult(result)
		end
	end)
end

return RedeemController
