#!/usr/bin/env python3
"""Makes rom/deck.mif and rom/deck_pal.hex, the photo of the deck view, from the picture of the
MiSTer core (games/HX20/boot2.rom, by uiterlix, GPL v3).

    tools/mkdeck.py HX20_MiSTer/games/HX20/boot2.rom [preview.png]

The photo is 640x432, with 256 colors of 18 bits. Each dot of the LCD is 2x2 pixels, and its first
one is at LCD (rtl/video.sv). Needs Pillow."""
import sys
from PIL import Image

W, H, LCD, SCALE = 640, 432, (191, 72), 2.5
d = open(sys.argv[1], 'rb').read()
assert d[4339200:4339208] == b'HX20DECK'
x, y = (int.from_bytes(d[i:i + 2], 'little') for i in (4339208, 4339210))
rgb = bytearray()
for i in range(0, 1920 * 1080 * 2, 2):
    v = d[i] | d[i + 1] << 8
    rgb += bytes(((v >> 11) * 255 // 31, (v >> 5 & 63) * 255 // 63, (v & 31) * 255 // 31))
im = Image.frombytes('RGB', (1920, 1080), bytes(rgb))
left, top = x - LCD[0] * SCALE, y - LCD[1] * SCALE
im = im.resize((W, H), Image.LANCZOS, box=(left, top, left + W * SCALE, top + H * SCALE))
# the palette has 6 bits for each color, as the VGA of most of the boards
# (40 of them are for the few pixels with color, that would be lost in the greys)
def colors(image, n):
    pal = image.quantize(n, Image.Quantize.MEDIANCUT).getpalette()[:n * 3]
    return pal + [0] * (n * 3 - len(pal))


data = im.tobytes()
vivid = b''.join(data[i:i + 3] for i in range(0, len(data), 3) if max(data[i:i + 3]) - min(data[i:i + 3]) > 40)
pal = colors(im, 216) + colors(Image.frombytes('RGB', (len(vivid) // 3, 1), vivid), 40)
six = [min(63, (v * 63 + 127) // 255) for v in pal]
p = Image.new('P', (1, 1))
p.putpalette([v * 255 // 63 for v in six])
q = im.quantize(palette=p, dither=Image.Dither.FLOYDSTEINBERG)
b = q.tobytes()
with open('rom/deck.mif', 'w') as f:
    f.write('WIDTH=8;\nDEPTH=%d;\nADDRESS_RADIX=HEX;\nDATA_RADIX=HEX;\nCONTENT BEGIN\n' % len(b))
    for i in range(0, len(b), 32):
        f.write('%05x : %s;\n' % (i, b[i:i + 32].hex(' ')))
    f.write('END;\n')
open('rom/deck_pal.hex', 'w').write(''.join('%05x\n' % (six[i * 3] << 12 | six[i * 3 + 1] << 6 | six[i * 3 + 2]) for i in range(256)))
if len(sys.argv) > 2:
    q.convert('RGB').save(sys.argv[2])
print(left, top, len(set(q.tobytes())), 'colors')
