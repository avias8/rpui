#!/usr/bin/env python3
"""Bakes Inter into RPUI's glyph atlas, assets/inter.rpfont.

RPUI reads the atlas at startup (rpui::text::Fonts::load), so it isn't part of
any crate's source. Run from the repo root: python3 tools/bake_font.py

Format, little-endian:
  "RPUIFNT1", u16 face count, then for each face:
    u16 pixel size, u8 weight (0 regular, 1 medium, 2 semibold, 3 bold),
    u16 ascent, u16 descent, u16 glyph count, then for each glyph:
      u32 code point, u16 advance (quarter pixels), i16 left, i16 top,
      u16 width, u16 height, then width * height coverage bytes (0..255).
"""
import struct
from PIL import Image, ImageDraw, ImageFont

FONTS = "/usr/share/fonts/opentype/inter/"
FACES = [  # (file, pixel size, weight)
    ("Inter-Regular.otf", 12, 0),
    ("Inter-Regular.otf", 14, 0),
    ("Inter-Medium.otf", 14, 1),
    ("Inter-SemiBold.otf", 14, 2),
    ("Inter-SemiBold.otf", 18, 2),
    ("Inter-Bold.otf", 28, 3),
]
CODES = list(range(32, 127)) + [0x2713, 0x2022, 0x2192, 0xd7]  # check, bullet, arrow, times

out = bytearray(b"RPUIFNT1") + struct.pack("<H", len(FACES))
for file, size, weight in FACES:
    font = ImageFont.truetype(FONTS + file, size)
    ascent, descent = font.getmetrics()
    out += struct.pack("<HBHHH", size, weight, ascent, descent, len(CODES))
    for code in CODES:
        ch = chr(code)
        advance = round(font.getlength(ch) * 4)
        box = font.getbbox(ch)
        if box[2] <= box[0] or box[3] <= box[1]:
            out += struct.pack("<IHhhHH", code, advance, 0, 0, 0, 0)
            continue
        w, h = box[2] - box[0], box[3] - box[1]
        img = Image.new("L", (w, h), 0)
        ImageDraw.Draw(img).text((-box[0], -box[1]), ch, font=font, fill=255)
        out += struct.pack("<IHhhHH", code, advance, box[0], box[1], w, h) + img.tobytes()
open("assets/inter.rpfont", "wb").write(out)
print(f"wrote assets/inter.rpfont ({len(out)} bytes)")
