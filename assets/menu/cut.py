# Trims the Main Menu's images to what they draw and shrinks them for upload (Theme.Images.Menu*).
#   python cut.py <folder with 2.webp (mascot), 3.webp (icon sheet), 4.webp (logo)> <output folder>
import sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]

def save(im, name, side):
    im.putalpha(im.split()[3].point(lambda v: 0 if v <= 24 else v))  # drop the faint haze around the drawing
    left, top, right, bottom = im.getbbox()
    pad = 8
    im = im.crop((max(0, left - pad), max(0, top - pad), min(im.width, right + pad), min(im.height, bottom + pad)))
    im.thumbnail((side, side), Image.LANCZOS)
    im.save(f'{out}/{name}.png', optimize=True)
    print(name, im.size, round(im.width / im.height, 3))

save(Image.open(f'{src}/2.webp').convert('RGBA'), 'menu_mascot', 512)
save(Image.open(f'{src}/4.webp').convert('RGBA'), 'menu_logo', 1024)
sheet = Image.open(f'{src}/3.webp').convert('RGBA')
ROWS = [(60, 440), (560, 915), (1040, 1355)]  # each row's icons, above their labels
NAMES = [['icon_play', 'icon_ranked', 'icon_coop'],
         ['icon_leaderboard', 'icon_cosmetic', 'icon_settings'],
         ['icon_tutorial', 'icon_support', 'icon_codes']]
for r, (top, bottom) in enumerate(ROWS):
    for c in range(3):
        box = (262, 140, 500, 410) if (r, c) == (0, 0) else (c * 667, top, (c + 1) * 667, bottom)  # Play: no sparkles
        save(sheet.crop(box), NAMES[r][c], 256)

# Support us: the heart alone (the "+♥" bubble is drawn in code on the button's corner). The bubble hides the heart's
# right lobe, so the heart is its left half and that half mirrored, the shine kept on the left only.
heart = sheet.crop((840, 1060, 840 + 200, 1060 + 285))
px = heart.load()
tip = max((y, x) for x in range(heart.width) for y in range(heart.height) if px[x, y][3] > 128)
cx = tip[1]  # the bottom tip: the heart's middle
whole = Image.new('RGBA', (2 * cx + 1, heart.height))
whole.paste(heart.crop((0, 0, cx + 1, heart.height)), (0, 0))
whole.paste(heart.crop((0, 0, cx, heart.height)).transpose(Image.FLIP_LEFT_RIGHT), (cx + 1, 0))
wx = whole.load()
base = wx[cx - 50, 170]  # the heart's pink
for y in range(whole.height):
    for x in range(cx + 1, whole.width):
        r, g, b, a = wx[x, y]
        if a > 0 and r > 150 and r + g + b > sum(base[:3]) + 20:  # lighter than the pink, not the outline: the shine
            wx[x, y] = (*base[:3], a)
save(whole, 'icon_heart', 256)

# The menu's sky (a soft picture: 1024 wide is plenty).
sky = Image.open(f'{src}/5.webp').convert('RGB')
sky.thumbnail((1024, 1024), Image.LANCZOS)
sky.save(f'{out}/menu_background.png', optimize=True)
print('menu_background', sky.size)

# The tagline's ribbon: the Leaderboard's gold ribbon (assets/leaderboard/ribbon.png) turned pink.
ribbon = Image.open(f'{out}/../leaderboard/ribbon.png').convert('RGBA')
h, s, v = ribbon.convert('RGB').convert('HSV').split()
h = h.point(lambda _: 240)  # 240/255 of the way round: pink
s = s.point(lambda x: int(x * 0.55))
pink = Image.merge('HSV', (h, s, v)).convert('RGB')
pink.putalpha(ribbon.split()[3])
# Near the size it is shown at (about 70 px tall), so Roblox doesn't shrink it with its thin outline breaking up; resized
# premultiplied, then the edge colours bled into the clear pixels: Roblox blends their (black) colour into the edges.
pink = pink.convert('RGBa').resize((463, 72), Image.LANCZOS).convert('RGBA')
from PIL import ImageFilter
alpha = pink.split()[3]
solid = Image.new('RGBA', pink.size)
solid.paste(pink.convert('RGB'), mask=alpha.point(lambda a: 255 if a > 0 else 0))
for radius in (2, 4, 8, 16):
    spread = solid.convert('RGBa').filter(ImageFilter.GaussianBlur(radius)).convert('RGBA')
    spread.paste(solid, mask=solid.split()[3])
    solid = spread
bled = solid.convert('RGB')
bled.putalpha(alpha)
bled.save(f'{out}/menu_ribbon.png', optimize=True)
print('menu_ribbon', bled.size)
