# ADR-0004: Privacy

- **Status**: accepted
- **Context**: Worship habits are sensitive. Owner decision: private app, no account, no cloud sync by default.
- **Decision**:
  - No account, no cloud sync, no server. All state local.
  - No telemetry collecting worship, reading habits, device location, or anything sensitive. If crash reporting is ever added, it excludes content and habit data and is opt-in.
  - Local notifications only with explicit opt-in + OS permission handling.
  - Data export/delete is a user-controlled settings feature (plain files, no lock-in).
  - Gamification: supportive, private. No religious ranking, no guilt streaks, no public leaderboard, no penalty for missed days.
- **Consequences**: Settings screen must expose export/delete prominently. No analytics SDKs in pubspec without owner sign-off.