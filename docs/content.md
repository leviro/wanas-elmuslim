# Content: sources, pipeline and review

## Sources

| Data | Pinned file | Used for |
| --- | --- | --- |
| Tanzil Uthmani 1.1 | `content/sources/quran-uthmani-tanzil-v1.1.txt` | Every Quran word shown as text |
| Tanzil Simple Clean | `content/sources/quran-simple-clean-tanzil.txt` | Search index only |
| Tanzil metadata | `content/sources/quran-data-tanzil-metadata-v1.0.xml` | Surah names and juz |
| 1441 AH line boundaries | `content/sources/layout/madani-1441-lines.json.gz` | Which words are on which line |
| cpfair tajweed | `content/sources/tajweed/` | Colours |
| King Fahd Complex page plates | `content/sources/*.zip` (not committed) | Images for local app builds |
| rn0x adhkar | `content/sources/adhkar/adhkar-rn0x.json` | Adhkar |

Each has a manifest in `content/manifests/`.

## Content database

```bash
python3 tools/content/build_content.py
```

The build refuses to run unless every source matches the hash in its manifest.
It then proves that:

- the line layout closes ayat 1:1 to 114:6 once, in order;
- every ayah has exactly as many words in the layout as in the Tanzil text;
- every page has 15 lines, and pages 1 and 2 have 8.

The tests also check that joining the words shown for each ayah gives the
Tanzil text exactly. `--check` compares the committed database with a fresh
build.

## Page images

```bash
python3 tools/pages/build_pages.py
```

Needs the official zip from
<https://qurancomplex.gov.sa/files/downloads/1441-mushaf-hafs-ai.zip> in
`content/sources/` (its hash is pinned), poppler, Pillow and numpy. Every ayah
medallion must sit on the line the layout gives it, on every page from 3 to 604.

The images are copied into `assets/pages/official/`, which is not committed. An
app built from a checkout without them shows the tajweed page instead.
How the pages will be delivered in production is not decided yet.

## Review status

Approved provisionally by the owner on 2026-12-25, pending review inside the
app. There is no independent scholarly review.

While reviewing, long-press an ayah and choose the note action, or use the note
button on a dhikr. Notes are listed in Settings and can be copied out.

## Open questions

- **Adhkar references.** The source gives no book, grading or reference per
  item.
- **Adhkar counts.** Counts are shown as the source states them. Some disagree
  with the wording of their own text; see [adhkar-flags.md](adhkar-flags.md).
- **Morning and evening** adhkar are one combined category in the source.
- **Tajweed colouring.** The annotations follow an older Tanzil text and are
  carried across letter by letter. Colouring keeps each shaped glyph intact. Heavy letters follow a fixed
  rule. The rules for ر and the name of Allah are pending.
