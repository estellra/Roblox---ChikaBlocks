--!strict
-- The catalog of cosmetics and the rules for wearing them. Pure Luau so the server, the client and Lune share it.
-- How an item looks is the client's business (see Cosmetics/BlockSkins).

export type Slot = "BlockSkin" | "BoardTheme" | "ComboFx" | "Sfx" | "Wallpaper"
-- How an item is obtained. "secret": only the server grants it (the ARG's ending); the wardrobe hides it until owned.
export type Source = "free" | "level" | "product" | "secret"
-- `description`: the line under its name in the wardrobe ("Default" when it has none). `tag`: a block skin's short line
-- on its small card (its description shows in the big preview).
export type Item = { id: string, slot: Slot, name: string, source: Source, description: string?, tag: string? }

-- What a player owns (only ids of items that aren't free) and wears (slot -> id); saved in PlayerData. `seen`: the
-- items the wardrobe has shown them (nil until the server first fills it in, see CosmeticService).
export type Wardrobe = { owned: { [string]: boolean }, equipped: { [string]: string }, seen: { [string]: boolean }? }

local Cosmetics = {}

-- The slots that have items, in the order the wardrobe lists them.
-- Blocks first: before the ending it is the only slot with more than one item to choose between.
Cosmetics.SLOTS = {
	{ id = "BlockSkin" :: Slot, name = "Blocks" },
	{ id = "Wallpaper" :: Slot, name = "Wallpaper" },
	{ id = "BoardTheme" :: Slot, name = "Board" },
	{ id = "ComboFx" :: Slot, name = "Combo FX" },
	{ id = "Sfx" :: Slot, name = "SFX" },
}

-- Ids are saved in player data: never reuse one for something else. Retired: "meoKhoi" (Block Cats), "promise" (the
-- picture wallpaper, now "moonlit": PlayerData's migration 3 moves it).
Cosmetics.ITEMS = {
	{
		id = "classic",
		slot = "BlockSkin",
		name = "Classic",
		source = "free",
		tag = "Default",
		description = "Clean & simple",
	},
	{ id = "gem", slot = "BlockSkin", name = "Gem", source = "free", tag = "Sparkly", description = "Shiny & faceted" },
	{
		id = "plush",
		slot = "BlockSkin",
		name = "Plush",
		source = "free",
		tag = "Cozy",
		description = "Soft & stitched",
	},
	{ id = "sketch", slot = "BlockSkin", name = "Sketch", source = "free", tag = "Doodle", description = "Hand-drawn" },
	{
		id = "memory",
		slot = "BlockSkin",
		name = "Memory Blocks",
		source = "secret",
		tag = "Keepsake",
		description = "Faded pastel blocks, each keeping a little memory.",
	},
	{ id = "sky", slot = "Wallpaper", name = "Sky", source = "free" },
	{
		id = "moonlit",
		slot = "Wallpaper",
		name = "Moonlit Keepsake",
		source = "secret",
		description = "A full moon, drifting fireflies, and two friends who stayed.",
	},
	{ id = "cream", slot = "BoardTheme", name = "Cream Classic", source = "free" },
	{
		id = "sketchbook",
		slot = "BoardTheme",
		name = "River's Sketchbook",
		source = "secret",
		description = "Pages from River's sketchbook, held down with washi tape.",
	},
	{ id = "pop", slot = "ComboFx", name = "Soft Pop", source = "free" },
	{
		id = "paperstars",
		slot = "ComboFx",
		name = "Starlight Drift",
		source = "secret",
		description = "Drifting fireflies and soft stardust on every clear.",
	},
	{
		id = "classicSfx",
		slot = "Sfx",
		name = "Cozy Chimes",
		source = "free",
		description = "Warm wooden taps and gentle chimes.",
	},
	{
		id = "musicbox",
		slot = "Sfx",
		name = "River's Music Box",
		source = "secret",
		description = "Gentle music-box notes and soft nocturnal chimes.",
	},
} :: { Item }

-- What a slot wears when nothing else was chosen.
Cosmetics.DEFAULTS = {
	BlockSkin = "classic",
	Wallpaper = "sky",
	BoardTheme = "cream",
	ComboFx = "pop",
	Sfx = "classicSfx",
} :: { [string]: string }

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

-- Whether the wardrobe shows item `id` to a player owning `owned`: a secret item only once it is theirs.
function Cosmetics.isVisible(owned: { [string]: boolean }, id: string): boolean
	local item = byId[id]
	return item ~= nil and (item.source ~= "secret" or owned[id] == true)
end

-- Every item the wardrobe shows a player owning `owned`, as a set: what `seen` becomes once they have looked.
function Cosmetics.visibleSet(owned: { [string]: boolean }): { [string]: boolean }
	local set = {}
	for _, item in Cosmetics.ITEMS do
		if Cosmetics.isVisible(owned, item.id) then
			set[item.id] = true
		end
	end
	return set
end

-- Whether the wardrobe has an item the player hasn't seen yet (the menu's "New!"). Nothing is new before `seen` is
-- filled in.
function Cosmetics.hasNew(wardrobe: Wardrobe): boolean
	local seen = wardrobe.seen
	if not seen then
		return false
	end
	for id in Cosmetics.visibleSet(wardrobe.owned) do
		if not seen[id] then
			return true
		end
	end
	return false
end

-- The id worn in `slot`: the saved choice, or the default when there is none or it left the catalog.
function Cosmetics.equipped(equipped: { [string]: string }, slot: Slot): string
	local item = byId[equipped[slot] or ""]
	return if item and item.slot == slot then item.id else Cosmetics.DEFAULTS[slot]
end

return Cosmetics
