#!/usr/bin/env python3
"""Build the read-only content database bundled with the app.

Inputs (all committed, hash-pinned by content/manifests/*.json):
  * KFGQPC Hafs Unicode text (what the app shows)
  * Tanzil Uthmani text (cross-check) and surah metadata
  * Tanzil Simple Clean text (search index only)
  * line boundaries of the 1441 AH Madani mushaf
  * cpfair tajweed annotations and the text copy they refer to
  * rn0x adhkar JSON
  * a Wikisource page of Sahih al-Bukhari on praying in congregation

Religious text is copied byte for byte. Tajweed colouring is expressed as
offsets into the unchanged words.

Usage:
    python3 tools/content/build_content.py           # rebuild
    python3 tools/content/build_content.py --check   # verify committed output
"""
import argparse
import difflib
import gzip
import hashlib
import json
import re
import sqlite3
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from reference import AYAH_COUNTS  # noqa: E402
from tanzil import parse_text, surah_metadata, validate_structure, without_basmala  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
DB_ASSET = "assets/content/content.db"
MANIFEST_ASSET = "assets/content/manifest.json"
PAGE_COUNT = 604

TEXT_MANIFEST = "content/manifests/quran-tanzil-uthmani-1.1.json"
MUSHAF_MANIFEST = "content/manifests/quran-kfgqpc-uthmani-3.0.json"
MUSHAF_FONT_MANIFEST = "content/manifests/font-kfgqpc-hafs.json"
SEARCH_MANIFEST = "content/manifests/quran-tanzil-simple-clean.json"
META_MANIFEST = "content/manifests/quran-metadata-tanzil-1.0.json"
LAYOUT_MANIFEST = "content/manifests/layout-madani-1441.json"
TAJWEED_MANIFEST = "content/manifests/tajweed-cpfair.json"
ADHKAR_MANIFEST = "content/manifests/adhkar-rn0x.json"
FONT_MANIFEST = "content/manifests/font-amiri-quran.json"
TAFSIR_MANIFEST = "content/manifests/tafsir-muyassar-quranenc.json"
NAWAWI_MANIFEST = "content/manifests/nawawi-hadeethenc.json"
NAMES_MANIFEST = "content/manifests/names-wikipedia.json"
TAHARA_MANIFEST = "content/manifests/tahara-hadeethenc.json"
# The ahadith the app shows, per source page: what they encourage, the book, and
# for each number on the page the words its report starts at. The chain before
# those words is left out. Where both books carry one hadith, only Bukhari's
# report is picked.
HADITH_SOURCES = [
    ("content/manifests/hadith-bukhari-jamaa.json", "prayer", "صحيح البخاري", {
        619: "رسول الله {{صل}} قال",
        620: "قال رسول الله {{صل}}",
        623: "قال النبي {{صل}}",
        629: "النبي {{صل}} قال",
        631: "النبي {{صل}} قال",
    }),
    ("content/manifests/hadith-bukhari-daawat.json", "dhikr", "صحيح البخاري", {
        5947: "عن النبي {{صل}}: (سيد",
        5948: "سمعت رسول الله {{صل}} يقول",
        5959: "أن فاطمة عليهما السلام",
        5962: "أن رسول الله {{صل}} قال",
        5970: "يا رسول الله ذهب",
        6040: "أن رسول الله {{صل}} قال",
        6042: "أن رسول الله {{صل}} قال",
        6043: "عن النبي {{صل}} قال",
        6044: "قال النبي {{صل}}",
        6045: "قال رسول الله {{صل}}",
        6046: "أخذ النبي {{صل}} في عقبة",
    }),
    ("content/manifests/hadith-muslim-dhikr.json", "dhikr", "صحيح مسلم", {
        2675: "قال رسول الله {{صل}}",
        2676: "كان رسول الله {{صل}} يسير",
        2692: "قال رسول الله {{صل}}",
        2695: "قال رسول الله {{صل}}",
        2698: "كنا عند رسول الله {{صل}}",
        2700: "النبي {{صل}} أنه قال",
        2701: "خرج معاوية",
        2702: "أن رسول الله {{صل}} قال",
        2726: "أن النبي {{صل}} خرج من عندها",
        2731: "أن رسول الله {{صل}} سئل",
        2734: "قال رسول الله {{صل}}",
    }),
]

# Categories surfaced on the Today screen, keyed by their title in the source.
ADHKAR_SEEDS = {
    "أذكار النوم": "before_sleep",
    "أذكار الاستيقاظ من النوم": "on_waking",
    "الأذكار بعد السلام من الصلاة": "after_prayer",
    "فضل التسبيح و التحميد، و التهليل، و التكبير": "virtues",
    "فضل الصلاة على النبي صلى الله عليه و سلم": "salawat",
}

