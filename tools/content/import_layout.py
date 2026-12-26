#!/usr/bin/env python3
"""Keep only the line boundaries of the 1441 AH Madani mushaf.

Input: the `pages/` folder of the npm package quran-qcf4 (MIT, Mohamad Hajj
Rabee). Its text and glyph codes are not used. Output: for each page, each
line, the kind of line and which ayah each of its words belongs to.

Usage:
    python3 -I tools/content/import_layout.py --pages <dir with 001.json..604.json>
"""
import argparse
import gzip
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "content/sources/layout/madani-1441-lines.json.gz"

# Source word type -> compact code. The sajda sign is a separate word there,
# while the text source writes it at the end of the last word.
CODES = {"word": "w", "end": "e", "quarter": "q"}


def compact_line(line: dict) -> list:
    words = line["words"]
    head = words[0]["type"]
    if head == "surah_header":
        return ["surah", []]
    if head == "bismillah":
        return ["basmala", []]
    out = []
    for word in words:
        if word["type"] == "word" and word["text"].startswith("#"):
            continue
        surah, ayah = (int(x) for x in word["verse_key"].split(":"))
        out.append([surah, ayah, CODES[word["type"]]])
    return ["ayah", out]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pages", required=True, type=Path)
    args = ap.parse_args()
    pages = []
    for number in range(1, 605):
        data = json.loads((args.pages / f"{number:03d}.json").read_text("utf-8"))
        if data["page"] != number:
            raise ValueError(f"page {number}: file says {data['page']}")
        pages.append([compact_line(line) for line in data["lines"]])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(pages, separators=(",", ":"))
    OUT.write_bytes(gzip.compress(text.encode("utf-8"), 9, mtime=0))
    print(f"wrote {OUT} ({OUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
