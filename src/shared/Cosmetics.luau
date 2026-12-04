--!strict
-- The catalog of cosmetics and the rules for wearing them. Pure Luau so the server, the client and Lune share it.
-- How an item looks is the client's business (see Cosmetics/BlockSkins).

export type Slot = "BlockSkin" | "BoardTheme" | "ComboFx" | "Sfx"
export type Source = "free" | "level" | "product" -- how an item is obtained
export type Item = { id: string, slot: Slot, name: string, source: Source }

-- What a player owns (only ids of items that aren't free) and wears (slot -> id); saved in PlayerData.
export type Wardrobe = { owned: { [string]: boolean }, equipped: { [string]: string } }

local Cosmetics = {}

-- The slots that have items, in the order the wardrobe lists them.
Cosmetics.SLOTS = { { id = "BlockSkin" :: Slot, name = "Blocks" } }

-- Ids are saved in player data: never reuse one for something else. Retired: "meoKhoi" (Block Cats).
Cosmetics.ITEMS = {
	{ id = "classic", slot = "BlockSkin", name = "Classic", source = "free" },
	{ id = "gem", slot = "BlockSkin", name = "Gem", source = "free" },
	{ id = "plush", slot = "BlockSkin", name = "Plush", source = "free" },
	{ id = "sketch", slot = "BlockSkin", name = "Sketch", source = "free" },
} :: { Item }

-- What a slot wears when nothing else was chosen.
Cosmetics.DEFAULTS = { BlockSkin = "classic" } :: { [string]: string }

local byId: { [string]: Item } = {}
for _, item in Cosmetics.ITEMS do
	byId[item.id] = item
end
Cosmetics.BY_ID = byId

-- Whether a player owning `owned` may put item `id` in `slot`. The arguments may come straight from a client.
function Cosmetics.canEquip(owned: { [string]: boolean }, slot: unknown, id: unknown): boolean
	if type(id) ~= "string" then
		return false
	end
	local item = byId[id :: string]
	return item ~= nil and item.slot == slot and (item.source == "free" or owned[item.id] == true)
end

-- The id worn in `slot`: the saved choice, or the default when there is none or it left the catalog.
function Cosmetics.equipped(equipped: { [string]: string }, slot: Slot): string
	local item = byId[equipped[slot] or ""]
	return if item and item.slot == slot then item.id else Cosmetics.DEFAULTS[slot]
end

return Cosmetics
