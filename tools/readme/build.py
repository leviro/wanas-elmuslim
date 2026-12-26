#!/usr/bin/env python3
"""Make the pictures of the README.

The screens are rendered by the app's own widgets with sample data
(screens_test.dart), then framed and set beside the name and icon by a headless
Chrome. Nothing comes from a real phone.

Usage: python3 tools/readme/build.py   (needs flutter, google-chrome and Pillow)
"""
import os
import pathlib
import re
import shutil
import subprocess
import tempfile

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHOTS = ROOT / "build/readme"
OUT = ROOT / "docs/images"
SCREENS = ("home", "mushaf", "tajweed", "adhkar", "follow-up", "prayer")

STYLE = """
<style>
@font-face { font-family: ui; src: url(FONTS/IBMPlexSansArabic-Regular.ttf); }
@font-face { font-family: ui; font-weight: 600; src: url(FONTS/IBMPlexSansArabic-SemiBold.ttf); }
html { overflow: hidden; }
html, body { margin: 0; padding: 0; background: transparent; }
body { font-family: ui; }
.phone { box-sizing: border-box; background: #0b1020; border: 2px solid #3a4568;
  border-radius: 46px; padding: 9px; box-shadow: 0 18px 40px rgba(5, 9, 22, .38); }
.phone img { display: block; width: 100%; border-radius: 37px; }
</style>
"""


def phone(name: str, width: int, shots: pathlib.Path = SHOTS) -> str:
    return (f'<div class="phone" style="width:{width}px">'
            f'<img src="{(shots / f"{name}.png").as_uri()}"></div>')


def wordmark(width: int) -> str:
    """The name's lettering, in cream."""
    mark = (ROOT / "tools/icon/wanas-wordmark.svg").read_text()
    word = re.sub(r'fill="#[0-9A-Fa-f]{6}"', 'fill="#F5F2E9"', mark, count=1)
    return word.replace("<svg ", f'<svg style="width:{width}px;display:block" ', 1)


def render(shots: pathlib.Path, height: int) -> None:
    """The app's screens as PNGs in [shots], 1080 wide and 3 x [height] tall."""
    subprocess.run([shutil.which("flutter") or "flutter", "test", "tools/readme/screens_test.dart"],
                   cwd=ROOT, check=True,
                   env={**os.environ, "SHOT_DIR": str(shots), "SHOT_HEIGHT": str(height)})


def hero() -> str:
    chips = "".join(
        f'<span style="border:1px solid rgba(245,242,233,.3);border-radius:99px;'
        f'padding:7px 20px;font-size:21px">{c}</span>'
        for c in ("بدون إنترنت", "بدون إعلانات", "بدون حساب", "مفتوح المصدر"))
    fan = "".join(
        f'<div style="position:absolute;left:{x}px;top:{y}px;transform:rotate({turn}deg);z-index:{z}">'
        f"{phone(name, width)}</div>"
        for name, width, x, y, turn, z in (
            ("mushaf", 262, 46, 150, -7, 1),
            ("prayer", 262, 478, 150, 7, 1),
            ("home", 300, 242, 62, 0, 2),
        ))
    return f"""
<div dir="rtl" style="position:relative;width:1600px;height:760px;overflow:hidden;border-radius:36px;
  color:#F5F2E9;background:radial-gradient(900px 620px at 24% 18%, #2a3d74 0%, #14213f 55%, #0c1429 100%)">
  <div style="position:absolute;right:96px;top:118px;width:640px">
    <img src="{(OUT / "icon.png").as_uri()}" style="width:132px;display:block;
      border-radius:30px;box-shadow:0 0 0 1px rgba(245,242,233,.18)">
    <div style="margin-top:40px">{wordmark(470)}</div>
    <div style="font-size:24px;letter-spacing:6px;color:#E3A468;margin-top:22px;text-align:right"
      dir="ltr">WANAS ALMUSLIM</div>
    <div style="font-size:33px;line-height:1.7;margin-top:20px">رفيقك اليومي للقرآن والأذكار والصلاة</div>
    <div style="display:flex;gap:12px;margin-top:32px;flex-wrap:wrap">{chips}</div>
  </div>
  <div dir="ltr" style="position:absolute;left:0;top:0;width:800px;height:760px">{fan}</div>
</div>"""


def shoot(body: str, width: int, height: int, out: pathlib.Path, scratch: pathlib.Path) -> None:
    fonts = (ROOT / "assets/fonts").as_uri()
    page = scratch / "page.html"
    page.write_text(f'<!doctype html><meta charset="utf-8">{STYLE.replace("FONTS", fonts)}{body}')
    png = scratch / "shot.png"
    # The window is taller than the picture: headless Chrome can keep part of
    # it for itself. The extra is cut off.
    subprocess.run(
        [os.environ.get("CHROME", "google-chrome"), "--headless=new", "--disable-gpu",
         "--hide-scrollbars", "--force-device-scale-factor=1",
         "--allow-file-access-from-files", "--default-background-color=00000000",
         f"--user-data-dir={scratch / 'profile'}", f"--window-size={width},{height + 200}",
         f"--screenshot={png}", page.as_uri()],
        check=True, capture_output=True)
    picture = Image.open(png).crop((0, 0, width, height))
    if out.suffix == ".webp":
        picture.save(out, "WEBP", quality=90, method=6)
    else:
        # Google Play refuses transparency here.
        picture.convert("RGB").save(out, "PNG")
    print(f"{out.relative_to(ROOT)}: {out.stat().st_size // 1024} KB")


def main() -> None:
    render(SHOTS, 780)
    with tempfile.TemporaryDirectory() as folder:
        scratch = pathlib.Path(folder)
        shoot(hero(), 1600, 760, OUT / "hero.webp", scratch)
        for name in SCREENS:
            # Room around the phone for its shadow.
            shoot(f'<div style="padding:22px 30px 46px">{phone(name, 440)}</div>',
                  500, 1016, OUT / f"{name}.webp", scratch)


if __name__ == "__main__":
    main()
