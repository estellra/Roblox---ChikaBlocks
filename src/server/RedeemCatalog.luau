--!strict
-- Every redeem code, server-only so clients can't read them (see Shared.RedeemCodes for the shape and the rules).
-- Add a code: one entry, its key in upper-case letters and digits (a test checks the keys, kinds and amounts).
-- An easter egg is a code with `egg`: its own title and line replace "Gift claimed!".
-- Never reuse a retired code for something else: players who claimed it keep it in their data.
-- Times: os.time() seconds, UTC. 1798761600 = 2027-01-01 00:00 UTC.
-- Plain data with no require: server modules can't reach Shared under Lune, and the type is RedeemCodes.Entry.

local catalog = {
	CHIKA2026 = {
		rewards = { { kind = "rotations", amount = 3 }, { kind = "revive", amount = 1 } },
		expiresAt = 1798761600,
	},
	ELPSYKONGROO = {
		rewards = { { kind = "rotations", amount = 1 } },
		egg = {
			title = "El Psy Kongroo.",
			line = "Your message reached the past. The Organization didn't see a thing... probably.",
		},
	},
}

return table.freeze(catalog)
