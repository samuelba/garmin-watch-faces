#!/usr/bin/env python3
"""Generate BMFont (.fnt + .png) bitmap fonts for the Round watch face.

Usage: python3 -I tools/gen_fonts.py [--cache DIR] [--nerd-font PATH]

Text fonts come from Barlow Condensed (SIL OFL, downloaded on demand).
Icons come from a Nerd Font (Material Design Icons, Apache 2.0).
"""

import argparse
import math
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "resources" / "fonts"
BARLOW_URL = "https://github.com/google/fonts/raw/main/ofl/barlowcondensed/BarlowCondensed-{}.ttf"
DEFAULT_NERD = Path.home() / ".local/share/fonts/FiraCodeNerdFontPropo-Regular.ttf"

DIGITS = "0123456789"
TEXT_CHARS = (
    "".join(chr(c) for c in range(32, 127))
    + "°ÄÖÜäöüÉÈÀéèàçñ"
)

# Icon font: ASCII key -> Material Design Icons codepoint (see module Icons in source/data/Fields.mc).
ICONS = {
    "A": 0xF0DFA,  # steps (shoe print)
    "B": 0xF02D1,  # heart
    "D": 0xF0361,  # notifications (message)
    "E": 0xF00AF,  # bluetooth
    "F": 0xF00B2,  # bluetooth off
    "G": 0xF0020,  # alarm
    "H": 0xF059C,  # sunrise
    "I": 0xF059B,  # sunset
    "J": 0xF0238,  # calories (fire)
    "K": 0xF04CD,  # floors (stairs)
    "L": 0xF070E,  # active minutes (run)
    "M": 0xF140B,  # body battery (lightning bolt)
    "N": 0xF029A,  # stress (gauge)
    "O": 0xF02F5,  # altitude (mountain)
    "P": 0xF05D7,  # pressure (altimeter)
    "Q": 0xF08F0,  # distance
    "R": 0xF00ED,  # calendar
    "S": 0xF054A,  # rain probability (umbrella)
    "T": 0xF050F,  # thermometer
    "U": 0xF051B,  # seconds (timer)
    "a": 0xF0599,  # sunny
    "b": 0xF0594,  # clear night
    "c": 0xF0595,  # partly cloudy
    "d": 0xF0F31,  # partly cloudy night
    "e": 0xF0590,  # cloudy
    "f": 0xF0591,  # fog
    "g": 0xF0597,  # rain
    "h": 0xF0596,  # heavy rain
    "i": 0xF0598,  # snow
    "j": 0xF067F,  # sleet
    "k": 0xF0593,  # thunder
    "l": 0xF067E,  # thunder rain
    "m": 0xF0592,  # hail
    "n": 0xF059D,  # wind
}

# Wind direction: "0".."7" is the arrow pointing N, NE, ... NW (rotated F0390 navigation).
ARROW = 0xF0390
ARROW_KEYS = "01234567"

# Battery lying on its side: "o".."y" is empty, 10 %, ... 90 %, full.
BATTERY_LEVELS = [0xF008E, 0xF007A, 0xF007B, 0xF007C, 0xF007D, 0xF007E, 0xF007F, 0xF0080, 0xF0081, 0xF0082, 0xF0079]
BATTERY_KEYS = "opqrstuvwxy"


def fetch_barlow(cache: Path, weight: str) -> Path:
    cache.mkdir(parents=True, exist_ok=True)
    path = cache / f"BarlowCondensed-{weight}.ttf"
    if not path.exists():
        urllib.request.urlretrieve(BARLOW_URL.format(weight), path)
    return path


class Glyph:
    def __init__(self, char: str, image: Image.Image, xoffset: int, yoffset: int, xadvance: int):
        self.char = char
        self.image = image
        self.xoffset = xoffset
        self.yoffset = yoffset
        self.xadvance = xadvance


def render_text_glyphs(
    font_path: Path, cap_px: int, chars: str, outline: int = 0, tabular: bool = False
) -> tuple[list[Glyph], int]:
    """Render glyphs so that the digit height equals cap_px; the line box is the digit height."""
    probe = ImageFont.truetype(str(font_path), 100)
    _, t, _, b = probe.getbbox("0")
    font = ImageFont.truetype(str(font_path), round(100 * cap_px / (b - t)))
    _, cap_top, _, cap_bottom = font.getbbox("0", stroke_width=outline)
    glyphs = []
    for ch in chars:
        l, t, r, b = font.getbbox(ch, stroke_width=outline)
        advance = math.ceil(font.getlength(ch)) + 2 * outline
        if r <= l or b <= t:
            glyphs.append(Glyph(ch, Image.new("L", (1, 1), 0), 0, 0, advance))
            continue
        img = Image.new("L", (r - l, b - t), 0)
        draw = ImageDraw.Draw(img)
        if outline:
            draw.text((-l, -t), ch, font=font, fill=0, stroke_width=outline, stroke_fill=255)
        else:
            draw.text((-l, -t), ch, font=font, fill=255)
        glyphs.append(Glyph(ch, img, l, t - cap_top, advance))
    if tabular:
        tabulate(glyphs)
    cap = cap_bottom - cap_top
    # Symmetric padding keeps VCENTER on the digits while giving room to overshooting glyphs.
    pad = max([0] + [-g.yoffset for g in glyphs] + [g.yoffset + g.image.height - cap for g in glyphs if ch_is_upper_or_symbol(g.char)])
    for g in glyphs:
        g.yoffset += pad
    return glyphs, cap + 2 * pad


