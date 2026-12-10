# Cuts the Enter code mockup into the layers RedeemView places (pixels in RedeemView match these crops).
#   python cut_layers.py <folder with the mockup's 1.webp .. 6.webp> <output folder>
# Also writes bg.png (the mockup's sky without the middle), used only for the design canvas.
import sys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
L = lambda n: Image.open(f'{src}/{n}.webp').convert('RGBA')

def clean_alpha(im):
    a = im.split()[3].point(lambda v: 0 if v <= 24 else v)
    im.putalpha(a)
    return im

# Background: the mockup with its centre band repainted from the vertical sky gradient.
bg = Image.open(f'{src}/1.webp').convert('RGB')
px = bg.load()
for y in range(330, 800):
    c = px[30, y]
    for x in range(340, 1680):
        px[x, y] = c
bg.save(f'{out}/bg.png', optimize=True)

title = clean_alpha(L(2))
title.crop((709, 403, 1310, 494)).save(f'{out}/title.png', optimize=True)
title.crop((742, 747, 1259, 786)).save(f'{out}/subtitle.png', optimize=True)
clean_alpha(L(3)).crop((474, 346, 677, 541)).save(f'{out}/mascot.png', optimize=True)
clean_alpha(L(4)).crop((613, 375, 1386, 752)).save(f'{out}/submit.png', optimize=True)

# Input bar: shorten the field so it ends at x=1258, leaving room for Submit as in the mockup.
bar = clean_alpha(L(5))
cap = bar.crop((1440, 545, 1558, 690))
fill = Image.new('RGBA', (1558 - 1250, 690 - 545), (254, 247, 236, 255))
bar.paste(fill, (1250, 545))
bar.paste(cap, (1440 - 298, 545))
bar.crop((413, 516, 1587, 724)).save(f'{out}/bar.png', optimize=True)

deco = clean_alpha(L(6))
deco.crop((358, 453, 741, 751)).save(f'{out}/deco_left.png', optimize=True)
deco.crop((1258, 403, 1648, 748)).save(f'{out}/deco_right.png', optimize=True)
