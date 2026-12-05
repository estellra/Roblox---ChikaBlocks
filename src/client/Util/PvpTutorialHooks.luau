--!strict
-- Where the menu, the queue screen and the Co-op screen reach the PVP tutorial (M33) without requiring its controller,
-- which requires them: PvpTutorialController fills these in when it starts. Until it has, nothing is offered and the
-- Rules page doesn't open.
local PvpTutorialHooks = {}

-- Offers the PVP tutorial before the player goes on to what `onSkip` does, when they should be asked; `declines` and
-- `onDecline` are for a Duel invitation, which playing the tutorial (or closing the popup) turns down. Returns whether
-- the popup came up (the caller then waits for it); false means go ahead at once.
PvpTutorialHooks.offer = function(_onSkip: () -> (), _declines: string?, _onDecline: (() -> ())?): boolean
	return false
end

-- Starts the PVP tutorial from the start ("How PVP works").
PvpTutorialHooks.start = function() end

-- Opens the PVP rules page; `onClose` runs once when it closes, however it closes.
PvpTutorialHooks.openRules = function(_onClose: (() -> ())?) end

-- Closes the tutorial popup without an answer (the Duel invitation it was about is gone).
PvpTutorialHooks.dismissOffer = function() end

-- Closes the rules page and the popup: a game is starting.
PvpTutorialHooks.closeAll = function() end

-- Whether the tutorial popup is up.
PvpTutorialHooks.isPrompting = function(): boolean
	return false
end

-- Whether the rules page is open (or was closed a moment ago, by a key the screen under it may also have heard).
PvpTutorialHooks.isRulesOpen = function(): boolean
	return false
end

return PvpTutorialHooks
