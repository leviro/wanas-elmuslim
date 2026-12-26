# ADR-0002: Offline first, two SQLite databases

- **Status**: accepted
- **Context**: The app must work without a network, and worship habits are private.
- **Decision**: A read-only content database ships inside the APK. A separate
  user database holds bookmarks, reading position, wird, counters, favourites,
  notes and settings. A damaged user database is renamed aside and recreated.
  Other errors are shown and nothing is deleted.
- **Consequences**: No server. Content changes ship as app updates. Upgrades of
  the user schema need a migration and a test.