END_OF_AYAH = "\u06DD"
RUB_EL_HIZB = "\u06DE"

# ---------------------------------------------------------------------------
# Tajweed

# Annotation rule -> colour group code (see TajweedGroup in
# lib/data/quran_models.dart). Rules absent here stay uncoloured, as in the
# printed reference.
RULE_GROUPS = {
    "madd_muttasil": "m",
    "madd_munfasil": "m",
    "madd_6": "m",
    "madd_2": "n",
    "ghunnah": "g",
    "ikhfa": "g",
    "ikhfa_shafawi": "g",
    "idghaam_ghunnah": "g",
    "idghaam_shafawi": "g",
    "iqlab": "g",
    "qalqalah": "h",
    "silent": "s",
    "idghaam_no_ghunnah": "s",
    "idghaam_mutajaanisain": "s",
    "idghaam_mutaqaaribain": "s",
}
# The letters of isti'la are always heavy (tafkhim).
HEAVY_LETTERS = set("خصضغطقظ")

TATWEEL = "\u0640"
DAGGER_ALEF = "\u0670"
# Letters a dagger alef stays apart from: they do not join the next letter, or
# (alef maqsura) carry it as a mark of their own.
APART_FROM_DAGGER = set("ءآأؤإاةدذرزوٱى")

# A "unit" is a pronounced letter: a base letter, dagger alef or small waw/yeh.
UNITS = (
    set(map(chr, range(0x0621, 0x063B)))
    | set(map(chr, range(0x0641, 0x064B)))
    | set("\u0670\u0671\u0672\u06E5\u06E6\u06E7\u06CC\u066E\u066F")
)
BASE_LETTER = re.compile("[\u0621-\u063A\u0641-\u064A\u0671-\u0672\u066E\u066F\u06CC]")


def split_words(text: str):
    """[(start, word)]. Pause and sajda signs stay with the word before them."""
    words, at = [], 0
    for token in text.split(" "):
        if words and not BASE_LETTER.search(token):
            start, word = words[-1]
            words[-1] = (start, f"{word} {token}")
        else:
            words.append((at, token))
        at += len(token) + 1
    return words


# The signs the two editions write differently, folded one for one (so offsets
# hold) to let the annotations be carried across.
SAME_SIGN = str.maketrans({
    "\u064A": "\u0649", "\u06E1": "\u0652", "\u08F0": "\u064B",
    "\u08F1": "\u064C", "\u08F2": "\u064D",
})


def rules_on(target: str, source: str, annotations: list) -> list:
    """The colour group at each character of [target].

    The annotations count characters of [source], an older copy of the same
    text, so they are carried across by aligning the two.
    """
    groups = [None] * len(source)
    for note in annotations:
        group = RULE_GROUPS.get(note["rule"])
        if group:
            for i in range(note["start"], min(note["end"], len(source))):
                groups[i] = groups[i] or group
    if source == target:
        return groups
    out = [None] * len(target)
    matcher = difflib.SequenceMatcher(
        a=source.translate(SAME_SIGN), b=target.translate(SAME_SIGN),
        autojunk=False)
    for i, j, size in matcher.get_matching_blocks():
        out[j:j + size] = groups[i:i + size]
    return out


