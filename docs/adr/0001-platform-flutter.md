# ADR-0001: Platform — Flutter, Android first

- **Status**: accepted (owner decision 2026-12-20)
- **Context**: Private daily companion (Quran reading, flexible wird, verified adhkar). Owner targets Android first (Realme/Redmi device), iOS later.
- **Decision**: Flutter/Dart single codebase. Android release first; iOS deferred, no iOS-specific work in MVP.
- **Consequences**: One UI codebase with RTL-first Arabic design. Dart toolchain required for build/test. Flutter SDK pinned per build (recorded in PROGRESS ledger).