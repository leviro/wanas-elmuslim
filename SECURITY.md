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

Never commit signing keys, keystores or credentials.