# Words the font cannot draw in two colours without hiding part of a mark. They
# stay plain; test/tajweed_ink_test.dart finds them.
PLAIN_WORDS = {
    "\u0644\u0651\u0650\u0644\u0651\u064E\u0647\u0650\u06D7",  # لِّلَّهِۗ
    "\u0642\u064E\u0628\u06E1\u0644\u0650\u0647\u0650\u06E6\u0653",  # قَبۡلِهِۦٓ
    "\u064A\u064E\u062E\u0650\u0631\u0651\u064F\u0648\u0646\u064E\u06E4",  # يَخِرُّونَۤ
    "\u0644\u0650\u0644\u06E1\u0623\u064E\u0630\u06E1\u0642\u064E\u0627\u0646\u0650\u06E4",  # لِلۡأَذۡقَانِۤ
    "\u0648\u064E\u0671\u062C\u06E1\u062A\u064E\u0628\u064E\u064A\u06E1\u0646\u064E\u0627\u0653\u06DA",  # وَٱجۡتَبَيۡنَآۚ
    "\u062E\u064E\u0631\u0651\u064F\u0648\u0627\u0652\u06E4",  # خَرُّواْۤ
    "\u0633\u064F\u062C\u0651\u064E\u062F\u08F0\u0627\u06E4",  # سُجَّدࣰاۤ
    "\u0644\u064E\u0647\u064F\u06E5\u06E4",  # لَهُۥۤ
    "\u0648\u064E\u0671\u0633\u06E1\u062C\u064F\u062F\u064F\u0648\u0627\u0652\u06E4",  # وَٱسۡجُدُواْۤ
    "\u0671\u0633\u06E1\u062C\u064F\u062F\u064F\u0648\u0627\u0652\u06E4",  # ٱسۡجُدُواْۤ
    "\u064A\u064E\u0633\u06E1\u062C\u064F\u062F\u064F\u0648\u0627\u0652\u06E4",  # يَسۡجُدُواْۤ
    "\u0641\u064E\u0671\u0633\u06E1\u062A\u064E\u063A\u06E1\u0641\u064E\u0631\u064E",  # فَٱسۡتَغۡفَرَ
    "\u0648\u064E\u062E\u064E\u0631\u0651\u064E\u06E4",  # وَخَرَّۤ
    "\u0631\u064E\u0627\u0643\u0650\u0639\u08F0\u0627\u06E4",  # رَاكِعࣰاۤ
    "\u0641\u064E\u0671\u0633\u06E1\u062C\u064F\u062F\u064F\u0648\u0627\u0652\u06E4",  # فَٱسۡجُدُواْۤ
    "\u0671\u0644\u0631\u0651\u064E\u062D\u06E1\u0645\u064E\u0670\u0646\u0650\u06D6",  # ٱلرَّحۡمَٰنِۖ
}


def word_spans(word: str, groups: list) -> list:
    """[[start, end, group]] for one word; [groups] is indexed like [word].

    A letter is coloured together with its marks, with a dagger alef drawn on
    its join to the next letter, and with any tatweel carrying one or a hamza: the font shapes them as one glyph, and a colour
    boundary inside a glyph makes Flutter clip it. test/tajweed_ink_test.dart
    checks the rendered ink for all distinct coloured spans.
    """
    if word in PLAIN_WORDS:
        return []
    spans = []
    end = 0
    for start, char in enumerate(word):
        if start < end or char not in UNITS:
            continue
        end = start + 1
        while end < len(word) and word[end] != " " and (
                word[end] not in UNITS
                or (word[end] == DAGGER_ALEF
                    and (char not in APART_FROM_DAGGER
                         or TATWEEL in word[start:end]))):
            end += 1
        # The rule of a dagger alef in the cluster wins over the letter's.
        rules = [groups[i] for i in range(start, end)
                 if word[i] in UNITS and groups[i]]
        group = rules[-1] if rules else ("h" if char in HEAVY_LETTERS else None)
        if group is None:
            continue
        if spans and spans[-1][1] == start and spans[-1][2] == group:
            spans[-1][1] = end
        else:
            spans.append([start, end, group])
    return spans


# ---------------------------------------------------------------------------
# Search normalisation (derived index only; mirrors lib/core/arabic_search.dart)

SEARCH_DROP = re.compile(
    "[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u08F0-\u08F2]")
SEARCH_FOLD = str.maketrans({
    "\u0622": "\u0627", "\u0623": "\u0627", "\u0625": "\u0627", "\u0671": "\u0627",
    "\u0629": "\u0647", "\u0649": "\u064A",
})


def normalize_search(text: str) -> str:
    return " ".join(SEARCH_DROP.sub("", text).translate(SEARCH_FOLD).split())


# ---------------------------------------------------------------------------
# Sources


def pinned(root: Path, manifest_rel: str) -> dict:
    """Load a source manifest and prove its files still have the pinned hash."""
    manifest = json.loads((root / manifest_rel).read_text(encoding="utf-8"))
    for entry in (manifest, manifest.get("text")):
        if entry:
            data = (root / entry["file_identity"]).read_bytes()
            actual = hashlib.sha256(data).hexdigest()
            if actual != entry["sha256"]:
                raise ValueError(f"{manifest_rel}: sha256 mismatch (actual {actual})")
    return manifest


# ---------------------------------------------------------------------------
# Adhkar: the changes the owner asked for, made by cutting the source text

ADHKAR_EDITS = "content/edits/adhkar.json"
# The source writes the evening wording in brackets after the morning one.
EVENING = re.compile(r"\s*\[([^\[\]]*)\]")


def word_offsets(text: str) -> list:
    return [m.span() for m in re.finditer(r"\S+", text)]


