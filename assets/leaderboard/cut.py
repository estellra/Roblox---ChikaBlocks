# Trims the Leaderboard screen's images to what they draw and shrinks them for upload (Theme.Images.Leaderboard*).
#   python cut.py <folder with 2.webp .. 4.webp> <output folder>
import sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
FILES = {  # source -> (name, longest side, trim): the confetti is a whole backdrop, so its soft edge stays
    2: ('bunting', 1024, True),
    3: ('confetti', 1024, False),
    4: ('ribbon', 1024, True),
}

for n, (name, side, trim) in FILES.items():
    im = Image.open(f'{src}/{n}.webp').convert('RGBA')
    if trim:
        im.putalpha(im.split()[3].point(lambda v: 0 if v <= 24 else v))  # drop the faint haze around the drawing
        left, top, right, bottom = im.getbbox()
        pad = 4
        im = im.crop((max(0, left - pad), max(0, top - pad), min(im.width, right + pad), min(im.height, bottom + pad)))
    im.thumbnail((side, side), Image.LANCZOS)
    im.save(f'{out}/{name}.png', optimize=True)
    print(name, im.size)
