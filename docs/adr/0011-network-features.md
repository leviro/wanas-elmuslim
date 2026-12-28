# ADR-0011: Two features that use the network

- **Status**: accepted (2026-12-28), narrows [ADR-0004](0004-privacy.md)
- **Context**: A mistake in religious text must reach the developer. The owner
  asked for nearby mosques inside the app.
- **Decision**:
  - A report is sent only when the user presses send: the message, what was on
    screen, a reference to it and the app version.
  - Nearby mosques come from Google Places with the owner's key. The position
    goes to Google only when the list is opened. Without a key, the button
    opens the maps app.
  - No worship habits, names or history leave the phone.
- **Consequences**: The privacy pages say both. The report server keeps only
  these fields.
