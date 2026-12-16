# Trims the Cosmetic screen's images to what they draw and shrinks them for upload (Theme.Images.Cosmetic*).
#   python cut.py <folder with 6.webp .. 14.webp> <output folder>
import sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
FILES = {  # source -> (name, longest side)
    6: ('icon_sfx', 256),
    7: ('icon_combo', 256),
    8: ('icon_board', 256),
    9: ('icon_wallpaper', 256),
    10: ('icon_blocks', 256),
    11: ('note', 256),
    12: ('tape', 512),
    13: ('mascot', 384),
    14: ('sparkle', 256),
}

for n, (name, side) in FILES.items():
    im = Image.open(f'{src}/{n}.webp').convert('RGBA')
    im.putalpha(im.split()[3].point(lambda v: 0 if v <= 24 else v))  # drop the faint haze around the drawing
    left, top, right, bottom = im.split()[3].point(lambda v: 255 if v > 120 else 0).getbbox()  # the mascot has a pale smear to its right
    pad = 12
    im = im.crop((max(0, left - pad), max(0, top - pad), min(im.width, right + pad), min(im.height, bottom + pad)))
    im.thumbnail((side, side), Image.LANCZOS)
    im.save(f'{out}/{name}.png', optimize=True)
    print(name, im.size)
