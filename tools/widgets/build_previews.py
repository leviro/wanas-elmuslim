#!/usr/bin/env python3
"""Draws the pictures the launcher shows in its widget list.

Some launchers ignore `previewLayout` and fall back to the app icon. The
pictures use a sample city and sample times.

Needs Pillow with raqm (Arabic shaping) and a Flutter SDK for the icon font.
    python3 tools/widgets/build_previews.py /path/to/flutter
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "android/app/src/main/res/drawable-nodpi"
DP = 3
SKY = ((0x9C, 0xC9, 0xEA), (0xF6, 0xD0, 0x8A), (0xEF, 0xA9, 0x57))
INK = (0x0E, 0x1D, 0x3A)
HIGHLIGHT = (0x6E, 0x2C, 0x0B)
NAVY = (0x12, 0x22, 0x40)
BUTTON = (0x1D, 0x35, 0x5B)
CREAM = (0xF5, 0xF2, 0xEA)
AMBER = (0xE3, 0xA4, 0x68)


def font(size, weight="Regular"):
    path = ROOT / f"assets/fonts/IBMPlexSansArabic-{weight}.ttf"
    return ImageFont.truetype(str(path), size * DP)


def text(draw, xy, value, size, fill, anchor="mm", weight="Regular"):
    draw.text(
        (xy[0] * DP, xy[1] * DP),
        value,
        font=font(size, weight),
        fill=fill,
        anchor=anchor,
        direction="rtl",
        language="ar",
    )


def rounded(image, radius=22):
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, image.width, image.height), radius * DP, fill=255
    )
    image.putalpha(mask)
    return image


def sky(width, height):
    image = Image.new("RGBA", (width * DP, height * DP))
    draw = ImageDraw.Draw(image)
    top, middle, bottom = SKY
    for y in range(image.height):
        t = y / (image.height - 1) * 2
        a, b, f = (top, middle, t) if t < 1 else (middle, bottom, t - 1)
        draw.line(
            [(0, y), (image.width, y)],
            fill=tuple(round(a[i] + (b[i] - a[i]) * f) for i in range(3)),
        )
    return rounded(image)


def prayer():
    image = sky(250, 110)
    draw = ImageDraw.Draw(image)
    text(draw, (238, 16), "القاهرة", 11, INK, "rm")
    text(draw, (12, 16), "السبت ١٧ رجب", 11, INK, "lm")
    text(draw, (238, 48), "العصر", 20, INK, "rm", "Bold")
    text(draw, (178, 49), "٢:٣٩ م", 15, HIGHLIGHT, "rm", "Medium")
    text(draw, (12, 49), "بعد ١:١٢:٠٠", 12, INK, "lm")
    names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
    times = ["٥:١٦", "١١:٥٥", "٢:٣٩", "٤:٥٧", "٦:٢١"]
    for i, (name, time) in enumerate(zip(names, times)):
        x = 250 - 12 - 22.6 - i * 45.2
        colour = HIGHLIGHT if i == 2 else INK
        text(draw, (x, 79), name, 11, colour)
        text(draw, (x, 96), time, 12, colour, weight="Bold")
    image.save(OUT / "widget_preview_prayer.png", optimize=True)


def next_prayer():
    image = sky(110, 110)
    draw = ImageDraw.Draw(image)
    text(draw, (55, 16), "القاهرة", 11, INK)
    text(draw, (55, 43), "العصر", 22, INK, weight="Bold")
    text(draw, (55, 70), "٢:٣٩ م", 16, HIGHLIGHT, weight="Medium")
    text(draw, (55, 93), "بعد ١:١٢:٠٠", 11, INK)
    image.save(OUT / "widget_preview_next.png", optimize=True)


def tasks():
    image = rounded(Image.new("RGBA", (250 * DP, 180 * DP), NAVY))
    draw = ImageDraw.Draw(image)
    text(draw, (238, 18), "مهام اليوم", 14, CREAM, "rm", "Bold")
    text(draw, (12, 18), "٢ من ٨", 12, AMBER, "lm")
    draw.rounded_rectangle((12 * DP, 32 * DP, 238 * DP, 36 * DP), 2 * DP, fill=BUTTON)
    draw.rounded_rectangle((182 * DP, 32 * DP, 238 * DP, 36 * DP), 2 * DP, fill=AMBER)
    rows = ["أذكار بعد العصر", "أذكار المساء", "ورد القرآن: صفحتين",
            "السبحة: ١٠٠", "أذكار النوم"]
    for i, label in enumerate(rows):
        y = 54 + i * 27
        draw.ellipse(
            (219 * DP, (y - 8) * DP, 235 * DP, (y + 8) * DP),
            outline=(0x9F, 0xB0, 0xC4), width=2 * DP,
        )
        text(draw, (211, y), label, 13, CREAM, "rm")
    image.save(OUT / "widget_preview_tasks.png", optimize=True)


def links(flutter):
    icons = ImageFont.truetype(
        str(flutter / "bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf"),
        22 * DP,
    )
    image = rounded(Image.new("RGBA", (250 * DP, 58 * DP), NAVY))
    draw = ImageDraw.Draw(image)
    # menu_book, auto_awesome, touch_app, schedule: right to left.
    entries = [
        ("\ue3dd", "القرآن"),
        ("\ue0b7", "الأذكار"),
        ("\ue670", "السبحة"),
        ("\ue556", "المواقيت"),
    ]
    for i, (glyph, label) in enumerate(entries):
        right = 250 - 8 - i * 58.5
        draw.rounded_rectangle(
            ((right - 54.5) * DP, 8 * DP, right * DP, 50 * DP), 14 * DP, fill=BUTTON
        )
        draw.text(
            ((right - 27.25) * DP, 22 * DP), glyph, font=icons, fill=AMBER, anchor="mm"
        )
        text(draw, (right - 27.25, 40), label, 10, CREAM)
    image.save(OUT / "widget_preview_links.png", optimize=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    prayer()
    next_prayer()
    tasks()
    links(Path(sys.argv[1]))
