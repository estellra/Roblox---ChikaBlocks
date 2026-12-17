--!strict
local BlockSkins = require("../src/client/Cosmetics/BlockSkins")
local Config = require("../src/shared/Config")
local Cosmetics = require("../src/shared/Cosmetics")
local TestKit = require("./TestKit")

local SOURCES = { free = true, level = true, product = true, secret = true }
local ATLAS_PIXELS = 1024 -- the largest image Roblox keeps without scaling it down

return function(t: TestKit.TestKit)
	t.describe("Cosmetics catalog", function()
		t.it("has unique ids and known sources", function()
			local seen: { [string]: boolean } = {}
			for _, item in Cosmetics.ITEMS do
				t.expect(seen[item.id]).toBe(nil)
				seen[item.id] = true
				t.expect(SOURCES[item.source]).toBe(true)
			end
		end)

		t.it("has a free default for every slot it lists, and every item is in a listed slot", function()
			local listed: { [string]: boolean } = {}
			for _, slot in Cosmetics.SLOTS do
				listed[slot.id] = true
				local default = Cosmetics.BY_ID[Cosmetics.DEFAULTS[slot.id]]
				t.expect(default.slot).toBe(slot.id)
				t.expect(default.source).toBe("free")
			end
			for _, item in Cosmetics.ITEMS do
				t.expect(listed[item.slot]).toBe(true)
			end
		end)
	end)

	t.describe("Cosmetics rules", function()
		t.it("marks an item new only once it is visible and the wardrobe hasn't shown it", function()
			local owned: { [string]: boolean } = {}
			t.expect(Cosmetics.hasNew({ owned = owned, equipped = {} })).toBe(false) -- not tracked yet
			local seen = Cosmetics.visibleSet(owned)
			t.expect(seen.classic).toBe(true)
			t.expect(seen.memory).toBe(nil) -- a secret item stays hidden until owned
			t.expect(Cosmetics.hasNew({ owned = owned, equipped = {}, seen = seen })).toBe(false)
			owned.memory = true
			t.expect(Cosmetics.hasNew({ owned = owned, equipped = {}, seen = seen })).toBe(true)
			t.expect(Cosmetics.hasNew({ owned = owned, equipped = {}, seen = Cosmetics.visibleSet(owned) })).toBe(false)
		end)

		t.it("lets anyone wear a free item", function()
			t.expect(Cosmetics.canEquip({}, "BlockSkin", "classic")).toBe(true)
			t.expect(Cosmetics.canEquip({}, "BlockSkin", "gem")).toBe(true)
		end)

		t.it("rejects unknown ids, wrong slots and bad types", function()
			t.expect(Cosmetics.canEquip({}, "BlockSkin", "nothing")).toBe(false)
			t.expect(Cosmetics.canEquip({}, "BoardTheme", "gem")).toBe(false)
			t.expect(Cosmetics.canEquip({}, nil, "gem")).toBe(false)
			t.expect(Cosmetics.canEquip({}, 1, "gem")).toBe(false)
			t.expect(Cosmetics.canEquip({}, "BlockSkin", nil)).toBe(false)
			t.expect(Cosmetics.canEquip({}, "BlockSkin", 1)).toBe(false)
			t.expect(Cosmetics.canEquip({}, "BlockSkin", {})).toBe(false)
		end)

		t.it("lets only an owner wear an item that isn't free", function()
			-- Nothing in the catalog is sold yet, so add one for this test.
			local item: Cosmetics.Item = { id = "testPaid", slot = "BlockSkin", name = "Paid", source = "product" }
			Cosmetics.BY_ID[item.id] = item
			t.expect(Cosmetics.canEquip({}, "BlockSkin", item.id)).toBe(false)
			t.expect(Cosmetics.canEquip({ [item.id] = true }, "BlockSkin", item.id)).toBe(true)
			Cosmetics.BY_ID[item.id] = nil
		end)

		t.it("lets anyone wear each new slot's default, and its secret item only once owned", function()
			for _, pair in
				{
					{ "BoardTheme", "cream", "sketchbook" },
					{ "ComboFx", "pop", "paperstars" },
					{ "Sfx", "classicSfx", "musicbox" },
				}
			do
				t.expect(Cosmetics.canEquip({}, pair[1], pair[2])).toBe(true)
				t.expect(Cosmetics.canEquip({}, pair[1], pair[3])).toBe(false)
				t.expect(Cosmetics.canEquip({ [pair[3]] = true }, pair[1], pair[3])).toBe(true)
				t.expect(Cosmetics.canEquip({ [pair[3]] = true }, "BlockSkin", pair[3])).toBe(false)
			end
		end)

		t.it("describes every secret item", function()
			for _, item in Cosmetics.ITEMS do
				if item.source == "secret" then
					t.expect(type(item.description)).toBe("string")
				end
			end
		end)

		t.it("falls back to the default when nothing usable is saved", function()
			t.expect(Cosmetics.equipped({}, "BlockSkin")).toBe("classic")
			t.expect(Cosmetics.equipped({ BlockSkin = "gem" }, "BlockSkin")).toBe("gem")
			t.expect(Cosmetics.equipped({ BlockSkin = "removed" }, "BlockSkin")).toBe("classic")
			t.expect(Cosmetics.equipped({ BlockSkin = "meoKhoi" }, "BlockSkin")).toBe("classic") -- retired
			t.expect(Cosmetics.equipped({ Wallpaper = "promise" }, "Wallpaper")).toBe("sky") -- retired
		end)
	end)

	t.describe("BlockSkins", function()
		t.it("draws every catalog block skin but the default from an image", function()
			for _, item in Cosmetics.ITEMS do
				if item.slot == "BlockSkin" and item.id ~= Cosmetics.DEFAULTS.BlockSkin then
					t.expect(BlockSkins.images[item.id] ~= nil or BlockSkins.pending[item.id] == true).toBe(true)
				end
			end
		end)

		t.it("has a face and an outline for every block color in each image skin", function()
			for id, skin in BlockSkins.images do
				t.expect(Cosmetics.BY_ID[id].slot).toBe("BlockSkin")
				t.expect(skin.image:match("^rbxassetid://[1-9]%d*$") ~= nil).toBe(true)
				t.expect(#skin.offsets).toBe(Config.PVP.GARBAGE_COLOR)
				t.expect(#skin.outlines).toBe(Config.PVP.GARBAGE_COLOR)
				for color = 1, Config.PVP.GARBAGE_COLOR do
					local x, y = skin.offsets[color][1], skin.offsets[color][2]
					t.expect(x >= 0 and y >= 0).toBe(true)
					t.expect(x + skin.tile <= ATLAS_PIXELS and y + skin.tile <= ATLAS_PIXELS).toBe(true)
					t.expect(skin.outlines[color]:match("^#%x%x%x%x%x%x$") ~= nil).toBe(true)
				end
			end
		end)
	end)
end
