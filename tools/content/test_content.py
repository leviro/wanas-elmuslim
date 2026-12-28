"""Tests for the content pipeline.

Run: python3 -m unittest discover -s tools/content
"""
import hashlib
import json
import shutil
import re
import sqlite3
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import build_content as bc  # noqa: E402
import tanzil  # noqa: E402
from reference import BASMALA  # noqa: E402

ROOT = bc.ROOT


class Words(unittest.TestCase):
    def test_pause_and_sajda_signs_stay_with_their_word(self):
        self.assertEqual(
            bc.split_words("رَيْبَ ۛ فِيهِ ۩"),
            [(0, "رَيْبَ ۛ"), (9, "فِيهِ ۩")])


class Tajweed(unittest.TestCase):
    def test_a_letter_is_coloured_with_its_marks(self):
        # qaf is heavy by letter, dal sakin by the annotated rule: one span.
        word = "قَدْ"
        groups = bc.rules_on(word, word, [{"rule": "qalqalah", "start": 2, "end": 4}])
        self.assertEqual(bc.word_spans(word, groups), [[0, 4, "h"]])

    def test_uncoloured_rules_stay_plain(self):
        word = "ٱلْ"
        groups = bc.rules_on(word, word, [{"rule": "hamzat_wasl", "start": 0, "end": 1}])
        self.assertEqual(bc.word_spans(word, groups), [])

    def test_rules_follow_the_letters_into_a_newer_encoding(self):
        old, new = "مَن ت", "مَـن ت"  # a tatweel was added
        notes = [{"rule": "ikhfa", "start": 2, "end": 3}]
        groups = bc.rules_on(new, old, notes)
        self.assertEqual([c for c, g in zip(new, groups) if g], ["ن"])


class Text(unittest.TestCase):
    def test_search_normalisation(self):
        self.assertEqual(bc.normalize_search("  إِلَى  ٱلصَّلَوٰةِ "), "الي الصلوه")

    def test_basmala_is_removed_only_where_prefixed(self):
        self.assertEqual(tanzil.without_basmala(2, 1, BASMALA + " X"), "X")
        self.assertEqual(tanzil.without_basmala(1, 1, BASMALA), BASMALA)


class Database(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = Path(cls.tmp.name) / "content.db"
        bc.build(ROOT, cls.out)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def query(self, sql, *args):
        con = sqlite3.connect(self.out)
        try:
            return con.execute(sql, args).fetchall()
        finally:
            con.close()

    def test_counts(self):
        self.assertEqual(self.query("SELECT COUNT(*) FROM ayat"), [(6236,)])
        self.assertEqual(self.query("SELECT COUNT(*) FROM surahs"), [(114,)])
        self.assertEqual(self.query("SELECT COUNT(*) FROM lines"), [(604 * 15 - 14,)])
        self.assertEqual(
            self.query("SELECT COUNT(*) FROM lines WHERE kind = 'surah'"), [(114,)])
        self.assertEqual(
            self.query("SELECT COUNT(*) FROM lines WHERE kind = 'basmala'"), [(112,)])
        self.assertEqual(self.query("SELECT COUNT(*) FROM adhkar_items"), [(267,)])

    def test_every_ayah_is_shown_exactly_as_the_source_text(self):
        _, source = tanzil.parse_text(
            ROOT / "content/sources/quran-uthmani-tanzil-v1.1.txt")
        shown = {}
        for (words,) in self.query(
                "SELECT words FROM lines WHERE kind = 'ayah' ORDER BY page, line"):
            for surah, ayah, end, text, _ in json.loads(words):
                if not end and text != bc.RUB_EL_HIZB:
                    shown.setdefault((surah, ayah), []).append(text)
        for surah, ayah, text in source:
            self.assertEqual(
                " ".join(shown[(surah, ayah)]),
                tanzil.without_basmala(surah, ayah, text), f"{surah}:{ayah}")

    def test_adhkar_text_is_copied_exactly(self):
        source = json.loads(
            (ROOT / "content/sources/adhkar/adhkar-rn0x.json").read_text("utf-8"))
        expected = [item["text"] for block in source for item in block["array"]]
        actual = [r[0] for r in self.query(
            "SELECT text FROM adhkar_items ORDER BY category_id, position")]
        self.assertEqual(sorted(actual), sorted(expected))

    def test_committed_database_matches_sources(self):
        self.assertEqual(bc.dump(self.out), bc.dump(ROOT / bc.DB_ASSET))
        self.assertEqual(
            (ROOT / bc.MANIFEST_ASSET).read_text("utf-8"),
            bc.app_manifest(ROOT, ROOT / bc.DB_ASSET))

    def test_font_is_the_pinned_one(self):
        bc.pinned(ROOT, bc.FONT_MANIFEST)


class Pins(unittest.TestCase):
    def test_changed_source_is_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            shutil.copytree(ROOT / "content/manifests", root / "content/manifests")
            manifest = json.loads((root / bc.ADHKAR_MANIFEST).read_text("utf-8"))
            target = root / manifest["file_identity"]
            target.parent.mkdir(parents=True)
            target.write_bytes(b"[]")
            self.assertNotEqual(hashlib.sha256(b"[]").hexdigest(), manifest["sha256"])
            with self.assertRaisesRegex(ValueError, "sha256 mismatch"):
                bc.pinned(root, bc.ADHKAR_MANIFEST)



class Hadiths(unittest.TestCase):
    def test_every_hadith_is_copied_from_its_page(self):
        db = sqlite3.connect(ROOT / bc.DB_ASSET)
        total = 0
        for manifest, topic, book, picks in bc.HADITH_SOURCES:
            source = json.loads((ROOT / manifest).read_text("utf-8"))
            page = (ROOT / source["file_identity"]).read_text("utf-8")
            page = page.replace("{{صل}}", "\uFDFA")
            rows = db.execute(
                "SELECT number, chapter, text FROM hadiths "
                "WHERE topic = ? AND book = ? AND number BETWEEN ? AND ?",
                (topic, book, min(picks), max(picks))).fetchall()
            self.assertEqual(sorted(r[0] for r in rows), sorted(picks))
            for number, chapter, text in rows:
                self.assertIn(chapter, page)
                self.assertIn(text, page)
                # The report belongs to its own number: nothing else starts
                # between the number and the text.
                opening = re.search(
                    rf"^(\[{number}\] |{number} - )", page, re.MULTILINE)
                between = page[opening.end():page.index(text, opening.start())]
                self.assertIsNone(re.search(
                    r"^(\[\d+\] \S|\d+ - )", between, re.MULTILINE))
            total += len(rows)
        self.assertEqual(
            total, db.execute("SELECT COUNT(*) FROM hadiths").fetchone()[0])
        db.close()


if __name__ == "__main__":
    unittest.main()
