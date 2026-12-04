"""Block skins "Gem", "Plush" and "Sketch", drawn after the mockups (docs/mockups/skins).
usage: python -I blocky.py <out_dir> [gem=<asset id> plush=<asset id> sketch=<asset id>]
For each skin writes <out_dir>/<skin>/atlas.png (every color in one image, so a skin is one asset id),
manifest.json (the rect of each color) and preview.png (the faces at PC and phone sizes, and a board).
With asset ids (after uploading the atlases) it also prints the entries for BlockSkins.images, ready to paste.

A tile is TILE units square and the block fills the middle of it; a skin with a margin (Sketch's overshooting strokes)
draws past the block, so in game the face image is TILE / block size times the block's size, centred on it."""
import json
import math
import os
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

TILE = 320
S = 4  # supersampling: drawing pixels per unit
W = TILE * S
OUT_TILE = 320  # pixels per tile in the atlas
GAP = 16  # transparent pixels between atlas tiles, so neighbours never bleed when the image is scaled
COLS = 3
WHITE = (255, 255, 255)
INK = (74, 63, 78)  # the mockups' pen and text color

# Theme.Colors.Pieces and PieceOutlines, by block color: 1..8, then 9 = PVP garbage.
NAMES = ["butter", "sky", "peach", "mint", "pink", "lavender", "aqua", "coral", "garbage"]
BASE = ["#ffe08a", "#9fd8ff", "#ffc4a0", "#b4ebc4", "#ffb3c9", "#cfbdff", "#9ee6e0", "#ff9e9e", "#c9c3cd"]
EDGE = ["#e0b850", "#62b2e8", "#e8956a", "#74c690", "#e57fa0", "#9f86e6", "#5cc4bc", "#e06a6a", "#9d95a3"]
GARBAGE = 8  # index of the garbage color


def rgb(h):
    return tuple(int(h[i : i + 2], 16) for i in (1, 3, 5))


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def hexc(c):
    return "#%02x%02x%02x" % c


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


def polygon(points):
    m = new_mask()
    ImageDraw.Draw(m).polygon([(P(x), P(y)) for x, y in points], fill=255)
    return m


def lines(points, width):
    m = new_mask()
    d = ImageDraw.Draw(m)
    pts = [(P(x), P(y)) for x, y in points]
    d.line(pts, fill=255, width=max(1, int(P(width))), joint="curve")
    r = P(width) / 2
    for x, y in (pts[0], pts[-1]):  # round caps
        d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    return m


def union(*ms):
    r = ms[0]
    for m in ms[1:]:
        r = ImageChops.lighter(r, m)
    return r


def clip(m, base):
    return ImageChops.multiply(m, base)


def soften(m, r):
    """Rounds the corners of a hard mask by r units."""
    return m.filter(ImageFilter.GaussianBlur(P(r) * 0.5)).point(lambda v: 255 if v > 127 else 0)


