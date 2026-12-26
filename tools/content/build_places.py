#!/usr/bin/env python3
"""Build the offline place-name list used to label a GPS position.

Input (downloaded by hand, not committed):
  cities15000.zip   https://download.geonames.org/export/dump/cities15000.zip
  EG.zip            https://download.geonames.org/export/dump/alternatenames/EG.zip

Output: assets/places/places.tsv.gz with one "latitude, longitude, name" row
per city, and its manifest with the hashes. Data is GeoNames, CC BY 4.0.

Usage:
    python3 -I tools/content/build_places.py --cities <zip> --egypt-names <zip> \\
        --retrieved 2026-12-26
"""
import argparse
import gzip
import hashlib
import json
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/places/places.tsv.gz"
MANIFEST = ROOT / "content/manifests/places-geonames.json"

# Arabic letters only. Persian and Urdu spellings use letters outside this range.
ARABIC = re.compile("[\u0621-\u064A][\u0621-\u064A ]*")


def tagged_arabic(zip_path: Path, member: str) -> dict:
    """geonameid -> Arabic name from a per-country alternate names file."""
    best = {}
    with zipfile.ZipFile(zip_path) as archive:
        for line in archive.read(member).decode("utf-8").splitlines():
            f = line.split("\t")
            if f[2] != "ar" or not ARABIC.fullmatch(f[3]):
                continue
            historic = f[7] == "1" or f[6] == "1"  # isHistoric, isColloquial
            # preferred name first, then the form with the article
            rank = (historic, f[4] != "1", not f[3].startswith("ال"))
            if f[1] not in best or rank < best[f[1]][0]:
                best[f[1]] = (rank, f[3])
    return {key: name for key, (_, name) in best.items()}


def guessed_arabic(alternates: str) -> str | None:
    """The untagged alternate name most likely to be Arabic."""
    names = [n for n in alternates.split(",") if ARABIC.fullmatch(n)]
    # The article, then a proper final ya, then the shortest spelling.
    return min(names, default=None,
               key=lambda n: (not n.startswith("ال"), n.endswith("ى"), len(n)))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cities", required=True, type=Path)
    ap.add_argument("--egypt-names", required=True, type=Path)
    ap.add_argument("--retrieved", required=True)
    args = ap.parse_args()

    egypt = tagged_arabic(args.egypt_names, "EG.txt")
    with zipfile.ZipFile(args.cities) as archive:
        rows = archive.read("cities15000.txt").decode("utf-8").splitlines()

    places = []
    for row in rows:
        f = row.split("\t")
        ident, name, alternates, lat, lon = f[0], f[1], f[3], f[4], f[5]
        if f[7] == "PPLX":  # a district: the city around it is the better name
            continue
        arabic = egypt.get(ident) or guessed_arabic(alternates)
        label = arabic or name
        if "\t" in label or "\n" in label:
            raise ValueError(f"bad name for {ident}")
        places.append((int(ident), f"{float(lat):.3f}\t{float(lon):.3f}\t{label}"))

    text = "".join(line + "\n" for _, line in sorted(places))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(gzip.compress(text.encode("utf-8"), 9, mtime=0))

    def sha(path: Path) -> str:
        return hashlib.sha256(path.read_bytes()).hexdigest()

    MANIFEST.write_text(json.dumps({
        "dataset_id": "places-geonames-cities15000",
        "title": "GeoNames cities with more than 15000 people",
        "original_url": "https://download.geonames.org/export/dump/",
        "retrieved_at": args.retrieved,
        "inputs": {
            "cities15000.zip": sha(args.cities),
            "alternatenames/EG.zip": sha(args.egypt_names),
        },
        "file_identity": "assets/places/places.tsv.gz",
        "sha256": sha(OUT),
        "license": {
            "name": "Creative Commons Attribution 4.0",
            "url": "https://creativecommons.org/licenses/by/4.0/",
            "attribution_required": "GeoNames (https://www.geonames.org/)",
            "redistribution_uncertain": False,
        },
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(places)} places -> {OUT} ({OUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
