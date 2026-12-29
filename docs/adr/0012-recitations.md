# ADR-0012: Recitations on demand

- **Status**: accepted (2026-12-29), widens [ADR-0011](0011-network-features.md)
- **Context**: Audio is too large to ship. The owner wants the user to choose
  what to download: an ayah, a surah, a page, a juz or the whole Quran.
- **Decision**:
  - Four reciters from MP3Quran, copied to the project's own storage.
  - One file per surah on the server and an index of ayah byte ranges, so no
    file per ayah is stored there. The phone keeps one file per ayah.
  - Nothing is downloaded until the user asks. Nothing identifying them is sent.
- **Consequences**: Replacing a surah file needs a new index. The privacy pages
  name the storage.
