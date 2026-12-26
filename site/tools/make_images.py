#!/usr/bin/env python3
"""Make the site's pictures from the repository's logo and app screenshots.

Writes assets/img/ and the icons. The results are committed, so the site build
needs neither Chrome nor Pillow. Run again when the logo or a screenshot changes.

The screens are the app's own widgets with sample data, rendered and framed
like the README's. The widget pictures are the ones Android shows in its picker.

Usage: python3 site/tools/make_images.py   (needs google-chrome and Pillow)
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

SITE = pathlib.Path(__file__).resolve().parents[1]
ROOT = SITE.parent
sys.path.insert(0, str(ROOT / "tools/readme"))
import build as readme  # noqa: E402

IMG = SITE / "assets/img"
ICONS = SITE / "assets/icons"
SCREENS = ("home", "prayer", "follow-up", "adhkar", "mushaf", "tajweed", "tasbih", "calendar")
WIDGETS = ("prayer", "next", "tasks", "links")
SHOTS = ROOT / "build/site-shots"
CREAM = "#F5F2EA"


def shoot(body: str, width: int, height: int, scratch: pathlib.Path,
          transparent: bool = False) -> Image.Image:
    page = scratch / "page.html"
    fonts = (ROOT / "assets/fonts").as_uri()
    style = (
        "<style>"
        f"@font-face{{font-family:ui;src:url({fonts}/IBMPlexSansArabic-Regular.ttf)}}"
        f"@font-face{{font-family:ui;font-weight:600;src:url({fonts}/IBMPlexSansArabic-SemiBold.ttf)}}"
        "html,body{margin:0;padding:0;overflow:hidden;font-family:ui}"
        "</style>"
    )
    page.write_text(f'<!doctype html><meta charset="utf-8">{style}{body}', encoding="utf-8")
    png = scratch / "shot.png"
    # Headless Chrome can keep part of the window for itself, so the window is
    # taller than the picture and the extra is cut off.
    command = [
        os.environ.get("CHROME", "google-chrome"), "--headless=new", "--disable-gpu",
        "--hide-scrollbars", "--force-device-scale-factor=1", "--allow-file-access-from-files",
        f"--user-data-dir={scratch / 'profile'}", f"--window-size={width},{height + 200}",
        f"--screenshot={png}", page.as_uri(),
    ]
    if transparent:
        command.insert(1, "--default-background-color=00000000")
    subprocess.run(command, check=True, capture_output=True)
    return Image.open(png).crop((0, 0, width, height))


def recolour(svg: str, colour: str) -> str:
    return re.sub(r'fill="#[0-9A-Fa-f]{6}"', f'fill="{colour}"', svg, count=1)


def og(language: str, scratch: pathlib.Path) -> None:
    arabic = language == "ar"
    word = recolour((ROOT / "tools/icon/wanas-wordmark.svg").read_text(), CREAM)
    word = word.replace("<svg ", '<svg style="width:430px;display:block" ', 1)
    mark = (IMG / "mark.svg").as_uri()
    title = "رفيقك اليومي للقرآن والأذكار والصلاة" if arabic else \
        "A daily companion for the Quran, adhkar and prayer"
    note = "بدون إنترنت · بدون إعلانات · بدون حساب" if arabic else \
        "Offline · No ads · No account"
    side, other = ("right", "left") if arabic else ("left", "right")
    phones = "".join(
        f'<img src="{(IMG / f"{name}.webp").as_uri()}" style="position:absolute;{other}:{x}px;'
        f'top:{y}px;width:{w}px;transform:rotate({turn}deg)">'
        for name, x, y, w, turn in (("prayer", 40, 96, 270, -6 if arabic else 6),
                                    ("home", 228, 46, 300, 0)))
    body = f"""
<div dir="{'rtl' if arabic else 'ltr'}" style="position:relative;width:1200px;height:630px;overflow:hidden;
  color:{CREAM};background:radial-gradient(800px 560px at 30% 10%, #2a3d74 0%, #14213f 55%, #0c1429 100%)">
  <div style="position:absolute;{side}:72px;top:88px;width:540px">
    <img src="{mark}" style="width:104px;display:block;border-radius:24px;box-shadow:0 0 0 1px rgba(245,242,234,.2)">
    <div style="margin-top:34px">{word}</div>
    <div dir="ltr" style="font-size:22px;letter-spacing:5px;color:#E3A468;margin-top:18px;text-align:{side}">WANAS ALMUSLIM</div>
    <div style="font-size:30px;line-height:1.6;margin-top:18px">{title}</div>
    <div style="font-size:22px;margin-top:20px;color:#B6C3D4">{note}</div>
  </div>
  {phones}
</div>"""
    shoot(body, 1200, 630, scratch).convert("RGB").save(IMG / f"og-{language}.png", optimize=True)


def main() -> None:
    IMG.mkdir(parents=True, exist_ok=True)
    ICONS.mkdir(parents=True, exist_ok=True)
    readme.render(SHOTS, 780)
    for name in WIDGETS:
        source = ROOT / f"android/app/src/main/res/drawable-nodpi/widget_preview_{name}.png"
        Image.open(source).save(IMG / f"widget-{name}.webp", "WEBP", quality=90, method=6)
    fonts = SITE / "assets/fonts"
    fonts.mkdir(exist_ok=True)
    for name in ("IBMPlexSansArabic-Bold.ttf", "OFL-IBMPlexSansArabic.txt"):
        shutil.copyfile(ROOT / "assets/fonts" / name, fonts / name)

    mark = (ROOT / "tools/icon/wanas-mark.svg").read_text()
    (IMG / "mark.svg").write_text(mark, encoding="utf-8")

    rounded = mark.replace('fill="#122240"/>', 'fill="#122240" rx="250"/>', 1)
    (ICONS / "favicon.svg").write_text(rounded, encoding="utf-8")

    with tempfile.TemporaryDirectory() as folder:
        scratch = pathlib.Path(folder)
        for name in SCREENS:
            readme.shoot(f'<div style="padding:22px 30px 46px">{readme.phone(name, 440, SHOTS)}</div>',
                         500, 1016, IMG / f"{name}.webp", scratch)
        square = shoot(f'<img src="{(IMG / "mark.svg").as_uri()}" style="display:block;width:512px">',
                       512, 512, scratch).convert("RGB")
        square.resize((180, 180), Image.LANCZOS).save(ICONS / "apple-touch-icon.png", optimize=True)
        square.save(ICONS / "icon-512.png", optimize=True)
        square.save(ICONS / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])
        for language in ("ar", "en"):
            og(language, scratch)

    for path in sorted([*IMG.iterdir(), *ICONS.iterdir()]):
        print(f"{path.relative_to(SITE)}: {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
