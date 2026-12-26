# Security policy

## Reporting

Use GitHub's private vulnerability reporting on this repository, or contact the
owner privately. Please do not open a public issue for a vulnerability.

## Scope

The app has no server, account or sync. What matters:

- **Content integrity.** A changed database or manifest could alter religious
  text. Sources are pinned by SHA-256, and the app verifies the database hash
  before opening it.
- **Local data.** Reading history and notes stay in the app's private storage.
  Export goes to the clipboard only when the user asks.
- **Location.** Coarse location is read only when the user asks for it, and is
  used on the device to calculate prayer times.

## Automated checks

- **CodeQL** reads the Kotlin, the Python tools and the workflows on every push,
  and weekly.
- **Dependency review** stops a pull request that adds a dependency with a known
  advisory. **OSV-Scanner** checks `pubspec.lock` weekly.
- **Dependabot** proposes updates for pub, Gradle and the actions, which are
  pinned to commits.
- **Secret scanning** with push protection is on for the repository.

Never commit signing keys, keystores or credentials.
