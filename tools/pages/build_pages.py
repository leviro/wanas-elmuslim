#!/usr/bin/env python3
"""Render the King Fahd Complex page plates for a local app build.

Source: the official "مصحف المدينة النبوية لأعمال الطباعة" vector files, whose
usage rights allow free use in software
(https://qurancomplex.gov.sa/mushaf-printing). The zip is not committed.

Output: 001.webp .. 604.webp and index.json with the position of every ayah
medallion in reading order, written to dist/pages-1441/ and copied into
assets/pages/official/ for the app build. Every medallion is checked against
the committed line layout: the same count per page and the same line.

Needs poppler (pdftocairo), Pillow and numpy.

Usage:
    python3 tools/pages/build_pages.py [--zip PATH] [--out DIR]
"""
import argparse
import gzip
import hashlib
import json
import shutil
import subprocess
import tempfile
import zipfile
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ZIP = ROOT / "content/sources/kfgqpc-1441-mushaf-hafs-ai.zip"
LAYOUT = ROOT / "content/sources/layout/madani-1441-lines.json.gz"
MANIFEST = ROOT / "content/manifests/quran-kfgqpc-1441-mushaf-hafs-ai.json"
MEMBER = "1441-mushaf-hafs-ai/{:03d}___Hafs39__DM.ai"
ASSETS = ROOT / "assets/pages/official"

WIDTH = 1080
# Crop boxes (left, top, right, bottom) measured on a 200 dpi render. Pages 3
# onward keep the inside of the frame, which is shifted on even pages. Pages 1
# and 2 keep their whole ornament.
ODD = (112, 188, 822, 1331)
EVEN = (241, 188, 951, 1331)
OPENING = (236, 344, 827, 1175)
ALPHA_STEPS = 7


def box_for(page: int):
    if page <= 2:
        return OPENING
    return ODD if page % 2 else EVEN


def render(plate: Path, page: int, workdir: Path) -> Image.Image:
    left, top, right, bottom = box_for(page)
    dpi = 200 * WIDTH / (right - left)
    out = workdir / f"{page:03d}"
    subprocess.run(
        ["pdftocairo", "-r", f"{dpi:.3f}", "-png", "-transp", "-singlefile",
         str(plate), str(out)], check=True)
    image = Image.open(out.with_suffix(".png")).convert("RGBA")
    scale = dpi / 200
    crop = image.crop((round(left * scale), round(top * scale),
                       round(left * scale) + WIDTH,
                       round(top * scale) + round((bottom - top) * scale)))
    out.with_suffix(".png").unlink()
    if page > 2:
        # The inner edge of the frame leaves a hairline on the first rows.
        crop.paste((0, 0, 0, 0), (0, 0, WIDTH, 2))
    return crop


def layers(image: Image.Image):
    """(ink alpha, ornament alpha) as 0..255 arrays; white counts as empty."""
    white = Image.new("RGBA", image.size, (255, 255, 255, 255))
    white.alpha_composite(image)
    rgb = np.asarray(white, dtype=np.float32)
    red, green = rgb[..., 0], rgb[..., 1]
    ornament_like = np.clip((green - red) / 35.0, 0, 1)
    # Ink is dark in red; on an ornament the background red is 197, not 255.
    background = 255.0 - 58.0 * ornament_like
    ink = np.clip((background - red) / background, 0, 1)

    def quantise(a):
        return (np.round(a * ALPHA_STEPS) * (255 / ALPHA_STEPS)).astype(np.uint8)

    return quantise(ink), quantise(ornament_like)


def compose(ink, ornament) -> Image.Image:
    """Black ink over pale green ornaments on a transparent background."""
    i, o = ink / 255.0, ornament / 255.0
    alpha = i + o * (1 - i)
    share = np.divide(o * (1 - i), alpha, out=np.zeros_like(alpha), where=alpha > 0)
    colour = np.array([197.0, 232.0, 197.0])
    rgb = (share[..., None] * colour).round().astype(np.uint8)
    return Image.fromarray(
        np.dstack([rgb, (alpha * 255).round().astype(np.uint8)]), "RGBA")


