"""Thumbnails of the greeting cards, one per entry of kGreetings, in order.

The cards screen shows these instead of drawing every card on each frame. Run
again whenever a design, a title or a wish changes.

Usage: python3 tools/cards/build.py   (needs flutter and Pillow)
"""
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/cards"


def main() -> None:
    with tempfile.TemporaryDirectory() as shots:
        subprocess.run(
            [shutil.which("flutter") or "flutter", "test", "tools/cards/render_test.dart"],
            cwd=ROOT, env=os.environ | {"SHOT_DIR": shots}, check=True)
        OUT.mkdir(parents=True, exist_ok=True)
        for old in OUT.glob("*.webp"):
            old.unlink()
        for png in sorted(Path(shots).glob("*.png")):
            Image.open(png).convert("RGB").save(OUT / f"{png.stem}.webp", quality=86, method=6)
    total = sum(f.stat().st_size for f in OUT.glob("*.webp"))
    print(f"{len(list(OUT.glob('*.webp')))} thumbnails, {total // 1024} KB")


if __name__ == "__main__":
    main()
