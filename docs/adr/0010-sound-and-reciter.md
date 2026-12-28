# ADR-0010: Sound levels and the reciter's voice

- **Status**: accepted (2026-12-28)
- **Context**: Alerts and the floating dhikr make sound on their own. The owner
  tried them on a phone.
- **Decision**:
  - The floating dhikr has two switches, screen and voice. With the window up,
    the voice says the written words; alone, any recorded phrase. The user
    chooses a phone that is open, locked or either.
  - It follows the notification volume, or the media volume if chosen. Silent,
    vibrate, Do Not Disturb, calls and the adhan mute it on both.
  - Every "try" button plays at 60% of its volume, whatever is set.
  - The adhan and iqama fade in over 3 seconds. The Fajr challenge keeps 30.
  - Sealing raises the dhikr phrases to about -11 LUFS.
  - The reciter's recordings are never in this repository. Release builds take
    them from a private one ([licence](../adhan-recording-license.md)).
  - A recording is named after the author its source gives. No name is made up.
- **Consequences**: The private assets must match the local recordings before a
  release, or the build fails or ships old audio.
