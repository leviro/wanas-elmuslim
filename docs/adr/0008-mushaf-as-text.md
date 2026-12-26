# ADR-0008: Two mushaf views

- **Status**: accepted, updated 2026-12-26
- **Context**: Readers expect the printed Madani page, and also want tajweed
  colours. Sources must permit bundling without a separate request.
- **Decision**: The main view shows the King Fahd Complex's official 1441 AH
  plates as images, bundled from a local build. The tajweed view draws Tanzil text
  with Amiri Quran on the same 15 lines, coloured from the cpfair annotations.
  A verse list is the third view.
- **Consequences**: The official view matches print exactly, has no colours and
  adds about 62 MB. The tajweed view works offline from the first
  run; its letter shapes differ from the printed mushaf.
