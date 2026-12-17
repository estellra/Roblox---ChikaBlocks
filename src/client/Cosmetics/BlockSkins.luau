--!strict
-- How each block skin looks (the catalog and the rules are in Shared.Cosmetics). Plain numbers and strings, so Lune
-- can check it. A skin that isn't listed under `images` is the classic one: Theme's colors and outlines (see Block).

export type ImageSkin = {
	image: string, -- one atlas with a face for every block color
	tile: number, -- pixels per face in the atlas
	offsets: { { number } }, -- top left of each face, by color: 1..Config.COLOR_COUNT, then PVP garbage
	faceScale: number, -- the face is this many times the block's size, for strokes that stick out past the block
	outlines: { string }, -- by color, the tone of the face, for effects around a block
}

local BlockSkins = {}

-- Pasted from `python -I assets/block_skins/blocky.py <out_dir> gem=<id> plush=<id> sketch=<id>`, which draws the atlases.
BlockSkins.images = {
	gem = {
		image = "rbxassetid://87646705664316",
		tile = 320,
		offsets = {
			{ 0, 0 }, -- 1 butter
			{ 336, 0 }, -- 2 sky
			{ 672, 0 }, -- 3 peach
			{ 0, 336 }, -- 4 mint
			{ 336, 336 }, -- 5 pink
			{ 672, 336 }, -- 6 lavender
			{ 0, 672 }, -- 7 aqua
			{ 336, 672 }, -- 8 coral
			{ 672, 672 }, -- 9 garbage
		},
		faceScale = 1.0256,
		outlines = {
			"#ac8e4f",
			"#5a8ab2",
			"#b17760",
			"#659779",
			"#af6983",
			"#816db1",
			"#569596",
			"#ac5b60",
			"#807785",
		},
	},
	plush = {
		image = "rbxassetid://76114008041887",
		tile = 320,
		offsets = {
			{ 0, 0 }, -- 1 butter
			{ 336, 0 }, -- 2 sky
			{ 672, 0 }, -- 3 peach
			{ 0, 336 }, -- 4 mint
			{ 336, 336 }, -- 5 pink
			{ 672, 336 }, -- 6 lavender
			{ 0, 672 }, -- 7 aqua
			{ 336, 672 }, -- 8 coral
			{ 672, 672 }, -- 9 garbage
		},
		faceScale = 1.0256,
		outlines = {
			"#e0b850",
			"#62b2e8",
			"#e8956a",
			"#74c690",
			"#e57fa0",
			"#9f86e6",
			"#5cc4bc",
			"#e06a6a",
			"#9d95a3",
		},
	},
	sketch = {
		image = "rbxassetid://120641032675344",
		tile = 320,
		offsets = {
			{ 0, 0 }, -- 1 butter
			{ 336, 0 }, -- 2 sky
			{ 672, 0 }, -- 3 peach
			{ 0, 336 }, -- 4 mint
			{ 336, 336 }, -- 5 pink
			{ 672, 336 }, -- 6 lavender
			{ 0, 672 }, -- 7 aqua
			{ 336, 672 }, -- 8 coral
			{ 672, 672 }, -- 9 garbage
		},
		faceScale = 1.1765,
		outlines = {
			"#e0b850",
			"#62b2e8",
			"#e8956a",
			"#74c690",
			"#e57fa0",
			"#9f86e6",
			"#5cc4bc",
			"#e06a6a",
			"#9d95a3",
		},
	},
	-- The ARG's Memory Blocks: docs/mockups/ch05/assets/memory-blocks-v2-atlas.png and its manifest.
	memory = {
		image = "rbxassetid://82398168124155",
		tile = 320,
		offsets = {
			{ 0, 0 }, -- 1 butter
			{ 336, 0 }, -- 2 sky
			{ 672, 0 }, -- 3 peach
			{ 0, 336 }, -- 4 mint
			{ 336, 336 }, -- 5 pink
			{ 672, 336 }, -- 6 lavender
			{ 0, 672 }, -- 7 aqua
			{ 336, 672 }, -- 8 coral
			{ 672, 672 }, -- 9 garbage
		},
		faceScale = 1.0256,
		outlines = {
			"#cbb066",
			"#719fbe",
			"#c79372",
			"#7cb08d",
			"#c9869b",
			"#9a89c7",
			"#70aba6",
			"#c67d7d",
			"#978e9c",
		},
	},
} :: { [string]: ImageSkin }

-- Catalog skins whose atlas isn't drawn yet: classic until it is.
BlockSkins.pending = {} :: { [string]: boolean }

-- Image skins whose atlas failed to load this session; Block draws them classic.
BlockSkins.broken = {} :: { [string]: boolean }

-- The block skin the local player wears; CosmeticController sets it from the profile.
BlockSkins.equipped = "classic"

return BlockSkins
