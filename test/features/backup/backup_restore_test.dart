import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/backup/backup_error.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';
import 'package:zero_cart/features/backup/backup_service.dart';
import 'package:zero_cart/features/backup/backup_validator.dart';
import 'package:zero_cart/features/settings/settings_repository.dart';

import '../../support/fake_share_service.dart';

final _exportedAt = DateTime.utc(2026, 11, 9, 12);
const _validator = BackupValidator();

void main() {
  test('restore of the sample fixture re-exports the same bytes', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final service = _service(db);
    final fixtureFile = File(
      'test/features/backup/fixtures/sample_backup.json',
    );

    await service.restore(_validator.validate(fixtureFile.readAsBytesSync()));
    final encoded = encodeBackupJson(await service.buildBackup());
    expect(encoded, fixtureFile.readAsStringSync());
  });

  test('restore of a file without settings writes theme_mode system', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final service = _service(db);
    final root = jsonDecode(
      File('test/features/backup/fixtures/sample_backup.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    (root['data']! as Map<String, dynamic>).remove('settings');

    await service.restore(_validator.validate(utf8.encode(jsonEncode(root))));

    final theme = await (db.select(
      db.appSettings,
    )..where((t) => t.key.equals(SettingsRepository.themeModeKey))).getSingle();
    expect(theme.value, 'system');
  });

  test('restore replaces existing rows instead of merging', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final service = _service(db);
    await db
        .into(db.stores)
        .insert(
          StoresCompanion.insert(
            id: 'old-store',
            name: 'Old',
            colorKey: 'sky',
            createdAt: _exportedAt,
            updatedAt: _exportedAt,
          ),
        );

    final snapshot = _validator.validate(_fixtureBytes());
    await service.restore(snapshot);

    final stores = await db.select(db.stores).get();
    expect(stores.map((s) => s.id), isNot(contains('old-store')));
    expect(stores, hasLength(snapshot.stores.length));
  });

  test('validation failure leaves the database untouched', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db
        .into(db.stores)
        .insert(
          StoresCompanion.insert(
            id: 'keep-me',
            name: 'Keep',
            colorKey: 'lime',
            createdAt: _exportedAt,
            updatedAt: _exportedAt,
          ),
        );
    await db
        .into(db.appSettings)
        .insert(
          AppSettingsCompanion.insert(
            key: SettingsRepository.themeModeKey,
            value: 'light',
          ),
        );

    expect(
      () => _validator.validate(utf8.encode('{not json')),
      throwsA(isA<BackupCorruptError>()),
    );

    final stores = await db.select(db.stores).get();
    expect(stores.single.id, 'keep-me');
    final theme = await db.select(db.appSettings).get();
    expect(theme.single.value, 'light');
  });

  test('forced insert failure rolls back to the previous data', () async {
    final interceptor = _FailOnInsertInterceptor();
    final db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    addTearDown(db.close);
    final service = _service(db);

    await db
        .into(db.stores)
        .insert(
          StoresCompanion.insert(
            id: 'keep-me',
            name: 'Keep',
            colorKey: 'lime',
            createdAt: _exportedAt,
            updatedAt: _exportedAt,
          ),
        );
    await db
        .into(db.appSettings)
        .insert(
          AppSettingsCompanion.insert(
            key: SettingsRepository.themeModeKey,
            value: 'light',
          ),
        );

    interceptor.armed = true;
    interceptor.failOnInsert = 3;
    final snapshot = _validator.validate(_fixtureBytes());

    await expectLater(service.restore(snapshot), throwsA(isA<Exception>()));

    final stores = await db.select(db.stores).get();
    expect(stores, hasLength(1));
    expect(stores.single.id, 'keep-me');
    expect(stores.single.name, 'Keep');
    final theme = await db.select(db.appSettings).get();
    expect(theme.single.value, 'light');
    expect(await db.select(db.shoppingLists).get(), isEmpty);
  });
}

List<int> _fixtureBytes() {
  return File('test/features/backup/fixtures/sample_backup.json')
      .readAsBytesSync();
}

BackupService _service(AppDatabase db) {
  return BackupService(
    database: db,
    now: () => _exportedAt,
    shareEdge: FakeShareService(),
    readAppVersion: () async => '0.1.0',
    getTempDirectory: () async => Directory.systemTemp,
  );
}

class _FailOnInsertInterceptor extends QueryInterceptor {
  bool armed = false;
  int failOnInsert = 1;
  int _inserts = 0;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (armed) {
      _inserts += 1;
      if (_inserts >= failOnInsert) {
        throw Exception('injected insert failure');
      }
    }
    return executor.runInsert(statement, args);
  }
}
