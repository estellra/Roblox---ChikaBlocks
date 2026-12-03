"""Block skin "Meo Khoi": one square cat face per block color, drawn after the mockup (docs/mockups/skins).
usage: python -I meo_khoi.py <out_dir>
Writes atlas.png (every face in one image, so the skin is one asset id), manifest.json (the rect of each color in
the atlas) and preview.png (the faces at PC and phone sizes, and a board, for review before upload).

A tile is TILE units square; the block itself fills BODY0..BODY1 (BLOCK units) and the ears, whiskers and shadow
overflow into the margin, so in game the face image is TILE / BLOCK = 1.25 times the block's size, centred on it."""
import json
import math
import os
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

TILE, BODY0, BODY1 = 320, 32, 288
BLOCK = BODY1 - BODY0
S = 4  # supersampling: drawing pixels per unit
W = TILE * S
OUT_TILE = 320  # pixels per tile in the atlas
GAP = 16  # transparent pixels between atlas tiles, so neighbours never bleed when the image is scaled
COLS = 3
INK = (110, 74, 64)


def P(v):
    return v * S


def new_mask():
    return Image.new("L", (W, W), 0)


def rrect(x0, y0, x1, y1, r):
    m = new_mask()
    ImageDraw.Draw(m).rounded_rectangle((P(x0), P(y0), P(x1), P(y1)), P(r), fill=255)
    return m


def ellipse(cx, cy, rx, ry):
    m = new_mask()
    ImageDraw.Draw(m).ellipse((P(cx - rx), P(cy - ry), P(cx + rx), P(cy + ry)), fill=255)
    return m


def soften(m, r):
    """Rounds the corners of a hard mask by r units, keeping straight edges in place."""
    return m.filter(ImageFilter.GaussianBlur(P(r) * 0.5)).point(lambda v: 255 if v > 127 else 0)


def polygon(points, round_r=0):
    m = new_mask()
    ImageDraw.Draw(m).polygon([(P(x), P(y)) for x, y in points], fill=255)
    return soften(m, round_r) if round_r else m


def lines(points, width):
    m = new_mask()
    d = ImageDraw.Draw(m)
    pts = [(P(x), P(y)) for x, y in points]
    d.line(pts, fill=255, width=int(P(width)), joint="curve")
    r = P(width) / 2
    for x, y in pts:
        d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    return m


def arc(cx, cy, rx, ry, start, end, width):
    m = new_mask()
    ImageDraw.Draw(m).arc((P(cx - rx), P(cy - ry), P(cx + rx), P(cy + ry)), start, end, fill=255, width=int(P(width)))
    return m


def union(*ms):
    r = ms[0]
    for m in ms[1:]:
        r = ImageChops.lighter(r, m)
    return r


def clip(m, base):
    return ImageChops.multiply(m, base)


def dilate(m, r):
    # a blurred edge crosses 20/255 about 1.42 sigma outside the shape
    return m.filter(ImageFilter.GaussianBlur(P(r) / 1.42)).point(lambda v: 255 if v > 20 else 0)


def shift(m, dx, dy):
    return ImageChops.offset(m, int(P(dx)), int(P(dy)))


def mirror(points):
    return [(TILE - x, y) for x, y in points]


def shade(c, f):
    return tuple(max(0, min(255, round(v * f))) for v in c)