def evening_text(core: str, variants: list, ops: list) -> str:
    """[core] with the source's evening wording put over the morning words."""
    words = word_offsets(core)
    for start, end, variant in sorted(ops, reverse=True):
        head = re.match(r"\(*", core[slice(*words[start])]).group()
        tail = re.search(r"[().،,؛:]*$", core[slice(*words[end - 1])]).group()
        wording = re.sub(r"(\.\.\.|…|\.)$", "", variants[variant]).strip()
        core = (core[:words[start][0]] + head + wording + tail
                + core[words[end - 1][1]:])
    return core


def clean_part(text: str) -> str:
    """A piece of a dhikr without the half of the quoting marks it was cut from."""
    text = text.strip().rstrip(".،").strip()
    if text.startswith("((") and not text.endswith("))"):
        return text[2:]
    if text.endswith("))") and not text.startswith("(("):
        return text[:-2]
    return text


def surahs_apart(text: str) -> list:
    """One piece per surah, each with the note written after the last one."""
    note = text[text.rindex("﴾") + 1:].strip().lstrip(".،").strip()
    parts = [p.strip() for p in re.split(r"(?=بسم)", text) if p.strip()]
    return [f"{p.rstrip(' .،')} {note}" for p in parts[:-1]] + parts[-1:]


def dhikr_items(block: int, entries: list, edits: dict, suffix: str = "") -> list:
    """(id, text, count) rows, with the grouped dhikr said one by one."""
    rows = []
    for position, text, count in entries:
        key = f"{block}:{position}"
        if key in edits["surahs_apart"]:
            parts = [(p, edits["surahs_apart"][key]) for p in surahs_apart(text)]
        elif key in edits["parts"]:
            words = word_offsets(text)
            parts = [(clean_part(text[words[s][0]:words[e - 1][1]]), n)
                     for s, e, n in edits["parts"][key]]
        else:
            parts = [(text, count)]
        for index, (part, n) in enumerate(parts, 1):
            piece = f".{index}" if index > 1 else ""
            rows.append((f"rn0x:{key}{piece}{suffix}", part, n))
    return rows


def adhkar_sets(blocks: list, edits: dict):
    """(category id, title, seed, rows) for every set the app shows."""
    split = edits["morning_evening"]
    for block in blocks:
        entries = []
        for position, item in enumerate(block["array"], 1):
            count = item.get("count")
            if not item.get("text") or not isinstance(count, int) or count < 1:
                raise ValueError(f"adhkar block {block['id']} item {position}: bad record")
            count = edits["counts"].get(f"{block['id']}:{position}", count)
            entries.append((position, item["text"], count))
        if block["id"] != split["block"]:
            yield (block["id"], block["category"].strip(),
                   ADHKAR_SEEDS.get(block["category"]),
                   dhikr_items(block["id"], entries, edits))
            continue
        for period in ("morning", "evening"):
            chosen = split[period]
            texts = []
            for position, text, count in entries:
                if position in chosen["skip"]:
                    continue
                variants = [v.split(":", 1)[1].strip() for v in EVENING.findall(text)]
                core = EVENING.sub("", text).strip()
                if period == "evening" and variants:
                    core = evening_text(core, variants, chosen["rewrite"][str(position)])
                texts.append((position, core, count))
            rows = dhikr_items(block["id"], texts, edits,
                               ":e" if period == "evening" else "")
            # The long ones go last; not everyone says them.
            rows.sort(key=lambda row: row[2] >= split["last_from_count"])
            yield chosen["id"], chosen["title"], chosen["seed"], rows


def keyed(lines: str) -> dict:
    """(surah, ayah) -> text for a Tanzil pipe-format file."""
    out = {}
    for line in lines.split("\n"):
        line = line.rstrip("\r")
        if line and not line.startswith("#"):
            surah, ayah, text = line.split("|", 2)
            out[(int(surah), int(ayah))] = text
    return out


# The mushaf text closes every ayah with its number and opens a quarter with its
# sign. The layout places both itself, so they are left out of the words.
AYAH_NUMBER = re.compile(" \u06DD[\u0660-\u0669]+$")


def mushaf_text(data: str) -> dict:
    """(surah, ayah) -> the words of the KFGQPC data file."""
    out = {}
    for row in json.loads(data.removeprefix("\uFEFF")):
        full = row["aya_text_unicode"]
        body, found = AYAH_NUMBER.subn("", full)
        if not found:
            raise ValueError(f"no ayah number: {row['sura_no']}:{row['aya_no']}")
        out[(row["sura_no"], row["aya_no"])] = " ".join(
            body.replace(RUB_EL_HIZB, " ").split())
    return out


