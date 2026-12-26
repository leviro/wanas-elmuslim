# ADR-0006: Android identifiers

- **Status**: deferred — owner decision required
- **Context**: Application ID, store listing name, signing key are owner-controlled.
- **Decision**: Use a placeholder application ID for local debug builds only (e.g. `com.wanas.elmuslim.dev`). Final ID, Play listing, and signing key await owner. No keystore minted by agents; debug builds use the auto-generated debug key, never a release key.
- **Consequences**: `applicationId` change later is a breaking store identity change — decide before any upload.