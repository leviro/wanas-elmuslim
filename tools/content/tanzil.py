"""Parser and structural validator for the Tanzil Uthmani pipe-format text.

Tanzil is the independent reference the mushaf text is cross-checked against.
"""
import re
import xml.etree.ElementTree as ET
from pathlib import Path

from reference import (AYAH_COUNTS, BASMALA, BASMALA_SHADDA_BA,
                       SURAH_SHADDA_BA_BASMALA, SURAH_WITHOUT_BASMALA)

AYAH_RE = re.compile(r"^(\d+)\|(\d+)\|(.*)$")


def parse_text(path: Path):
    """Return (raw bytes, [(surah, ayah, text)]); skips blank and # lines."""
    raw = path.read_bytes()
    text = raw.decode("utf-8")  # fail loudly on bad encoding
    if "\r" in text:
        raise ValueError("CR found: expected LF-only line endings")
    ayahs = []
    for lineno, line in enumerate(text.split("\n"), 1):
        if not line or line.startswith("#"):
            continue
        m = AYAH_RE.match(line)
        if not m:
            raise ValueError(f"line {lineno}: unparseable: {line[:80]!r}")
        s, a, t = int(m.group(1)), int(m.group(2)), m.group(3)
        if not t:
            raise ValueError(f"line {lineno}: empty ayah text")
        ayahs.append((s, a, t))
    return raw, ayahs


def validate_structure(ayahs, metadata_path: Path | None, reference_counts=None):
    """Return a list of structural problems; empty means valid."""
    ref = reference_counts if reference_counts is not None else AYAH_COUNTS
    errors = []
    total = sum(ref.values())
    if len(ayahs) != total:
        errors.append(f"total ayahs {len(ayahs)} != {total}")
    actual = {}
    prev = (0, 0)
    for s, a, _ in ayahs:
        if (s, a) <= prev:
            errors.append(f"ordering/duplicate at {s}:{a}")
        prev = (s, a)
        actual.setdefault(s, 0)
        actual[s] += 1
        if a != actual[s]:
            errors.append(f"non-sequential ayah {s}:{a} (expected {actual[s]})")
    for s in sorted(ref):
        if s not in actual:
            errors.append(f"missing surah {s}")
        elif actual[s] != ref[s]:
            errors.append(f"surah {s}: {actual[s]} ayahs != reference {ref[s]}")
    for s in sorted(actual):
        if s not in ref:
            errors.append(f"surah out of reference range: {s}")

    by_key = {(s, a): t for s, a, t in ayahs}
    if 1 in actual and by_key.get((1, 1)) != BASMALA:
        errors.append("1:1 is not the expected basmala")
    for s in sorted(actual):
        if s == 1:
            continue
        first = by_key.get((s, 1), "")
        if s in SURAH_WITHOUT_BASMALA:
            if first.startswith(BASMALA):
                errors.append(f"surah {s} unexpectedly starts with basmala")
        else:
            expected = (BASMALA_SHADDA_BA if s in SURAH_SHADDA_BA_BASMALA
                        else BASMALA)
            if not first.startswith(expected + " "):
                errors.append(f"surah {s}: first ayah missing basmala prefix")

    if metadata_path and metadata_path.exists():
        root = ET.parse(metadata_path).getroot()
        for sura in root.findall("./suras/sura"):
            idx = int(sura.get("index"))
            ayas = int(sura.get("ayas"))
            if ayas != ref.get(idx):
                errors.append(
                    f"metadata surah {idx}: ayas={ayas} != reference {ref.get(idx)}")
            if actual.get(idx) != ayas:
                errors.append(f"metadata surah {idx}: ayas={ayas} != text count {actual.get(idx)}")
    return errors


def without_basmala(surah: int, ayah: int, text: str) -> str:
    """Drop the basmala Tanzil prefixes to the first ayah of a surah."""
    if ayah != 1 or surah == 1 or surah in SURAH_WITHOUT_BASMALA:
        return text
    prefix = BASMALA_SHADDA_BA if surah in SURAH_SHADDA_BA_BASMALA else BASMALA
    return text.removeprefix(prefix + " ")


def surah_metadata(metadata_path: Path) -> dict:
    """surah -> (arabic name, is_meccan)."""
    root = ET.parse(metadata_path).getroot()
    return {
        int(s.get("index")): (s.get("name"), s.get("type") == "Meccan")
        for s in root.findall("./suras/sura")
    }