def juz_starts(metadata_path: Path) -> list:
    """[(surah, ayah)] where juz 1..30 begin."""
    root = ET.parse(metadata_path).getroot()
    return [(int(j.get("sura")), int(j.get("aya")))
            for j in root.findall("./juzs/juz")]

def hizb_quarter_starts(metadata_path: Path) -> list:
    """[(surah, ayah)] where hizb quarters 1..240 begin."""
    root = ET.parse(metadata_path).getroot()
    return [(int(q.get("sura")), int(q.get("aya")))
            for q in root.findall("./hizbs/quarter")]
# Words the layout counts as two and the mushaf text writes as one, by their
# place in the ayah.
JOINED_WORDS = {(15, 7): 0}  # لَّوۡمَا


class Words:
    """The words of every ayah with their tajweed spans, handed out in order."""

    def __init__(self, text: dict, annotated: dict, annotations: dict):
        self.by_ayah, self.taken = {}, {}
        for key, body in text.items():
            # The annotated copy still has the basmala; aligning skips it.
            groups = rules_on(body, annotated[key], annotations[key])
            self.by_ayah[key] = [
                (word, word_spans(word, groups[start:start + len(word)]))
                for start, word in split_words(body)
            ]
            if key in JOINED_WORDS:
                self.by_ayah[key].insert(JOINED_WORDS[key] + 1, None)

    def next(self, key):
        n = self.taken.get(key, 0)
        self.taken[key] = n + 1
        return self.by_ayah[key][n]

    def check_all_used(self):
        wrong = [k for k, w in self.by_ayah.items() if self.taken.get(k, 0) != len(w)]
        if wrong:
            raise ValueError(f"layout and text word counts differ: {wrong[:5]}")


def lines_on(page: int) -> int:
    return 8 if page <= 2 else 15


def assemble_lines(layout: list, words: Words):
    """(page, line) -> (kind, surah, words), plus the page of each ayah."""
    if len(layout) != PAGE_COUNT:
        raise ValueError("layout must hold 604 pages")
    ends, pages = [], {}
    slots = []
    for number, page in enumerate(layout, 1):
        if len(page) != lines_on(number):
            raise ValueError(f"page {number}: {len(page)} lines")
        slots += [((number, line), kind, entries)
                  for line, (kind, entries) in enumerate(page, 1)]

    def marks(spans):
        return [x for span in spans for x in span]

    lines, upcoming = {}, None
    # Backwards, so a surah name or basmala knows which surah follows it.
    for slot, kind, entries in reversed(slots):
        if kind == "ayah":
            upcoming = entries[0][0]
    basmala = None
    for slot, kind, entries in slots:
        out = []
        if kind == "ayah":
            for surah, ayah, code in entries:
                if code == "w":
                    word = words.next((surah, ayah))
                    if word:
                        out.append([surah, ayah, 0, word[0], marks(word[1])])
                        pages.setdefault((surah, ayah), slot[0])
                elif code == "e":
                    digits = "".join(chr(0x0660 + int(c)) for c in str(ayah))
                    out.append([surah, ayah, 1, END_OF_AYAH + digits, []])
                    ends.append((surah, ayah))
                else:
                    out.append([surah, ayah, 0, RUB_EL_HIZB, []])
            if basmala is None and slot == (1, 2):
                basmala = [w for w in out if not w[2]]
        lines[slot] = [kind, entries[0][0] if entries else 0, out]

    following = None
    for slot, kind, _ in reversed(slots):
        if kind == "ayah":
            following = lines[slot][1]
        else:
            lines[slot][1] = following
            if kind == "basmala":
                lines[slot][2] = [[following, 0, 0, w[3], w[4]] for w in basmala]

    expected = [(s, a) for s in sorted(AYAH_COUNTS) for a in range(1, AYAH_COUNTS[s] + 1)]
    if ends != expected:
        raise ValueError("layout does not close ayat 1:1..114:6 once, in order")
    words.check_all_used()
    return lines, pages


# ---------------------------------------------------------------------------
# Database

