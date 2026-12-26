# ADR-0007: iOS later

- **Status**: accepted (deferred)
- **Context**: Owner: Android first, iOS later.
- **Decision**: No iOS-specific dependencies or configuration in MVP. Flutter codebase keeps iOS-portable patterns (no Android-only plugins in core features). iOS toolchain/signing untouched.
- **Consequences**: When iOS starts: re-verify content rights per platform store rules, Apple developer identity is owner-controlled.