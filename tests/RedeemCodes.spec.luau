--!strict
local RedeemCatalog = require("../src/server/RedeemCatalog")
local RedeemCodes = require("../src/shared/RedeemCodes")
local TestKit = require("./TestKit")

local NOW = 1_800_000_000

local CATALOG: { [string]: RedeemCodes.Entry } = {
	GIFT = { rewards = { { kind = "exp", amount = 100 }, { kind = "rotations", amount = 2 } } },
	SECRET = { rewards = {}, egg = { title = "Hi", line = "You found it." } },
	OLD = { rewards = { { kind = "exp", amount = 1 } }, expiresAt = NOW },
	SOON = { rewards = { { kind = "exp", amount = 1 } }, startsAt = NOW + 1 },
}

return function(t: TestKit.TestKit)
	t.describe("RedeemCodes.clean", function()
		t.it("keeps letters and digits, in upper case", function()
			t.expect(RedeemCodes.clean(" chika-2026 ")).toBe("CHIKA2026")
			t.expect(RedeemCodes.clean("El Psy Kongroo!")).toBe("ELPSYKONGROO")
		end)

		t.it("turns anything that isn't a string into an empty code, and cuts long ones", function()
			t.expect(RedeemCodes.clean(nil)).toBe("")
			t.expect(RedeemCodes.clean(42)).toBe("")
			t.expect(RedeemCodes.clean({})).toBe("")
			t.expect(#RedeemCodes.clean(string.rep("a", 10000))).toBe(RedeemCodes.MAX_LENGTH)
		end)
	end)

	t.describe("RedeemCodes.redeem", function()
		local function run(
			redeemed: { [string]: number },
			code: string,
			now: number?
		): (RedeemCodes.Result, { RedeemCodes.Reward })
			local granted = {}
			local result = RedeemCodes.redeem(redeemed, code, now or NOW, CATALOG, function(reward)
				table.insert(granted, reward)
			end)
			return result, granted
		end

		t.it("gives every reward once, then answers used", function()
			local redeemed = {}
			local result, granted = run(redeemed, "GIFT")
			t.expect(result.status).toBe("ok")
			t.expect(#granted).toBe(2)
			t.expect(redeemed.GIFT).toBe(NOW)
			local again, grantedAgain = run(redeemed, "GIFT")
			t.expect(again.status).toBe("used")
			t.expect(#grantedAgain).toBe(0)
		end)

		t.it("answers invalid for unknown, empty and not yet started codes, and gives nothing", function()
			local redeemed = {}
			for _, code in { "NOPE", "", "SOON" } do
				local result, granted = run(redeemed, code)
				t.expect(result.status).toBe("invalid")
				t.expect(#granted).toBe(0)
			end
			t.expect(next(redeemed)).toBe(nil)
		end)

		t.it("answers expired from the expiry time on", function()
			t.expect((run({}, "OLD", NOW - 1)).status).toBe("ok")
			t.expect((run({}, "OLD", NOW)).status).toBe("expired")
		end)

		t.it("sends an easter egg's words with the result", function()
			local result = run({}, "SECRET")
			t.expect(result.status).toBe("ok")
			t.expect((result.egg :: RedeemCodes.Egg).title).toBe("Hi")
		end)
	end)

	t.describe("RedeemCatalog", function()
		local kinds: { [string]: boolean } = {}
		for _, kind in RedeemCodes.REWARD_KINDS do
			kinds[kind] = true
		end

		t.it("spells every code as players' typing is cleaned, and gives known rewards", function()
			for code, entry in RedeemCatalog :: { [string]: RedeemCodes.Entry } do
				t.expect(RedeemCodes.clean(code)).toBe(code)
				t.expect(#entry.rewards > 0 or entry.egg ~= nil).toBe(true)
				for _, reward in entry.rewards do
					t.expect(kinds[reward.kind]).toBe(true)
					t.expect(reward.amount >= 1 and reward.amount == math.floor(reward.amount)).toBe(true)
				end
				if entry.egg then
					t.expect(entry.egg.title ~= "" and entry.egg.line ~= "").toBe(true)
				end
				if entry.startsAt and entry.expiresAt then
					t.expect(entry.startsAt < entry.expiresAt).toBe(true)
				end
			end
		end)
	end)
end