SCHEMA = """
PRAGMA journal_mode=DELETE;
CREATE TABLE surahs (
    number INTEGER PRIMARY KEY, name TEXT NOT NULL, ayah_count INTEGER NOT NULL,
    start_page INTEGER NOT NULL, is_meccan INTEGER NOT NULL);
CREATE TABLE ayat (
    surah INTEGER NOT NULL, ayah INTEGER NOT NULL, page INTEGER NOT NULL,
    juz INTEGER NOT NULL, hizb_quarter INTEGER NOT NULL,
    text TEXT NOT NULL, search TEXT NOT NULL,
    PRIMARY KEY (surah, ayah)) WITHOUT ROWID;
CREATE INDEX ayat_page ON ayat (page);
CREATE TABLE lines (
    page INTEGER NOT NULL, line INTEGER NOT NULL, kind TEXT NOT NULL,
    surah INTEGER NOT NULL, words TEXT NOT NULL,
    PRIMARY KEY (page, line)) WITHOUT ROWID;
CREATE TABLE adhkar_categories (
    id INTEGER PRIMARY KEY, title TEXT NOT NULL, seed TEXT);
CREATE TABLE adhkar_items (
    id TEXT PRIMARY KEY, category_id INTEGER NOT NULL, position INTEGER NOT NULL,
    text TEXT NOT NULL, count INTEGER NOT NULL);
CREATE INDEX adhkar_category ON adhkar_items (category_id, position);
CREATE TABLE names (
    number INTEGER PRIMARY KEY, name TEXT NOT NULL, meaning TEXT NOT NULL,
    disputed INTEGER NOT NULL);
CREATE TABLE nawawi (
    number INTEGER PRIMARY KEY, title TEXT NOT NULL, text TEXT NOT NULL,
    explanation TEXT NOT NULL, hints TEXT NOT NULL, grade TEXT NOT NULL,
    attribution TEXT NOT NULL);
CREATE TABLE tafsir (
    surah INTEGER NOT NULL, ayah INTEGER NOT NULL, text TEXT NOT NULL,
    PRIMARY KEY (surah, ayah)) WITHOUT ROWID;
CREATE TABLE tahara (
    position INTEGER PRIMARY KEY, topic TEXT NOT NULL, title TEXT NOT NULL,
    text TEXT NOT NULL, explanation TEXT NOT NULL, grade TEXT NOT NULL,
    attribution TEXT NOT NULL);
CREATE TABLE hadiths (
    topic TEXT NOT NULL, book TEXT NOT NULL, number INTEGER NOT NULL,
    chapter TEXT NOT NULL, text TEXT NOT NULL, PRIMARY KEY (book, number));
"""


def hadiths(wikitext: str, picks: dict) -> list:
    """(number, chapter, text) of the picked ahadith, copied from the page.

    A hadith is one `[number] ...` line, or starts at a `number - ...` line and
    runs on to the next. Its report is the line holding the picked words. The
    only change is the page's own honorific template, written out as the sign
    it renders to.
    """
    found, seen, chapter, number = {}, set(), None, None
    for line in wikitext.split("\n"):
        line = line.removesuffix("<br>").strip()
        if heading := re.fullmatch(r"===\s*(.+?)\s*===|\d+ - (باب:.+?)\.?", line):
            chapter, number = heading[1] or heading[2], None
            continue
        if entry := re.match(r"\[(\d+)\]\s+\S|(\d+) - ", line):
            number = int(entry[1] or entry[2])
            # A number printed twice keeps its first report.
            if number in seen:
                number = None
            seen.add(number)
        start = picks.get(number)
        if start is None or number in found or start not in line:
            continue
        text = line[line.find(start):].replace("{{صل}}", "\uFDFA")
        if re.search(r"[{}\[\]<>']", text):
            raise ValueError(f"hadith {number}: markup left in the text")
        found[number] = (number, chapter.replace("{{صل}}", "\uFDFA"), text)
    if missing := sorted(set(picks) - set(found)):
        raise ValueError(f"picked ahadith not found on the page: {missing}")
    return [found[n] for n in sorted(found)]


def names_of_allah(section: str) -> list:
    """(name, meaning, disputed) for each of the ninety-nine, as the article
    lists them after al-Walid ibn Muslim.

    Al-Muʿti is the article's addition to the narration and is left out. A `*`
    marks a name the article says some scholars do not accept.
    """
    link = r"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]"
    rows = []
    for line in section.split("\n"):
        if not line.startswith("* "):
            continue
        head, colon, meaning = line[2:].partition(":")
        if not colon:
            raise ValueError(f"name line without a meaning: {line[:60]}")
        meaning = re.sub(r"<ref[^>]*>.*?</ref>|<ref[^>]*/>", "", meaning)
        meaning = re.sub(link, r"\1", meaning).replace("'''", "").strip()
        if re.search(r"[{}\[\]<>]", meaning):
            raise ValueError(f"markup left in a meaning: {meaning[:60]}")
        for shown in re.findall(link, head) or [head]:
            name = shown.replace("'''", "").replace("*", "").strip()
            if name != "الْمُعْطِي":
                rows.append((name, meaning, "*" in shown))
    if len(rows) != 99:
        raise ValueError(f"expected 99 names, found {len(rows)}")
    return rows


