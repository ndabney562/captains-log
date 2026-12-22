#!/usr/bin/env python3
"""title_art.py: turns the pictures title_art.gd took into the small ones the web page shows while the game downloads."""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAKEN = os.path.expanduser("~/Library/Application Support/Godot/app_userdata/Captain's Log")
OUT = os.path.join(ROOT, "tools/title_page")


def words(lines: list[str], width: int) -> Image.Image:
    """The game's name, placed like the title screen places it: 52 high, 18 apart, 218 wide."""
    k = width / 218
    font = ImageFont.truetype(os.path.join(ROOT, "assets/fonts/Anton-Regular.ttf"), 400)
    out = Image.new("RGBA", (width, round(122 * k)), (255, 255, 255, 0))
    for i, line in enumerate(lines):
        x0, y0, x1, y1 = font.getbbox(line)
        big = Image.new("L", (x1 - x0, y1 - y0))
        ImageDraw.Draw(big).text((-x0, -y0), line, font=font, fill=255)
        small = big.resize((round(big.width * 52 * k / big.height), round(52 * k)), Image.LANCZOS)
        white = Image.new("RGBA", small.size, (255, 255, 255, 255))
        white.putalpha(small)
        out.alpha_composite(white, ((width - small.width) // 2, round(70 * k) * i))
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    wide = Image.open(os.path.join(TAKEN, "title_wide.png")).convert("RGB")
    tall = Image.open(os.path.join(TAKEN, "title_tall.png")).convert("RGB")
    side = round(tall.height * 0.8)
    left = (tall.width - side) // 2
    wide.resize((1728, 720), Image.LANCZOS).save(os.path.join(OUT, "title-wide.webp"), quality=66, method=6)
    tall.crop((left, 0, left + side, tall.height)).save(os.path.join(OUT, "title-tall.webp"), quality=62, method=6)
    words(["CAPTAIN'S", "LOG"], 700).save(os.path.join(OUT, "title-name.webp"), quality=80, method=6)
    for name in ("title-wide.webp", "title-tall.webp", "title-name.webp"):
        print(name, os.path.getsize(os.path.join(OUT, name)))
