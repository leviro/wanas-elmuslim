# ADR-0009: Prayer times are calculated on the device

- **Status**: accepted
- **Context**: A prayer-time API could disappear or be unreachable.
- **Decision**: Use the `adhan_dart` library (MIT). The Aladhan API is used only
  to produce reference values for tests.
- **Consequences**: Works offline for any coordinates. Official local timetables
  can differ by a few minutes.
