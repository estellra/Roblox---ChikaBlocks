# Trims the Co-op screen's images to what they draw and shrinks them for upload (Theme.Images.Coop*, Icon*).
#   python cut.py <folder with 2.webp .. 7.webp> <output folder>
import sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
FILES = {  # source -> (name, longest side)
    2: ('icon_invite', 256),
    3: ('icon_duel', 256),
    4: ('coop_art', 1024),
    5: ('icon_people', 256),
    6: ('icon_ticket', 256),
    7: ('icon_bot', 256),
}

for n, (name, side) in FILES.items():
    im = Image.open(f'{src}/{n}.webp').convert('RGBA')
    im.putalpha(im.split()[3].point(lambda v: 0 if v <= 24 else v))  # drop the faint haze around the drawing
    left, top, right, bottom = im.getbbox()
    pad = 12
    im = im.crop((max(0, left - pad), max(0, top - pad), min(im.width, right + pad), min(im.height, bottom + pad)))
    im.thumbnail((side, side), Image.LANCZOS)
    im.save(f'{out}/{name}.png', optimize=True)
    print(name, im.size)
