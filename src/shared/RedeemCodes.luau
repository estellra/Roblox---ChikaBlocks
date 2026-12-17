--!strict
-- Redeem codes: what a code is, how one is typed, and the rule for claiming one. Pure Luau so the server, the client
-- and Lune share it. The codes themselves live only on the server (Server/RedeemCatalog), so a client can't read
-- them, easter eggs included; RedeemService applies the rewards.

export type RewardKind = "exp" | "rotations" | "revive"
export type Reward = { kind: RewardKind, amount: number }
-- An easter egg's own words, shown instead of the usual "Gift claimed!".
export type Egg = { title: string, line: string }
-- A code in the catalog. Times are os.time() seconds; nil means no limit.
export type Entry = { rewards: { Reward }, egg: Egg?, startsAt: number?, expiresAt: number? }
-- What the server answers. "cooldown" comes with retryIn (seconds); "unavailable" means the player's data
-- hasn't loaded yet; "echo" is a line someone else says instead of an answer (PHASE10), with no reward.
export type Status = "ok" | "invalid" | "used" | "expired" | "cooldown" | "unavailable" | "echo"
export type Result = { status: Status, rewards: { Reward }?, egg: Egg?, retryIn: number?, line: string? }

local RedeemCodes = {}

RedeemCodes.MAX_LENGTH = 20
RedeemCodes.REWARD_KINDS = table.freeze({ "exp", "rotations", "revive" }) :: { RewardKind }

-- What the player typed, the way the catalog spells it: letters and digits only, upper case, at most MAX_LENGTH.
-- So "chika-2026 " finds CHIKA2026. The raw value may come straight from a client.
function RedeemCodes.clean(raw: unknown): string
	if type(raw) ~= "string" then
		return ""
	end
	local text = string.sub(raw :: string, 1, RedeemCodes.MAX_LENGTH * 4) -- bounds the work on a huge string
	local letters = string.gsub(text, "[^%w]", "")
	return string.sub(string.upper(letters), 1, RedeemCodes.MAX_LENGTH)
end

-- Claims `code` for a player whose claimed codes are `redeemed` (code -> os.time() of the claim; changed here).
-- `grant` gives each reward. A code that hasn't started yet answers like one that doesn't exist, so upcoming codes
-- can't be found by guessing.
function RedeemCodes.redeem(
	redeemed: { [string]: number },
	code: string,
	now: number,
	catalog: { [string]: Entry },
	grant: (reward: Reward) -> ()
): Result
	local entry = catalog[code]
	if code == "" or not entry or (entry.startsAt and now < entry.startsAt) then
		return { status = "invalid" }
	end
	if entry.expiresAt and now >= entry.expiresAt then
		return { status = "expired" }
	end
	if redeemed[code] then
		return { status = "used" }
	end
	-- Marked before granting: a grant that fails loses that reward rather than letting the code be claimed twice.
	redeemed[code] = now
	for _, reward in entry.rewards do
		grant(reward)
	end
	return { status = "ok", rewards = entry.rewards, egg = entry.egg }
end

return RedeemCodes