class Face:
    def __init__(self):
        self.img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    def fill(self, mask, color, alpha=255):
        layer = Image.new("RGBA", (W, W), color + (255,))
        layer.putalpha(mask if alpha == 255 else mask.point(lambda v: v * alpha // 255))
        self.img.alpha_composite(layer)

    def tile(self):
        return self.img.resize((OUT_TILE, OUT_TILE), Image.Resampling.LANCZOS)


def rrect_path(x0, y0, x1, y1, r, step=1.0):
    """Points around a rounded rectangle, clockwise from the top left, about `step` units apart."""
    pts = []

    def line(ax, ay, bx, by):
        n = max(1, int(math.hypot(bx - ax, by - ay) / step))
        pts.extend((ax + (bx - ax) * i / n, ay + (by - ay) * i / n) for i in range(n))

    def corner(cx, cy, a0):
        n = max(1, int(math.pi * r / 2 / step))
        pts.extend(
            (cx + r * math.cos(math.radians(a0 + 90 * i / n)), cy + r * math.sin(math.radians(a0 + 90 * i / n)))
            for i in range(n)
        )

    line(x0 + r, y0, x1 - r, y0)
    corner(x1 - r, y0 + r, -90)
    line(x1, y0 + r, x1, y1 - r)
    corner(x1 - r, y1 - r, 0)
    line(x1 - r, y1, x0 + r, y1)
    corner(x0 + r, y1 - r, 90)
    line(x0, y1 - r, x0, y0 + r)
    corner(x0 + r, y0 + r, 180)
    return pts


def dashed(path, dash, gap, width):
    """A dashed stroke along a closed path of points."""
    m = new_mask()
    walked, run = 0.0, []
    for (ax, ay), (bx, by) in zip(path, path[1:] + path[:1]):
        on = walked % (dash + gap) < dash
        if on:
            run.append((ax, ay))
        elif len(run) > 1:
            m = union(m, lines(run, width))
            run = []
        else:
            run = []
        walked += math.hypot(bx - ax, by - ay)
    if len(run) > 1:
        m = union(m, lines(run, width))
    return m


def star(cx, cy, r):
    """A four-pointed sparkle."""
    pts = []
    for i in range(8):
        a = math.radians(i * 45 - 90)
        k = r if i % 2 == 0 else r * 0.28
        pts.append((cx + k * math.cos(a), cy + k * math.sin(a)))
    return polygon(pts)


def heart(cx, cy, w):
    r = w * 0.27
    lobes = union(ellipse(cx - w * 0.23, cy - w * 0.08, r, r), ellipse(cx + w * 0.23, cy - w * 0.08, r, r))
    tip = polygon([(cx - w * 0.48, cy + w * 0.0), (cx + w * 0.48, cy + w * 0.0), (cx, cy + w * 0.46)])
    return soften(union(lobes, tip), w * 0.06)


# ---- the skins: each draws one block color i on a Face, inside the block square o..o+b


def gem(f, i, o, b):
    """Cut gem: a dark rim, four facets (light top, base left, mid right, dark bottom), a pale table, a sparkle."""
    base, edge = rgb(BASE[i]), rgb(EDGE[i])
    rim = 0.04 * b
    f.fill(rrect(o, o, o + b, o + b, 0.2 * b), mix(edge, INK, 0.35))
    inner = rrect(o + rim, o + rim, o + b - rim, o + b - rim, 0.17 * b)
    t0, t1, e0, e1 = o + 0.25 * b, o + 0.75 * b, o, o + b
    facets = [
        ([(e0, e0), (e1, e0), (t1, t0), (t0, t0)], mix(base, WHITE, 0.35)),  # top
        ([(e0, e0), (t0, t0), (t0, t1), (e0, e1)], base),  # left
        ([(e1, e0), (e1, e1), (t1, t1), (t1, t0)], mix(base, edge, 0.5)),  # right
        ([(e0, e1), (t0, t1), (t1, t1), (e1, e1)], edge),  # bottom
    ]
    for pts, color in facets:
        f.fill(clip(polygon(pts), inner), color)
    f.fill(polygon([(t0, t0), (t1, t0), (t1, t1), (t0, t1)]), mix(base, WHITE, 0.55))
    seams = union(*(lines([(a, a2), (c, c2)], 0.012 * b) for a, a2, c, c2 in [
        (e0, e0, t0, t0), (e1, e0, t1, t0), (e1, e1, t1, t1), (e0, e1, t0, t1)]))
    f.fill(clip(seams, inner), WHITE, 120)
    if i != GARBAGE:  # garbage is a dull stone
        f.fill(star(o + 0.38 * b, o + 0.39 * b, 0.1 * b), WHITE)


def plush(f, i, o, b):
    """Stuffed cushion: a soft rim, dashed white stitching, a shine and an embroidered heart (an X on garbage)."""
    base, edge = rgb(BASE[i]), rgb(EDGE[i])
    rim = 0.035 * b
    f.fill(rrect(o, o, o + b, o + b, 0.3 * b), edge)
    f.fill(rrect(o + rim, o + rim, o + b - rim, o + b - rim, 0.27 * b), base)
    f.fill(ellipse(o + 0.35 * b, o + 0.25 * b, 0.21 * b, 0.11 * b), mix(base, WHITE, 0.35), 230)
    s = 0.12 * b
    f.fill(dashed(rrect_path(o + s, o + s, o + b - s, o + b - s, 0.18 * b), 0.07 * b, 0.045 * b, 0.022 * b), WHITE)
    thread = mix(base, edge, 0.75)
    if i == GARBAGE:
        c, k = o + 0.53 * b, 0.13 * b
        f.fill(union(lines([(c - k, c - k), (c + k, c + k)], 0.07 * b), lines([(c + k, c - k), (c - k, c + k)], 0.07 * b)), thread)
    else:
        f.fill(heart(o + 0.5 * b, o + 0.52 * b, 0.34 * b), thread)


# Sketch's hand-drawn square, as fractions of the block: corners (TL, TR, BR, BL) and how far each edge bows out.
SKETCH_CORNERS = [(0.03, 0.02), (0.99, 0.0), (0.985, 0.99), (0.02, 1.0)]
SKETCH_BOW = [0.004, 0.01, 0.008, 0.0]


def sketch_outline(o, b):
    pts = []
    for k in range(4):
        (ax, ay), (bx, by) = SKETCH_CORNERS[k], SKETCH_CORNERS[(k + 1) % 4]
        nx, ny = by - ay, ax - bx  # outward normal (clockwise path)
        ln = math.hypot(nx, ny)
        mx, my = (ax + bx) / 2 + nx / ln * SKETCH_BOW[k], (ay + by) / 2 + ny / ln * SKETCH_BOW[k]
        for s in range(24):  # quadratic curve through the bowed midpoint
            t = s / 24
            x = (1 - t) ** 2 * ax + 2 * (1 - t) * t * (2 * mx - (ax + bx) / 2) + t * t * bx
            y = (1 - t) ** 2 * ay + 2 * (1 - t) * t * (2 * my - (ay + by) / 2) + t * t * by
            pts.append((o + x * b, o + y * b))
    return pts


def sketch(f, i, o, b):
    """Ink on paper: a wobbly square, strokes overshooting the top left corner, marker fill with diagonal hatching."""
    base, edge = rgb(BASE[i]), rgb(EDGE[i])
    outline = sketch_outline(o, b)
    body = polygon(outline)
    f.fill(body, base)
    gap = 0.045 * b if i == GARBAGE else 0.075 * b  # garbage is hatched denser
    hatch = union(*(lines([(o + x, o + b * 1.1), (o + x + b * 1.2, o - b * 0.1)], 0.018 * b)
                    for x in [-1.2 * b + k * gap for k in range(int(2.4 * b / gap) + 1)]))
    f.fill(clip(hatch, body), mix(base, edge, 0.5))
    (lx, ly), (rx, ry), _, (bx, by) = SKETCH_CORNERS
    over = union(
        lines([(o + (lx - 0.07) * b, o + ly * b), (o + (rx + 0.05) * b, o + ry * b)], 0.012 * b),
        lines([(o + lx * b, o + (ly - 0.06) * b), (o + bx * b, o + (by + 0.06) * b)], 0.012 * b),
    )
    f.fill(over, INK, 110)
    f.fill(lines(outline + outline[:1], 0.026 * b), INK)
    f.fill(lines([(o + 0.13 * b, o + 0.17 * b), (o + 0.18 * b, o + 0.12 * b), (o + 0.28 * b, o + 0.1 * b)], 0.035 * b), WHITE)


# id -> (drawing, margin in units around the block, tone of each color for effects around a block)
SKINS = {
    "gem": (gem, 4, [hexc(mix(rgb(e), INK, 0.35)) for e in EDGE]),
    "plush": (plush, 4, EDGE),
    "sketch": (sketch, 24, EDGE),
}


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


def face_at(tile, block_px, scale):
    size = round(block_px * scale)
    return tile.resize((size, size), Image.Resampling.LANCZOS)


def draw_board(sheet, tiles, scale, x0, y0, cell):
    d = ImageDraw.Draw(sheet)
    block = cell * (1 - 2 * INSET)
    for y, row in enumerate(BOARD):
        for x in range(8):
            bx, by = x0 + x * cell + cell * INSET, y0 + y * cell + cell * INSET
            d.rounded_rectangle((bx, by, bx + block, by + block), radius=block * 0.18, fill=CELL_EMPTY)
    for y, row in enumerate(BOARD):
        for x, ch in enumerate(row):
            if ch != ".":
                face = face_at(tiles[int(ch) - 1], block, scale)
                cx, cy = x0 + x * cell + cell / 2, y0 + y * cell + cell / 2
                sheet.alpha_composite(face, (round(cx - face.width / 2), round(cy - face.height / 2)))


def preview(tiles, scale):
    sheet = Image.new("RGBA", (1180, 1020), BG + (255,))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("arialbd.ttf", 22)
    except OSError:
        font = ImageFont.load_default()
    names = ["1 Dot", "2 Bar", "3 Corner", "4 Block", "5 L", "6 T", "7 Zigzag", "8 BigCorner", "9 Garbage"]
    d.text((40, 24), "56 px (PC)", fill=INK, font=font)
    for i, t in enumerate(tiles):
        sheet.alpha_composite(face_at(t, 56, scale), (40 + i * 92, 64))
        d.text((40 + i * 92, 140), names[i], fill=(125, 107, 120), font=ImageFont.load_default())
    d.text((40, 178), "38 px (phone portrait)", fill=INK, font=font)
    for i, t in enumerate(tiles):
        sheet.alpha_composite(face_at(t, 38, scale), (40 + i * 64, 214))
    d.text((40, 290), "Board, 72 px cells (PC)", fill=INK, font=font)
    draw_board(sheet, tiles, scale, 40, 330, 72)
    d.text((680, 290), "Board, 44 px cells (phone)", fill=INK, font=font)
    draw_board(sheet, tiles, scale, 680, 330, 44)
    return sheet.convert("RGB")


def draw(skin, out_dir):
    paint, margin, outlines = SKINS[skin]
    block = TILE - 2 * margin
    tiles = []
    for i in range(len(BASE)):
        f = Face()
        paint(f, i, margin, block)
        tiles.append(f.tile())
    rows = math.ceil(len(tiles) / COLS)
    atlas = Image.new("RGBA", (COLS * (OUT_TILE + GAP) - GAP, rows * (OUT_TILE + GAP) - GAP), (0, 0, 0, 0))
    manifest = {"tile": OUT_TILE, "faceScale": round(TILE / block, 4), "outlines": outlines, "colors": []}
    for i, t in enumerate(tiles):
        x, y, w, h = tile_rect(i)
        atlas.alpha_composite(t, (x, y))
        manifest["colors"].append({"color": i + 1, "name": NAMES[i], "offset": [x, y], "size": [w, h]})
    os.makedirs(out_dir, exist_ok=True)
    atlas.save(os.path.join(out_dir, "atlas.png"))
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=1)
    preview(tiles, manifest["faceScale"]).save(os.path.join(out_dir, "preview.png"))
    print(skin, "atlas", atlas.size, "->", out_dir)
    return manifest


def luau_entry(skin, asset_id, m):
    """The skin's entry in BlockSkins.images (src/client/Cosmetics/BlockSkins.luau)."""
    offsets = "\n".join(f"\t\t\t{{ {c['offset'][0]}, {c['offset'][1]} }}, -- {c['color']} {c['name']}" for c in m["colors"])
    outlines = "\n".join(f'\t\t\t"{o}",' for o in m["outlines"])
    return (f'\t{skin} = {{\n\t\timage = "rbxassetid://{asset_id}",\n\t\ttile = {m["tile"]},\n'
            f'\t\toffsets = {{\n{offsets}\n\t\t}},\n\t\tfaceScale = {m["faceScale"]},\n'
            f'\t\toutlines = {{\n{outlines}\n\t\t}},\n\t}},')


def main(out_dir, args):
    ids = dict(a.split("=", 1) for a in args)
    unknown = set(ids) - set(SKINS)
    if unknown:
        sys.exit(f"unknown skin(s): {', '.join(sorted(unknown))}")
    entries = []
    for skin in SKINS:
        m = draw(skin, os.path.join(out_dir, skin))
        if skin in ids:
            entries.append(luau_entry(skin, ids[skin], m))
    if entries:
        print("\n-- paste into BlockSkins.images:\n" + "\n".join(entries))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