class Face:
    def __init__(self):
        self.img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    def fill(self, mask, color, alpha=255):
        layer = Image.new("RGBA", (W, W), color + (255,))
        layer.putalpha(mask if alpha == 255 else mask.point(lambda v: v * alpha // 255))
        self.img.alpha_composite(layer)


# ---- the parts every cat shares

EAR_L = [(40, 132), (50, 12), (150, 54)]
EAR_IN_L = [(62, 98), (66, 40), (118, 64)]
EYE_L, EYE_R = (108, 172), (212, 172)


def body_mask(fluffy):
    if not fluffy:
        return rrect(38, 46, 282, 284, 56)
    base = rrect(46, 54, 274, 276, 48)
    puffs = [base]
    for t in (76, 118, 160, 202, 244):
        puffs += [ellipse(t, 52, 24, 16), ellipse(t, 278, 24, 16), ellipse(44, t, 16, 24), ellipse(276, t, 16, 24)]
    for cx, cy in ((60, 66), (260, 66), (60, 264), (260, 264)):
        puffs.append(ellipse(cx, cy, 20, 20))
    return soften(union(*puffs), 8)


def highlights(f, x, y, r):
    f.fill(ellipse(x - r * 0.32, y - r * 0.34, r * 0.36, r * 0.36), (255, 255, 255))
    f.fill(ellipse(x + r * 0.36, y + r * 0.36, r * 0.16, r * 0.16), (255, 255, 255))


def round_eye(f, at, color=(46, 34, 40), r=20, ring=None, ring_r=0):
    x, y = at
    if ring:
        f.fill(ellipse(x, y, ring_r, ring_r), ring)
    f.fill(ellipse(x, y, r, r), color)
    highlights(f, x, y, r)


def iris_eye(f, at, iris, pupil=(34, 30, 44), r=22):
    x, y = at
    f.fill(ellipse(x, y, r, r), iris)
    f.fill(ellipse(x, y + 1, r * 0.52, r * 0.58), pupil)
    highlights(f, x, y, r)


def nose(f, color=(232, 120, 138)):
    f.fill(polygon([(150, 186), (170, 186), (160, 197)], 3), color)


def omega(f, color):
    f.fill(union(arc(150, 200, 10, 9, 0, 180, 5), arc(170, 200, 10, 9, 0, 180, 5)), color)


def open_mouth(f):
    m = clip(ellipse(160, 206, 15, 16), rrect(140, 204, 180, 236, 0))
    f.fill(m, (150, 62, 74))
    f.fill(clip(ellipse(160, 217, 10, 7), m), (255, 150, 168))


def blush(f, color=(255, 160, 176), alpha=150):
    for x in (84, 236):
        f.fill(ellipse(x, 202, 18, 10).filter(ImageFilter.GaussianBlur(P(2))), color, alpha)


def whiskers(f, color):
    left = union(lines([(14, 190), (46, 193)], 4.4), lines([(14, 208), (46, 206)], 4.4))
    f.fill(left, color)
    f.fill(left.transpose(Image.Transpose.FLIP_LEFT_RIGHT), color)


def stripes(f, body, color):
    m = union(lines([(144, 62), (144, 84)], 7), lines([(160, 58), (160, 90)], 7), lines([(176, 62), (176, 84)], 7))
    f.fill(clip(m, body), color)


def side_stripes(f, body, color):
    m = union(lines([(36, 238), (64, 240)], 6), lines([(36, 256), (58, 257)], 6))
    f.fill(clip(union(m, m.transpose(Image.Transpose.FLIP_LEFT_RIGHT)), body), color)


# ---- the cats, by block color (Pieces.luau COLORS, then Config.PVP.GARBAGE_COLOR)


def cat(v):
    f = Face()
    ink = v.get("ink", INK)
    ears = union(polygon(EAR_L, 10), polygon(mirror(EAR_L), 10))
    body = body_mask(v.get("fluffy", False))
    silhouette = union(body, ears)
    outline = dilate(silhouette, 8)

    f.fill(shift(outline, 0, 9).filter(ImageFilter.GaussianBlur(P(4))), (120, 86, 76), 70)  # drop shadow
    f.fill(outline, ink)
    f.fill(silhouette, v["fur"])
    if "ear_r" in v:
        f.fill(clip(polygon(mirror(EAR_L), 10), polygon([(160, 0), (320, 0), (320, 116), (160, 116)])), v["ear_r"])
    if "ear_out" in v:
        f.fill(clip(ears, polygon([(0, 0), (320, 0), (320, 118), (0, 118)])), v["ear_out"])
    f.fill(union(polygon(EAR_IN_L, 8), polygon(mirror(EAR_IN_L), 8)), v["ear_in"])

    # the darker lip along the bottom, as in the mockup
    lip = clip(rrect(0, 252, 320, 320, 0).filter(ImageFilter.GaussianBlur(P(5))), body)
    f.fill(lip, shade(v["fur"], 0.86))

    for draw in v.get("marks", []):
        draw(f, body)
    if v.get("blush", True):
        blush(f, v.get("blush_color", (255, 160, 176)))
    v["eyes"](f)
    v.get("nose", nose)(f)
    v.get("mouth", lambda g: omega(g, ink))(f)
    whiskers(f, ink)
    for draw in v.get("top", []):
        draw(f)
    return f.img.resize((OUT_TILE, OUT_TILE), Image.Resampling.LANCZOS)


def both(draw):
    return lambda f: (draw(f, EYE_L), draw(f, EYE_R))


def siamese_mask(f, body):
    f.fill(clip(ellipse(160, 178, 92, 46), body), (112, 74, 60))


def calico_patches(f, body):
    f.fill(clip(union(ellipse(108, 166, 46, 42), ellipse(278, 282, 74, 56)), body), (72, 142, 206))


def calico_eyes(f):
    round_eye(f, EYE_L, ring=(255, 255, 255), ring_r=21)
    round_eye(f, EYE_R)


def squint(f):
    m = union(lines([(92, 154), (126, 172), (92, 190)], 9), lines([(228, 154), (194, 172), (228, 190)], 9))
    f.fill(m, (70, 44, 70))


def grumpy(f):
    for (x, y), brow in ((EYE_L, [(84, 146), (130, 162)]), (EYE_R, [(236, 146), (190, 162)])):
        f.fill(clip(ellipse(x, y + 2, 20, 14), rrect(x - 24, y - 1, x + 24, y + 24, 0)), (46, 40, 44))
        f.fill(ellipse(x - 6, y + 5, 4, 4), (255, 255, 255))
        f.fill(lines(brow, 8), (58, 104, 72))


def grumpy_mouth(f):
    f.fill(arc(160, 214, 12, 8, 200, 340, 5), INK)


def sparkle_eyes(f):
    for (x, y), lash in ((EYE_L, [(88, 158), (78, 150)]), (EYE_R, [(232, 158), (242, 150)])):
        f.fill(ellipse(x, y, 20, 22), (60, 34, 44))
        f.fill(ellipse(x - 6, y - 7, 8, 8), (255, 255, 255))
        f.fill(ellipse(x + 7, y + 8, 3.4, 3.4), (255, 255, 255))
        f.fill(lines(lash, 5), (60, 34, 44))


def bow(f):
    wings = union(polygon([(200, 54), (150, 22), (154, 90)], 8), polygon([(200, 54), (250, 22), (246, 90)], 8))
    knot = ellipse(200, 55, 15, 15)
    shape = union(wings, knot)
    f.fill(dilate(shape, 4), INK)
    f.fill(wings, (240, 96, 146))
    f.fill(knot, (214, 66, 120))
    for x, y in ((170, 42), (176, 70), (230, 42), (224, 70)):
        f.fill(ellipse(x, y, 5, 5), (255, 224, 236))


def sleepy(f):
    for x, y in (EYE_L, EYE_R):
        f.fill(arc(x, y - 8, 19, 14, 20, 160, 7), (96, 88, 104))


def sleepy_mouth(f):
    f.fill(ellipse(160, 206, 5, 4), (150, 120, 130))


def zzz(f):
    for (x, y, s) in ((232, 96, 22), (262, 66, 15)):
        f.fill(lines([(x, y), (x + s, y), (x, y + s), (x + s, y + s)], 5), (140, 130, 166))


CATS = [
    # 1 Dot: ginger tabby
    dict(name="ginger", fur=(252, 200, 112), ear_in=(255, 222, 200), eyes=both(round_eye),
         marks=[lambda f, b: stripes(f, b, (232, 146, 60)), lambda f, b: side_stripes(f, b, (232, 146, 60))]),
    # 2 Bar: blue calico
    dict(name="blue", fur=(172, 218, 246), ear_in=(250, 192, 204), ear_r=(72, 142, 206), eyes=calico_eyes,
         marks=[calico_patches]),
    # 3 Corner: siamese
    dict(name="siamese", fur=(250, 243, 230), ear_out=(112, 74, 60), ear_in=(170, 118, 100),
         eyes=both(lambda f, at: iris_eye(f, at, (124, 186, 238))), marks=[siamese_mask],
         nose=lambda f: nose(f, (70, 44, 38)), mouth=lambda f: omega(f, (250, 243, 230)), blush=False),
    # 4 Block: green fluffy, grumpy
    dict(name="green", fur=(160, 226, 178), ear_in=(112, 196, 142), fluffy=True, eyes=grumpy, mouth=grumpy_mouth,
         blush_color=(140, 206, 160)),
    # 5 L: pink with a bow
    dict(name="pink", fur=(252, 192, 208), ear_in=(255, 150, 176), eyes=sparkle_eyes, mouth=open_mouth, top=[bow],
         blush_color=(255, 136, 164)),
    # 6 T: purple, laughing
    dict(name="purple", fur=(204, 174, 242), ear_in=(240, 184, 222), eyes=squint, mouth=open_mouth,
         marks=[lambda f, b: stripes(f, b, (156, 112, 216)), lambda f, b: side_stripes(f, b, (156, 112, 216))]),
    # 7 Zigzag: grey tabby
    dict(name="grey", fur=(188, 188, 198), ear_in=(240, 180, 192), eyes=both(round_eye),
         marks=[lambda f, b: stripes(f, b, (120, 120, 134)), lambda f, b: side_stripes(f, b, (120, 120, 134))]),
    # 8 BigCorner: black
    dict(name="black", fur=(58, 52, 60), ink=(36, 28, 34), ear_in=(236, 160, 178),
         eyes=both(lambda f, at: iris_eye(f, at, (250, 212, 92), (36, 28, 34))), mouth=lambda f: omega(f, (150, 128, 140)),
         blush_color=(200, 110, 130)),
    # 9 PVP garbage: a pale grey cat asleep, so it never looks like a piece you placed
    dict(name="sleepy", fur=(214, 210, 220), ear_in=(226, 208, 220), eyes=sleepy, mouth=sleepy_mouth, top=[zzz],
         blush=False),
]


def tile_rect(i):
    col, row = i % COLS, i // COLS
    return (col * (OUT_TILE + GAP), row * (OUT_TILE + GAP), OUT_TILE, OUT_TILE)


# ---- preview: the faces at the sizes the game shows them, and a board, on the game's own colors

BG = (255, 251, 243)
CELL_EMPTY = (234, 244, 251)
INSET = 0.08  # Theme.Spacing.CellInset
BOARD = [
    "..1122..",
    ".11.2...",
    "....55..",
    "3...5...",
    "33.44267",
    "...44.6.",
    "72299.66",
    "8.888...",
]


def face_at(tile, block_px):
    size = round(block_px * TILE / BLOCK)
    return tile.resize((size, size), Image.Resampling.LANCZOS)


def draw_board(sheet, tiles, x0, y0, cell):
    d = ImageDraw.Draw(sheet)
    block = cell * (1 - 2 * INSET)
    for y, row in enumerate(BOARD):
        for x in range(8):
            bx, by = x0 + x * cell + cell * INSET, y0 + y * cell + cell * INSET
            d.rounded_rectangle((bx, by, bx + block, by + block), radius=block * 0.18, fill=CELL_EMPTY)
    for y, row in enumerate(BOARD):  # top to bottom, so a lower cat's ears sit over the cat above
        for x, ch in enumerate(row):
            if ch != ".":
                face = face_at(tiles[int(ch) - 1], block)
                cx, cy = x0 + x * cell + cell / 2, y0 + y * cell + cell / 2
                sheet.alpha_composite(face, (round(cx - face.width / 2), round(cy - face.height / 2)))


def preview(tiles):
    sheet = Image.new("RGBA", (1180, 1020), BG + (255,))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("arialbd.ttf", 22)
    except OSError:
        font = ImageFont.load_default()
    names = ["1 Dot", "2 Bar", "3 Corner", "4 Block", "5 L", "6 T", "7 Zigzag", "8 BigCorner", "9 Garbage"]
    d.text((40, 24), "56 px (PC)", fill=INK, font=font)
    for i, t in enumerate(tiles):
        face = face_at(t, 56)
        sheet.alpha_composite(face, (40 + i * 92, 64))
        d.text((40 + i * 92, 140), names[i], fill=(125, 107, 120), font=ImageFont.load_default())
    d.text((40, 178), "38 px (phone portrait)", fill=INK, font=font)
    for i, t in enumerate(tiles):
        sheet.alpha_composite(face_at(t, 38), (40 + i * 64, 214))
    d.text((40, 290), "Board, 72 px cells (PC)", fill=INK, font=font)
    draw_board(sheet, tiles, 40, 330, 72)
    d.text((680, 290), "Board, 44 px cells (phone)", fill=INK, font=font)
    draw_board(sheet, tiles, 680, 330, 44)
    return sheet.convert("RGB")


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    tiles = [cat(v) for v in CATS]
    rows = math.ceil(len(tiles) / COLS)
    atlas = Image.new("RGBA", (COLS * (OUT_TILE + GAP) - GAP, rows * (OUT_TILE + GAP) - GAP), (0, 0, 0, 0))
    manifest = {"tile": OUT_TILE, "faceScale": TILE / BLOCK, "colors": []}
    for i, t in enumerate(tiles):
        x, y, w, h = tile_rect(i)
        atlas.alpha_composite(t, (x, y))
        manifest["colors"].append({"color": i + 1, "name": CATS[i]["name"], "offset": [x, y], "size": [w, h]})
    atlas.save(os.path.join(out_dir, "atlas.png"))
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=1)
    preview(tiles).save(os.path.join(out_dir, "preview.png"))
    print("atlas", atlas.size, "->", out_dir)


if __name__ == "__main__":
    main(sys.argv[1])