def medallions(ornament) -> list:
    """Centres (x, y) of the ayah medallions, in pixels."""
    step = 4
    mask = ornament[::step, ::step] > 127
    seen = np.zeros_like(mask)
    height, width = mask.shape
    found = []
    for y0, x0 in zip(*np.nonzero(mask)):
        if seen[y0, x0]:
            continue
        seen[y0, x0] = True
        stack, cells = [(y0, x0)], []
        while stack:
            y, x = stack.pop()
            cells.append((y, x))
            for ny in range(max(y - 1, 0), min(y + 2, height)):
                for nx in range(max(x - 1, 0), min(x + 2, width)):
                    if mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        ys, xs = zip(*cells)
        w, h = (max(xs) - min(xs) + 1) * step, (max(ys) - min(ys) + 1) * step
        # A medallion is a small, roughly upright oval. Frames, header bars and
        # star signs are larger or thinner.
        if 32 <= w <= 100 and 36 <= h <= 110 and len(cells) * step * step > 0.45 * w * h:
            found.append(((min(xs) + max(xs) + 1) * step / 2,
                          (min(ys) + max(ys) + 1) * step / 2))
    return found


def reading_order(points: list, line_height: float) -> list:
    """Top line first, right to left within a line."""
    rows = []
    for x, y in sorted(points, key=lambda p: p[1]):
        if rows and y - rows[-1][0] < line_height / 2:
            rows[-1][1].append((x, y))
        else:
            rows.append((y, [(x, y)]))
    return [p for _, row in rows for p in sorted(row, reverse=True)]


def build_page(job):
    page, zip_path, out_dir = job
    target = Path(out_dir) / f"{page:03d}.webp"
    # A finished page is kept, so an interrupted run resumes where it stopped.
    done = target.with_suffix(".json")
    if done.exists() and target.exists():
        entry = json.loads(done.read_text(encoding="utf-8"))
        if hashlib.sha256(target.read_bytes()).hexdigest() == entry["sha256"]:
            return entry
    with tempfile.TemporaryDirectory() as tmp:
        workdir = Path(tmp)
        plate = workdir / "plate.ai"
        with zipfile.ZipFile(zip_path) as archive:
            plate.write_bytes(archive.read(MEMBER.format(page)))
        image = render(plate, page, workdir)
    ink, ornament = layers(image)
    lines = 8 if page <= 2 else 15
    points = reading_order(medallions(ornament), image.height / lines)
    compose(ink, ornament).save(target, lossless=True, method=4)
    data = target.read_bytes()
    entry = {
        "page": page,
        "bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "width": image.width,
        "height": image.height,
        "marks": [[round(x / image.width, 4), round(y / image.height, 4)]
                  for x, y in points],
    }
    done.write_text(json.dumps(entry), encoding="utf-8")
    return entry


def ayah_end_lines() -> list:
    """Per page, the 0-based line of each ayah end in reading order."""
    layout = json.loads(gzip.decompress(LAYOUT.read_bytes()))
    return [[line for line, (kind, words) in enumerate(page) if kind == "ayah"
             for word in words if word[2] == "e"] for page in layout]


def differences(pages: list) -> list:
    """Pages whose medallions do not sit on the lines the layout gives."""
    wrong = []
    for entry, expected in zip(pages, ayah_end_lines()):
        found = len(entry["marks"])
        if found != len(expected):
            wrong.append((entry["page"], "count", found, len(expected)))
        # Pages 1 and 2 are set in a circle, so only their count is checked.
        elif entry["page"] > 2:
            lines = [int(y * 15) for _, y in entry["marks"]]
            if lines != expected:
                wrong.append((entry["page"], "lines", lines, expected))
    return wrong


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--zip", type=Path, default=ZIP)
    ap.add_argument("--out", type=Path, default=ROOT / "dist/pages-1441")
    args = ap.parse_args()
    pinned = json.loads(MANIFEST.read_text(encoding="utf-8"))["sha256"]
    digest = hashlib.sha256()
    with args.zip.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    if digest.hexdigest() != pinned:
        raise SystemExit("the zip does not match the pinned hash")
    args.out.mkdir(parents=True, exist_ok=True)

    with Pool() as pool:
        pages = pool.map(build_page,
                         [(n, args.zip, args.out) for n in range(1, 605)],
                         chunksize=4)

    wrong = differences(pages)
    index = {"version": 1, "source_sha256": pinned, "pages": pages}
    (args.out / "index.json").write_text(
        json.dumps(index, separators=(",", ":")), encoding="utf-8")
    total = sum(p["bytes"] for p in pages)
    print(f"{len(pages)} pages, {total / 1e6:.1f} MB -> {args.out}")
    if wrong:
        raise SystemExit(f"medallions differ from the layout on {len(wrong)} "
                         f"pages: {wrong[:10]}")
    ASSETS.mkdir(parents=True, exist_ok=True)
    for name in [f"{n:03d}.webp" for n in range(1, 605)] + ["index.json"]:
        shutil.copyfile(args.out / name, ASSETS / name)
    print(f"copied into {ASSETS}")


if __name__ == "__main__":
    main()
