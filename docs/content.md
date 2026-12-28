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
| Wikisource ahadith (Bukhari, Muslim) | `content/sources/hadith/` | Prayer and dhikr encouragement |
| التفسير الميسر, QuranEnc V1.0.1 | `content/sources/tafsir/` | Tafsir of an ayah |
| Forty of al-Nawawi, HadeethEnc | `content/sources/nawawi/` | The Forty and its explanations |
| Purification hadiths, HadeethEnc | `content/sources/tahara/` | Washing and what follows menstruation |
| Names of Allah, Arabic Wikipedia | `content/sources/names/` | The ninety-nine names |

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

## Reporting mistakes

To report a mistake, use the flag on a dhikr or a hadith. The report reaches the
developer's Telegram and is kept by the server (the `levix-ui` site, route
`/api/wanas/report`).

## Open questions

- **Adhkar references.** The source gives no book, grading or reference per
  item.
- **Adhkar counts.** Some counts in the source disagree with their own text; see
  [adhkar-flags.md](adhkar-flags.md) for those fixed and those left.
- **Morning and evening** adhkar are one block in the source. The app cuts it in
  two, and builds the evening wording from the source's bracketed notes
  (`content/edits/adhkar.json`). The owner has not reviewed the two sets yet.
- **Tajweed colouring.** The annotations follow an older Tanzil text and are
  carried across letter by letter. Colouring keeps each shaped glyph intact. Heavy letters follow a fixed
  rule. The rules for ر and the name of Allah are pending.