def build(root: Path, out: Path) -> dict:
    """Write the database to [out] and return build facts."""
    text_source = pinned(root, TEXT_MANIFEST)
    mushaf_source = pinned(root, MUSHAF_MANIFEST)
    search_source = pinned(root, SEARCH_MANIFEST)
    metadata = pinned(root, META_MANIFEST)
    layout_source = pinned(root, LAYOUT_MANIFEST)
    tajweed_source = pinned(root, TAJWEED_MANIFEST)
    adhkar = pinned(root, ADHKAR_MANIFEST)
    tafsir_source = pinned(root, TAFSIR_MANIFEST)
    nawawi_source = pinned(root, NAWAWI_MANIFEST)
    names_source = pinned(root, NAMES_MANIFEST)
    tahara_source = pinned(root, TAHARA_MANIFEST)
    hadith_sources = [(pinned(root, manifest), topic, book, picks)
                      for manifest, topic, book, picks in HADITH_SOURCES]

    metadata_path = root / metadata["file_identity"]
    _, tanzil = parse_text(root / text_source["file_identity"])
    errors = validate_structure(tanzil, metadata_path)
    if errors:
        raise ValueError("Tanzil text invalid: " + "; ".join(errors[:5]))
    text = {(s, a): t for s, a, t in tanzil}

    def unzip(rel):
        return gzip.decompress((root / rel).read_bytes()).decode("utf-8")

    annotated = keyed(unzip(tajweed_source["text"]["file_identity"]))
    annotations = {(e["surah"], e["ayah"]): e["annotations"]
                   for e in json.loads(unzip(tajweed_source["file_identity"]))}
    shown = mushaf_text(unzip(mushaf_source["file_identity"]))
    if sorted(shown) != sorted(text):
        raise ValueError("mushaf text and Tanzil differ in their ayat")
    words = Words(shown, annotated, annotations)
    lines, pages = assemble_lines(
        json.loads(unzip(layout_source["file_identity"])), words)
    simple = keyed((root / search_source["file_identity"]).read_text("utf-8"))

    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    db = sqlite3.connect(out)
    db.executescript(SCHEMA)

    starts = juz_starts(metadata_path)
    if len(starts) != 30:
        raise ValueError("expected 30 juz")
    quarter_starts = hizb_quarter_starts(metadata_path)
    if len(quarter_starts) != 240:
        raise ValueError("expected 240 hizb quarters")

    if quarter_starts != sorted(set(quarter_starts)):
        raise ValueError("invalid hizb quarter order")
    basmala_plain = simple[(1, 1)]
    for surah, ayah in sorted(text):
        search = simple[(surah, ayah)]
        if ayah == 1 and surah not in (1, 9):
            search = search.removeprefix(basmala_plain + " ")
        juz = sum(1 for start in starts if start <= (surah, ayah))
        hizb_quarter = sum(
            1 for start in quarter_starts if start <= (surah, ayah)
        )
        db.execute("INSERT INTO ayat VALUES (?,?,?,?,?,?,?)",
                   (surah, ayah, pages[(surah, ayah)], juz, hizb_quarter,
                    shown[(surah, ayah)],
                    normalize_search(search)))

    names = surah_metadata(metadata_path)
    db.executemany(
        "INSERT INTO surahs VALUES (?,?,?,?,?)",
        [(s, names[s][0], AYAH_COUNTS[s], pages[(s, 1)], int(names[s][1]))
         for s in sorted(AYAH_COUNTS)])
    db.executemany(
        "INSERT INTO lines VALUES (?,?,?,?,?)",
        [(p, l, kind, surah, json.dumps(entry, ensure_ascii=False, separators=(",", ":")))
         for (p, l), (kind, surah, entry) in sorted(lines.items())])

    blocks = json.loads((root / adhkar["file_identity"]).read_text(encoding="utf-8"))
    edits = json.loads((root / ADHKAR_EDITS).read_text(encoding="utf-8"))
    for category, title, seed, rows in adhkar_sets(blocks, edits):
        db.execute("INSERT INTO adhkar_categories VALUES (?,?,?)",
                   (category, title, seed))
        db.executemany("INSERT INTO adhkar_items VALUES (?,?,?,?,?)",
                       [(ident, category, position, text, count)
                        for position, (ident, text, count) in enumerate(rows, 1)])
    explained = json.loads(unzip(tafsir_source["file_identity"]))["ayat"]
    if sorted((s, a) for s, a, _ in explained) != sorted(text):
        raise ValueError("tafsir does not cover every ayah exactly once")
    db.executemany("INSERT INTO tafsir VALUES (?,?,?)", explained)
    forty = json.loads((root / nawawi_source["file_identity"]).read_text("utf-8"))["hadeeths"]
    if [h["number"] for h in forty] != list(range(1, 43)):
        raise ValueError("the Forty must be 42 hadiths in order")
    db.executemany(
        "INSERT INTO nawawi VALUES (?,?,?,?,?,?,?)",
        [(h["number"], h["title"], h["hadeeth"], h["explanation"],
          json.dumps(h["hints"], ensure_ascii=False), h["grade"], h["attribution"])
         for h in forty])
    cleanliness = json.loads(
        (root / tahara_source["file_identity"]).read_text("utf-8"))["hadeeths"]
    db.executemany(
        "INSERT INTO tahara VALUES (?,?,?,?,?,?,?)",
        [(position, h["topic"], h["title"], h["hadeeth"], h["explanation"],
          h["grade"], h["attribution"])
         for position, h in enumerate(cleanliness, 1)])
    section = (root / names_source["file_identity"]).read_text("utf-8")
    db.executemany(
        "INSERT INTO names VALUES (?,?,?,?)",
        [(n, *row) for n, row in enumerate(names_of_allah(section), 1)])
    for source, topic, book, picks in hadith_sources:
        page = (root / source["file_identity"]).read_text(encoding="utf-8")
        db.executemany("INSERT INTO hadiths VALUES (?,?,?,?,?)",
                       [(topic, book, *row) for row in hadiths(page, picks)])
    db.commit()
    db.execute("VACUUM")
    if db.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
        raise RuntimeError("SQLite integrity check failed")
    db.close()
    return {"retexted": [f"{s}:{a}" for s, a in sorted(text)
                         if text[(s, a)] != annotated[(s, a)]]}


