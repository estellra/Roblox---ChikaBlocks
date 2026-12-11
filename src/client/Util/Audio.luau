--!strict
-- What this player hears: two channels (Music and SFX) whose levels the Settings sliders set, one-shot cues and one
-- looping track at a time, all named in Theme.Sounds and Theme.Music. Only this client plays them; nothing replicates.
-- A cue or track without an asset yet stays silent (Studio says so once per name).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require("../Views/Theme")

export type Channel = "music" | "sfx"

local MAX_VOICES = 8 -- cues playing at once; more are dropped (a weak phone, a burst of clears)
local MAX_CUE_SECONDS = 8 -- a cue is cleaned up by then even if it never loaded (and so never ends)
local FADE = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- a track coming in or going out
local DUCK_FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local DUCK = 0.5 -- the music's share under a Pause or Game Over panel
local CUT = TweenInfo.new(0.08) -- the music stopping short (hushed)
local RETURN = TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- and coming back
local HISTORY = 100 -- cues remembered for the Studio debug bridge (`sounds`)

local Audio = {}

local function newGroup(name: string, level: number): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = level
	group.Parent = SoundService
	return group
end

local groups: { [Channel]: SoundGroup } = {
	music = newGroup("Music", Config.AUDIO.MUSIC),
	sfx = newGroup("SFX", Config.AUDIO.SFX),
}
local warned: { [string]: boolean } = {}
local voices = 0
local history: { string } = {}
local trackName: string? = nil
local track: Sound? = nil
local trackAsset: Theme.SoundAsset? = nil
local ducked = false
local hushed = false
local ambientName: string? = nil
local ambient: Sound? = nil

local function assetOf(list: { [string]: Theme.SoundAsset }, name: string): Theme.SoundAsset?
	local asset = list[name]
	if asset and asset.id ~= "" then
		return asset
	end
	if RunService:IsStudio() and not warned[name] then
		warned[name] = true
		warn(if asset then `[Audio] "{name}" has no asset yet` else `[Audio] unknown sound "{name}"`)
	end
	return nil
end

local function trackLevel(asset: Theme.SoundAsset): number
	return if hushed then 0 else asset.volume * (if ducked then DUCK else 1)
end

-- Plays a cue from Theme.Sounds once. `pitch` (1 = as recorded) raises or lowers it, e.g. for bigger combos.
function Audio.play(cue: string, pitch: number?)
	table.insert(history, if pitch and pitch ~= 1 then `{cue}@{string.format("%.2f", pitch)}` else cue)
	if #history > HISTORY then
		table.remove(history, 1)
	end
	local asset = assetOf(Theme.Sounds, cue)
	if not asset or voices >= MAX_VOICES or groups.sfx.Volume <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = cue
	sound.SoundId = asset.id
	sound.Volume = asset.volume
	sound.PlaybackSpeed = pitch or 1
	sound.SoundGroup = groups.sfx
	sound.Parent = SoundService
	voices += 1
	local done = false
	local function finish()
		if not done then
			done = true
			voices -= 1
			sound:Destroy()
		end
	end
	sound.Ended:Once(finish)
	task.delay(MAX_CUE_SECONDS, finish)
	sound:Play()
end

-- Switches the looping track to Theme.Music[name] (nil: no music), fading the old one out and the new one in. A track
-- without an asset plays `play` instead.
function Audio.setMusic(name: string?)
	if name == trackName then
		return
	end
	trackName = name
	local asset = if name then assetOf(Theme.Music, name) or assetOf(Theme.Music, "play") else nil
	local old = track
	if old and asset and old.SoundId == asset.id then
		return -- the same song stands in for both tracks: keep it going
	end
	track, trackAsset = nil, nil
	if old then
		local out = TweenService:Create(old, FADE, { Volume = 0 })
		out.Completed:Once(function()
			old:Destroy()
		end)
		out:Play()
	end
	if not asset then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name or "Music"
	sound.SoundId = asset.id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = groups.music
	sound.Parent = SoundService
	sound:Play()
	TweenService:Create(sound, FADE, { Volume = trackLevel(asset) }):Play()
	track, trackAsset = sound, asset
end

-- Lowers the music while a panel is over the game (Pause, Game Over), and brings it back.
function Audio.setDucked(on: boolean)
	if on == ducked then
		return
	end
	ducked = on
	local sound, asset = track, trackAsset
	if sound and asset then
		TweenService:Create(sound, DUCK_FADE, { Volume = trackLevel(asset) }):Play()
	end
end

-- Cuts the music short without changing the track (the Echo speaking, PHASE10), and lets it come back slowly.
function Audio.setHushed(on: boolean)
	if on == hushed then
		return
	end
	hushed = on
	local sound, asset = track, trackAsset
	if sound and asset then
		TweenService:Create(sound, if on then CUT else RETURN, { Volume = trackLevel(asset) }):Play()
	end
end

-- Loops Theme.Ambient[name] under the SFX slider, so it is heard with the music at 0; nil stops it.
function Audio.setAmbient(name: string?)
	if name == ambientName then
		return
	end
	ambientName = name
	if ambient then
		ambient:Destroy()
		ambient = nil
	end
	local asset = if name then assetOf(Theme.Ambient, name) else nil
	if asset then
		local sound = Instance.new("Sound")
		sound.Name = name :: string
		sound.SoundId = asset.id
		sound.Volume = asset.volume
		sound.Looped = true
		sound.SoundGroup = groups.sfx
		sound.Parent = SoundService
		sound:Play()
		ambient = sound
	end
end

-- For the Studio debug bridge: whether the music is hushed, and the ambient loop asked for.
function Audio.extras(): (boolean, string?)
	return hushed, ambientName
end

-- A channel's level, 0..1 (the player's slider).
function Audio.setVolume(channel: Channel, level: number)
	groups[channel].Volume = level
end

function Audio.getVolume(channel: Channel): number
	return groups[channel].Volume
end

-- The cues asked for lately, oldest first (with their pitch when not 1), and the track playing; for the debug bridge,
-- since placeholder cues make no sound. `clear` forgets them.
function Audio.history(clear: boolean?): ({ string }, string?)
	local list = table.clone(history)
	if clear then
		table.clear(history)
	end
	return list, trackName
end

return Audio
