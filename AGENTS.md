# Rules for coding agents

Read [CONTRIBUTING.md](CONTRIBUTING.md) first. It applies to agents too.

## Database changes need a migration

The user's data lives only on their phone (`lib/data/user_store.dart`). A change
that loses it cannot be undone.

- Never change a table, column or index without all of: a higher
  `UserStore.schemaVersion`, a step in `_upgrade` that keeps existing data, and a
  test that opens a database of the previous version.
- Never drop or rewrite user data outside such a migration.
- `test/schema_guard_test.dart` fails on a schema change with no new version.
  Do not edit a released version's hash to silence it.
- Every pull request states in its **Database** section either "No schema or
  data changes", or the old and new version, what the migration does, and the
  test that covers it.
- Do not edit `assets/content/content.db` by hand. Rebuild it with
  `tools/content/`.
