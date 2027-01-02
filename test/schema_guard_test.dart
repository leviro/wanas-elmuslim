/// Fails when the user database schema changes without a migration: a new
/// [UserStore.schemaVersion] and a step in `_upgrade`. See AGENTS.md.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wanasmuslim/data/user_store.dart';

/// Schema version to the hash of the schema it creates. Add a line for a new
/// version; never edit the line of a released one.
const _schemas = {
  7: '2a8376ea02b17ac97b6abbc8921ab992e3a4059ce968e79261cfe3ee382f0d60',
};

void main() {
  setUpAll(sqfliteFfiInit);

  test('the schema only changes with a new schemaVersion', () async {
    final temp = await Directory.systemTemp.createTemp('wanas_schema');
    addTearDown(() => temp.delete(recursive: true));
    final path = '${temp.path}/user.db';
    await (await UserStore.open(path, factory: databaseFactoryFfi)).close();

    final db = await databaseFactoryFfi.openDatabase(path);
    final rows = await db.rawQuery(
      'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL ORDER BY name',
    );
    await db.close();
    final hash = sha256
        .convert(utf8.encode(rows.map((r) => r['sql']).join('\n')))
        .toString();

    expect(
      hash,
      _schemas[UserStore.schemaVersion],
      reason:
          'Schema changed. Raise schemaVersion, migrate existing data in '
          '_upgrade, test that migration, then record the new hash here.',
    );
  });
}
