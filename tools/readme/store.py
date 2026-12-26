#!/usr/bin/env python3
"""Make the pictures Google Play asks for, in build/store/.

The screens are the same as the README's (screens_test.dart, sample data), at
1080x1920.

Usage: python3 tools/readme/store.py   (needs flutter, google-chrome and Pillow)
"""
import pathlib
import sys
import tempfile

from PIL import Image

from build import ROOT, SCREENS, phone, render, shoot, wordmark

sys.path.insert(0, str(ROOT / "tools/icon"))
import build_icon as icon  # noqa: E402

OUT = ROOT / "build/store"


def store_icon(out: pathlib.Path) -> None:
    """A full square: Play rounds the corners itself."""
    logo = icon.paths("wanas-mark.svg")
    left, top, right, bottom = icon.bounds(logo["mark"])
    centre = ((left + right) / 2, (top + bottom) / 2)
    reach = max(icon.math.dist(centre, p) for sub in icon.subpaths(logo["mark"]) for p in sub)
    half = reach / 0.72
    square = (centre[0] - half, centre[1] - half, centre[0] + half, centre[1] + half)
    icon.raster([(logo["mark"], icon.CREAM), (logo["drop"], icon.AMBER)],
                square, (512, 512), icon.NAVY).save(out)


def feature(shots: pathlib.Path) -> str:
    phones = "".join(
        f'<div style="position:absolute;left:{x}px;top:{y}px;transform:rotate({turn}deg);z-index:{z}">'
        f"{phone(name, width, shots)}</div>"
        for name, width, x, y, turn, z in (
            ("prayer", 208, 238, 96, 6, 1),
            ("home", 228, 62, 56, -3, 2),
        ))
    return f"""
<div dir="rtl" style="position:relative;width:1024px;height:500px;overflow:hidden;color:#F5F2E9;
  background:radial-gradient(640px 420px at 24% 18%, #2a3d74 0%, #14213f 55%, #0c1429 100%)">
  <div style="position:absolute;right:64px;top:112px;width:420px">
    {wordmark(330)}
    <div style="font-size:18px;letter-spacing:5px;color:#E3A468;margin-top:18px;text-align:right"
      dir="ltr">WANAS ALMUSLIM</div>
    <div style="font-size:30px;line-height:1.7;margin-top:18px">رفيقك اليومي للقرآن والأذكار والصلاة</div>
  </div>
  <div dir="ltr" style="position:absolute;left:0;top:0;width:520px;height:500px">{phones}</div>
</div>"""


def main() -> None:
    raw = OUT / "raw"
    render(raw, 640)
    (OUT / "screenshots").mkdir(parents=True, exist_ok=True)
    for number, name in enumerate(SCREENS, 1):
        out = OUT / "screenshots" / f"{number}-{name}.png"
        Image.open(raw / f"{name}.png").convert("RGB").save(out)
    store_icon(OUT / "icon-512.png")
    with tempfile.TemporaryDirectory() as folder:
        shoot(feature(raw), 1024, 500, OUT / "feature-graphic.png", pathlib.Path(folder))


if __name__ == "__main__":
    main()
