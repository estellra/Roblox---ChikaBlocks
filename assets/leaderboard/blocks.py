# Draws the podium's three blocks (Theme.Images.LeaderboardBlock*): a box seen a little from above and the right, with
# its place on a coin. Names and values are drawn in code over the front face.
#   python blocks.py <output folder>
# Every block has the same front width and depth; only the front's height differs. LeaderboardView's PODIUM numbers
# (front face and coin, as shares of the image) come from what this prints.
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

out = sys.argv[1]
S = 3  # drawn this many times larger, then shrunk: smooth edges
FW, DX, DY, PAD = 370, 50, 56, 14  # front width, depth to the right and up, room around
COIN = 140
LINE = (78, 61, 74)  # Theme.Colors.Outline
FONT = 'C:/Windows/Fonts/ARLRDBD.TTF'

BLOCKS = {
    # name: front height, front top/bottom colors, top face, side face, edge, coin, coin rim, number
    'block_gold': (530, (255, 226, 128), (244, 190, 92), (255, 238, 166), (234, 176, 74), (176, 122, 46),
                   (252, 204, 92), (214, 150, 52), (255, 240, 184)),
    'block_silver': (394, (232, 238, 245), (182, 193, 208), (244, 247, 251), (168, 179, 196), (104, 114, 134),
                     (206, 214, 225), (138, 149, 168), (246, 248, 252)),
    'block_bronze': (326, (246, 190, 154), (224, 156, 118), (250, 212, 188), (204, 138, 102), (150, 88, 60),
                     (232, 160, 120), (176, 104, 72), (255, 226, 206)),
}
PLACE = {'block_gold': '1', 'block_silver': '2', 'block_bronze': '3'}


def lerp(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def rounded(points, size, radius):
    # A polygon mask with its corners rounded: blur the sharp shape, then cut it again at half.
    mask = Image.new('L', size, 0)
    ImageDraw.Draw(mask).polygon(points, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(radius))
    return mask.point(lambda v: 255 if v >= 128 else 0)


def star(draw, cx, cy, r, fill):
    pts = []
    for i in range(8):
        k = r if i % 2 == 0 else r * 0.28
        ang = i * 3.14159 / 4
        import math
        pts.append((cx + k * math.sin(ang), cy - k * math.cos(ang)))
    draw.polygon(pts, fill=fill)


for name, (fh, front_a, front_b, top, side, edge, coin, rim, digit) in BLOCKS.items():
    W, H = (FW + DX + 2 * PAD) * S, (fh + DY + 2 * PAD) * S
    p, fw, dx, dy, h = PAD * S, FW * S, DX * S, DY * S, fh * S
    x0, y0 = p, p + dy  # the front's top left
    front = [(x0, y0), (x0 + fw, y0), (x0 + fw, y0 + h), (x0, y0 + h)]
    topf = [(x0, y0), (x0 + dx, p), (x0 + dx + fw, p), (x0 + fw, y0)]
    sidef = [(x0 + fw, y0), (x0 + fw + dx, p), (x0 + fw + dx, p + h), (x0 + fw, y0 + h)]
    whole = [(x0, y0), (x0 + dx, p), (x0 + dx + fw, p), (x0 + fw + dx, p + h), (x0 + fw, y0 + h), (x0, y0 + h)]

    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    paint = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(paint)
    for y in range(y0, y0 + h):  # the front: lighter at the top
        d.line([(x0, y), (x0 + fw, y)], fill=lerp(front_a, front_b, (y - y0) / h))
    d.polygon(topf, fill=top)
    d.polygon(sidef, fill=side)
    # Shine: two soft stripes across the front, from the lower left up to the right.
    shine = Image.new('L', (W, H), 0)
    sd = ImageDraw.Draw(shine)
    for off, width, alpha in ((0.18, 0.16, 70), (0.42, 0.06, 55)):
        a = x0 + fw * off
        sd.polygon([(a, y0 + h), (a + fw * width, y0 + h), (a + fw * width + h * 0.7, y0), (a + h * 0.7, y0)],
                   fill=alpha)
    clip = Image.new('L', (W, H), 0)
    ImageDraw.Draw(clip).polygon(front, fill=255)
    shine = Image.composite(shine, Image.new('L', (W, H), 0), clip)
    paint = Image.composite(Image.new('RGBA', (W, H), (255, 255, 255, 255)), paint, shine)
    d = ImageDraw.Draw(paint)
    lw = 5 * S
    # Edges between the faces.
    d.line([(x0, y0), (x0 + fw, y0), (x0 + fw + dx, p)], fill=edge, width=lw // 2 + S)
    d.line([(x0 + fw, y0), (x0 + fw, y0 + h)], fill=edge, width=lw // 2 + S)
    # The coin with its place, near the front's top (the gold one lower, under a crown).
    cx = x0 + fw / 2
    cy = y0 + {'block_gold': 0.55, 'block_silver': 0.32, 'block_bronze': 0.27}[name] * fw
    r = COIN * S / 2
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rim, outline=edge, width=lw // 2 + S)
    r2 = r * 0.8
    d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=coin, outline=lerp(rim, (255, 255, 255), 0.35), width=3 * S)
    font = ImageFont.truetype(FONT, int(r * 1.3))
    d.text((cx + 2 * S, cy + 3 * S), PLACE[name], font=font, fill=rim, anchor='mm')
    d.text((cx, cy), PLACE[name], font=font, fill=digit, anchor='mm', stroke_width=2 * S, stroke_fill=edge)
    if name == 'block_gold':
        cw, ct = r * 1.1, cy - r - 4 * S  # a crown sitting on the coin
        crown = [(cx - cw / 2, ct), (cx - cw / 2 - 4 * S, ct - cw * 0.55), (cx - cw / 4, ct - cw * 0.25),
                 (cx, ct - cw * 0.7), (cx + cw / 4, ct - cw * 0.25), (cx + cw / 2 + 4 * S, ct - cw * 0.55),
                 (cx + cw / 2, ct)]
        d.polygon(crown, fill=lerp(coin, (255, 255, 255), 0.25), outline=edge, width=lw // 2 + S)
        star(d, x0 + fw * 0.82, y0 + fw * 0.36, 16 * S, (255, 255, 255))
        star(d, x0 + fw * 0.16, y0 + fw * 0.78, 10 * S, (255, 255, 255))

    shape = rounded(whole, (W, H), 6 * S)
    img = Image.composite(paint, img, shape)
    # The outline: the shape grown by the line's width, under the paint.
    grown = shape.filter(ImageFilter.MaxFilter(lw * 2 + 1))
    outline = Image.new('RGBA', (W, H), LINE + (255,))
    base = Image.composite(outline, Image.new('RGBA', (W, H), (0, 0, 0, 0)), grown)
    base.alpha_composite(img)
    base = base.resize((W // S, H // S), Image.LANCZOS)
    base.save(f'{out}/{name}.png', optimize=True)

    w, hh = W / S, H / S
    print(f'{name} {base.size} front x {PAD / w:.4f}..{(PAD + FW) / w:.4f} y {(PAD + DY) / hh:.4f}..'
          f'{(PAD + DY + fh) / hh:.4f} coin bottom {(PAD + DY + (cy / S - y0 / S) + COIN / 2) / hh:.4f}')
