# ADR-0003: Content pipeline and acceptance gate

- **Status**: accepted, updated 2026-12-25
- **Context**: Religious text must be exact source text.
- **Decision**: `tools/content/build_content.py` builds the content database from
  hash-pinned files. Mushaf letters are cross-checked against Tanzil. The app
  opens the database only when every dataset is owner-approved and the file hash
  matches the manifest.
- **Consequences**: A text fix means changing a pinned source and rebuilding.
  Synthetic placeholder content was removed after the owner approved the data
  provisionally.
