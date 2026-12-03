--!strict
-- How each block skin looks (the catalog and the rules are in Shared.Cosmetics). Plain numbers and strings, so Lune
-- can check it. A skin that isn't listed under `images` is the classic one: Theme's colors and outlines (see Block).

export type ImageSkin = {
	image: string, -- one atlas with a face for every block color
	tile: number, -- pixels per face in the atlas
	offsets: { { number } }, -- top left of each face, by color: 1..Config.COLOR_COUNT, then PVP garbage
	faceScale: number, -- the face is this many times the block's size: ears, whiskers and shadow stick out
	outlines: { string }, -- by color, the tone of the face, for effects around a block
}

local BlockSkins = {}

-- From assets/block_skins/meo_khoi/manifest.json (drawn by assets/block_skins/meo_khoi.py).
BlockSkins.images = {
	meoKhoi = {
		image = "rbxassetid://114012196607284",
		tile = 320,
		offsets = {
			{ 0, 0 }, -- 1 ginger
			{ 336, 0 }, -- 2 blue calico
			{ 672, 0 }, -- 3 siamese
			{ 0, 336 }, -- 4 green fluffy
			{ 336, 336 }, -- 5 pink with a bow
			{ 672, 336 }, -- 6 purple
			{ 0, 672 }, -- 7 grey tabby
			{ 336, 672 }, -- 8 black
			{ 672, 672 }, -- 9 sleeping (PVP garbage)
		},
		faceScale = 1.25,
		outlines = {
			"#e8923c",
			"#488ece",
			"#704a3c",
			"#70c48e",
			"#f06092",
			"#9c70d8",
			"#787886",
			"#241c22",
			"#8c82a6",
		},
	},
} :: { [string]: ImageSkin }

-- The block skin the local player wears; CosmeticController sets it from the profile.
BlockSkins.equipped = "classic"

return BlockSkins
