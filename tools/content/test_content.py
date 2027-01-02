"""Tests for the content pipeline.

Run: python3 -m unittest discover -s tools/content
"""
import gzip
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
        self.assertEqual(self.query("SELECT COUNT(*) FROM adhkar_items"), [(299,)])

    def test_hizb_quarter_counts(self):
        self.assertEqual(
            self.query("SELECT DISTINCT hizb_quarter FROM ayat ORDER BY hizb_quarter"),
            [(i,) for i in range(1, 241)]
        )

    def test_hizb_quarter_starts_match_source(self):
        starts = bc.hizb_quarter_starts(
            ROOT / "content/sources/quran-data-tanzil-metadata-v1.0.xml"
        )

        actual = self.query(
            "SELECT hizb_quarter, MIN(surah * 1000 + ayah) "
            "FROM ayat GROUP BY hizb_quarter ORDER BY hizb_quarter"
        )

        expected = [
            (i, surah * 1000 + ayah)
            for i, (surah, ayah) in enumerate(starts, 1)
        ]

        self.assertEqual(actual, expected)
    def test_every_ayah_is_shown_exactly_as_the_source_text(self):
        data = gzip.decompress((
            ROOT / "content/sources/quran-uthmani-kfgqpc-hafs-v3.0.json.gz"
        ).read_bytes()).decode("utf-8-sig")
        source = json.loads(data)
        shown = {}
        for (words,) in self.query(
                "SELECT words FROM lines WHERE kind = 'ayah' ORDER BY page, line"):
            for surah, ayah, end, text, _ in json.loads(words):
                if not end and text != bc.RUB_EL_HIZB:
                    shown.setdefault((surah, ayah), []).append(text)
        for row in source:
            key = (row["sura_no"], row["aya_no"])
            # The number and the quarter sign are placed by the layout.
            published = row["aya_text_unicode"].rsplit(" ", 1)[0]
            self.assertEqual(
                " ".join(shown[key]),
                " ".join(published.replace(bc.RUB_EL_HIZB, " ").split()), key)

    def test_adhkar_words_all_come_from_the_source(self):
        source = json.loads(
            (ROOT / "content/sources/adhkar/adhkar-rn0x.json").read_text("utf-8"))
        texts = {f"{b['id']}:{n}": item["text"]
                 for b in source for n, item in enumerate(b["array"], 1)}
        edits = json.loads((ROOT / bc.ADHKAR_EDITS).read_text("utf-8"))
        cut = {*edits["surahs_apart"], *edits["parts"]}
        cut |= {f"1:{n}" for n in range(1, 25)}

        def words(text):
            return set(re.sub(r"[()\[\].،,؛:]", " ", text).split())

        seen = set()
        for ident, text in self.query("SELECT id, text FROM adhkar_items"):
            key = ":".join(ident.split(":")[1:3]).split(".")[0]
            seen.add(key)
            if key in cut:
                self.assertLessEqual(words(text), words(texts[key]), ident)
            else:
                self.assertEqual(text, texts[key], ident)
        self.assertEqual(seen, set(texts))

    def test_morning_and_evening_are_apart(self):
        def rows(category):
            return dict(self.query(
                "SELECT id, text FROM adhkar_items WHERE category_id = ?", category))

        morning, evening = rows(1), rows(1001)
        for text in [*morning.values(), *evening.values()]:
            self.assertNotIn("[", text)
        self.assertIn("أمسينا", evening["rn0x:1:3:e"])
        self.assertNotIn("أَصْبَحْنَا", evening["rn0x:1:3:e"])
        self.assertIn("هذه الليلة", evening["rn0x:1:3:e"])
        # Only the morning one says these, and only the evening one that.
        self.assertNotIn("rn0x:1:19:e", evening)
        self.assertNotIn("rn0x:1:23", morning)

    def test_the_count_matches_what_the_text_asks(self):
        counts = dict(self.query("SELECT id, count FROM adhkar_items"))
        for ident, count in [
                ("rn0x:1:9", 7), ("rn0x:33:1", 3), ("rn0x:37:2", 3),
                ("rn0x:42:1", 3), ("rn0x:49:2", 7), ("rn0x:27:1", 3),
                ("rn0x:27:2", 3), ("rn0x:27:4", 33), ("rn0x:2:8.3", 34),
                ("rn0x:124:1", 3), ("rn0x:124:1.2", 7)]:
            self.assertEqual(counts[ident], count, ident)

    def test_committed_database_matches_sources(self):
        self.assertEqual(bc.dump(self.out), bc.dump(ROOT / bc.DB_ASSET))
        self.assertEqual(
            (ROOT / bc.MANIFEST_ASSET).read_text("utf-8"),
            bc.app_manifest(ROOT, ROOT / bc.DB_ASSET))

    def test_font_is_the_pinned_one(self):
        bc.pinned(ROOT, bc.FONT_MANIFEST)
        bc.pinned(ROOT, bc.MUSHAF_FONT_MANIFEST)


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



class Tafsir(unittest.TestCase):
    def test_every_ayah_carries_the_published_text(self):
        source = json.loads((ROOT / bc.TAFSIR_MANIFEST).read_text("utf-8"))
        data = gzip.decompress((ROOT / source["file_identity"]).read_bytes())
        published = {(s, a): t for s, a, t in json.loads(data)["ayat"]}
        db = sqlite3.connect(ROOT / bc.DB_ASSET)
        rows = db.execute("SELECT surah, ayah, text FROM tafsir").fetchall()
        db.close()
        self.assertEqual(len(rows), 6236)
        self.assertTrue(all(published[s, a] == t for s, a, t in rows))


class Names(unittest.TestCase):
    def test_ninety_nine_in_the_narration_order(self):
        db = sqlite3.connect(ROOT / bc.DB_ASSET)
        names = [r[0] for r in db.execute("SELECT name FROM names ORDER BY number")]
        db.close()
        self.assertEqual(len(names), 99)
        self.assertEqual(names[0], "الله")
        plain = [re.sub("[\u064B-\u065F\u0670\u0640]", "", n) for n in names]
        self.assertNotIn("المعطي", plain)
        self.assertEqual(plain[-1], "الصبور")


class Forty(unittest.TestCase):
    def test_the_forty_are_copied_unchanged(self):
        source = json.loads((ROOT / bc.NAWAWI_MANIFEST).read_text("utf-8"))
        forty = json.loads(
            (ROOT / source["file_identity"]).read_text("utf-8"))["hadeeths"]
        db = sqlite3.connect(ROOT / bc.DB_ASSET)
        rows = db.execute(
            "SELECT number, text, explanation FROM nawawi ORDER BY number"
        ).fetchall()
        db.close()
        self.assertEqual(
            rows,
            [(h["number"], h["hadeeth"], h["explanation"]) for h in forty])
        self.assertEqual(len(rows), 42)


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