def app_manifest(root: Path, db_path: Path) -> str:
    datasets = []
    for rel in (MUSHAF_MANIFEST, TEXT_MANIFEST, LAYOUT_MANIFEST, TAJWEED_MANIFEST, SEARCH_MANIFEST,
                ADHKAR_MANIFEST, *(source[0] for source in HADITH_SOURCES),
                TAFSIR_MANIFEST, NAWAWI_MANIFEST, NAMES_MANIFEST, TAHARA_MANIFEST,
                MUSHAF_FONT_MANIFEST, FONT_MANIFEST):
        m = json.loads((root / rel).read_text(encoding="utf-8"))
        datasets.append({
            "dataset_id": m["dataset_id"],
            "title": m["title"],
            "review_status": m["review_state"]["status"],
            "attribution": m["license"]["attribution_required"],
            "license": m["license"]["name"],
            "url": m["original_url"],
            "sha256": m["sha256"],
        })
    return json.dumps({
        "manifest_version": 2,
        "db_asset": DB_ASSET,
        "db_sha256": hashlib.sha256(db_path.read_bytes()).hexdigest(),
        "datasets": datasets,
    }, ensure_ascii=False, indent=2) + "\n"


def dump(db_path: Path) -> str:
    con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        return hashlib.sha256("\n".join(con.iterdump()).encode("utf-8")).hexdigest()
    finally:
        con.close()


def check(root: Path, scratch: Path) -> None:
    """The committed database and manifest must match the committed sources."""
    committed = root / DB_ASSET
    pinned(root, FONT_MANIFEST)
    pinned(root, MUSHAF_FONT_MANIFEST)
    build(root, scratch)
    if dump(scratch) != dump(committed):
        raise SystemExit("CHECK FAILED: content.db does not match the sources")
    if (root / MANIFEST_ASSET).read_text(encoding="utf-8") != app_manifest(root, committed):
        raise SystemExit("CHECK FAILED: manifest.json is stale")
    print("OK: content.db and manifest.json match the sources")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    if args.check:
        scratch = ROOT / "build" / "content-check.db"
        check(ROOT, scratch)
        scratch.unlink()
        return
    facts = build(ROOT, ROOT / DB_ASSET)
    (ROOT / MANIFEST_ASSET).write_text(app_manifest(ROOT, ROOT / DB_ASSET), encoding="utf-8")
    print(f"built {DB_ASSET}: {(ROOT / DB_ASSET).stat().st_size:,} bytes")
    for name, keys in facts.items():
        print(f"{name}: {len(keys)} {keys[:20]}")


if __name__ == "__main__":
    main()