def tabulate(glyphs: list[Glyph]) -> None:
    """Give every glyph the widest advance and center it in that cell, like tabular figures."""
    cell = max(g.xadvance for g in glyphs)
    for g in glyphs:
        g.xoffset += (cell - g.xadvance) // 2
        g.xadvance = cell


def ch_is_upper_or_symbol(ch: str) -> bool:
    return not ch.islower() and ch not in ",;_()[]{}|@$Qj"


def render_rotated(font_path: Path, key: str, cp: int, degrees: float, height_px: int, scale: float, oversample: int = 4) -> Glyph:
    """Rotate clockwise at high resolution in a fixed square, so rotated variants keep the same size and centre."""
    size = height_px * oversample
    font = ImageFont.truetype(str(font_path), round(size * scale))
    base = Image.new("L", (size, size), 0)
    ImageDraw.Draw(base).text((size / 2, size / 2), chr(cp), font=font, fill=255, anchor="mm")
    img = base.rotate(-degrees, resample=Image.BICUBIC).resize((height_px, height_px), Image.LANCZOS)
    l, _, r, _ = img.getbbox()
    return Glyph(key, img.crop((l, 0, r, height_px)), 0, 0, r - l + 1)


def render_arrow_glyphs(font_path: Path, height_px: int) -> list[Glyph]:
    return [render_rotated(font_path, key, ARROW, 45 * i, height_px, 0.8) for i, key in enumerate(ARROW_KEYS)]


def render_battery_glyphs(font_path: Path, height_px: int) -> list[Glyph]:
    return [render_rotated(font_path, key, cp, 90, height_px, 1.0) for key, cp in zip(BATTERY_KEYS, BATTERY_LEVELS)]


def render_icon_glyphs(font_path: Path, height_px: int) -> tuple[list[Glyph], int]:
    font = ImageFont.truetype(str(font_path), round(height_px * 1.05))
    glyphs = render_arrow_glyphs(font_path, height_px) + render_battery_glyphs(font_path, height_px)
    for key, cp in ICONS.items():
        ch = chr(cp)
        l, t, r, b = font.getbbox(ch)
        img = Image.new("L", (r - l, b - t), 0)
        ImageDraw.Draw(img).text((-l, -t), ch, font=font, fill=255)
        w, h = img.size
        if h > height_px:
            img = img.resize((max(1, round(w * height_px / h)), height_px), Image.LANCZOS)
            w, h = img.size
        glyphs.append(Glyph(key, img, 0, (height_px - h) // 2, w + 1))
    return glyphs, height_px


def pack(glyphs: list[Glyph], page_width: int) -> tuple[Image.Image, list[tuple[int, int]]]:
    x = y = row_h = 0
    positions = []
    for g in glyphs:
        w, h = g.image.size
        if x + w > page_width:
            x, y, row_h = 0, y + row_h + 1, 0
        positions.append((x, y))
        x += w + 1
        row_h = max(row_h, h)
    page = Image.new("L", (page_width, y + row_h + 1), 0)
    for g, pos in zip(glyphs, positions):
        page.paste(g.image, pos)
    return page, positions


def write_font(name: str, face: str, glyphs: list[Glyph], line_height: int, page_width: int = 256) -> None:
    page, positions = pack(glyphs, page_width)
    png = f"{name}_0.png"
    page.save(OUT / png)
    lines = [
        f'info face="{face}" size={line_height} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
        f"smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0",
        f"common lineHeight={line_height} base={line_height} scaleW={page.width} scaleH={page.height} "
        f"pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{png}"',
        f"chars count={len(glyphs)}",
    ]
    for g, (x, y) in zip(glyphs, positions):
        w, h = g.image.size
        lines.append(
            f"char id={ord(g.char):<5} x={x:<5} y={y:<5} width={w:<5} height={h:<5} "
            f"xoffset={g.xoffset:<5} yoffset={g.yoffset:<5} xadvance={g.xadvance:<5} page=0  chnl=15"
        )
    (OUT / f"{name}.fnt").write_text("\n".join(lines) + "\n")
    print(f"{name}: {len(glyphs)} glyphs, line {line_height}px, page {page.width}x{page.height}")


def write_launcher_icon(bold: Path, size: int = 40) -> None:
    img = Image.new("RGB", (size, size), (0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.ellipse((0, 0, size - 1, size - 1), outline=(0, 85, 170), width=2)
    font = ImageFont.truetype(str(bold), round(size * 0.42))
    draw.text((size / 2, size * 0.31), "12", font=font, fill=(255, 255, 255), anchor="mm")
    draw.text((size / 2, size * 0.69), "52", font=font, fill=(0, 170, 255), anchor="mm")
    path = ROOT / "resources" / "drawables" / "launcher_icon.png"
    img.save(path)
    print(f"launcher icon: {size}x{size}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache", type=Path, default=Path.home() / ".cache/round-watchface-fonts")
    parser.add_argument("--nerd-font", type=Path, default=DEFAULT_NERD)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)

    bold = fetch_barlow(args.cache, "SemiBold")
    medium = fetch_barlow(args.cache, "Medium")
    time_cap = 60

    write_font("time_solid", "Barlow Condensed SemiBold", *render_text_glyphs(bold, time_cap, DIGITS, tabular=True))
    write_font("time_outline", "Barlow Condensed Medium Outline", *render_text_glyphs(medium, time_cap, DIGITS, outline=2, tabular=True))
    write_font("value", "Barlow Condensed SemiBold", *render_text_glyphs(bold, 19, TEXT_CHARS))
    write_font("icons", "Material Design Icons", *render_icon_glyphs(args.nerd_font, 22))
    write_launcher_icon(bold)


if __name__ == "__main__":
    main()
