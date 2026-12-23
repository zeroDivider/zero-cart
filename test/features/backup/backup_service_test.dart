import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';
import 'package:zero_cart/features/backup/backup_service.dart';
import 'package:zero_cart/features/settings/settings_repository.dart';

import '../../support/fake_share_service.dart';

const _origin = Rect.fromLTWH(0, 0, 48, 48);
final _exportedAt = DateTime.utc(2026, 11, 9, 12);

void main() {
  late AppDatabase db;
  late FakeShareService share;
  late Directory tempDir;
  late BackupService service;

  setUp(() async {
    db = AppDatabase.memory();
    share = FakeShareService();
    tempDir = await Directory.systemTemp.createTemp('zero-cart-backup-');
    service = BackupService(
      database: db,
      now: () => _exportedAt,
      shareEdge: share,
      readAppVersion: () async => '0.1.0',
      getTempDirectory: () async => tempDir,
    );
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('empty database exports valid structure and system theme', () async {
    final backup = await service.buildBackup();
    final data = backup['data']! as Map<String, Object?>;

    expect(backup['format'], backupFormatId);
    expect(backup['schemaVersion'], backupSchemaVersion);
    expect(backup['appVersion'], '0.1.0');
    expect(backup['exportedAt'], '2026-11-09T12:00:00.000Z');
    expect(data['settings'], {'themeMode': 'system'});
    expect(data['stores'], isEmpty);
    expect(data['lists'], isEmpty);
    expect(data['items'], isEmpty);
    expect(data['inboxItems'], isEmpty);
    expect(data['wishlistItems'], isEmpty);
  });

  test(
    'sample database export equals the committed fixture byte for byte',
    () async {
      await _seedSampleDatabase(db);

      final encoded = encodeBackupJson(await service.buildBackup());
      final fixture = File('test/features/backup/fixtures/sample_backup.json')
          .readAsStringSync();

      expect(encoded, fixture);
      expect(utf8.encode(encoded), utf8.encode(fixture));
      expect(encoded.contains('\uFEFF'), isFalse);
    },
  );

  test(
    'export includes archived rows, purchased items and null optionals',
    () async {
      await _seedSampleDatabase(db);
      final data =
          (await service.buildBackup())['data']! as Map<String, Object?>;
      final stores = data['stores']! as List<Object?>;
      final lists = data['lists']! as List<Object?>;
      final items = data['items']! as List<Object?>;

      expect(
        stores.map((row) => (row! as Map<String, Object?>)['archivedAt']),
        contains('2026-11-05T10:00:00.000Z'),
      );
      expect(
        lists.map((row) => (row! as Map<String, Object?>)['archiveReason']),
        containsAll(<String?>['manual', 'finished']),
      );
      expect(
        items.map((row) => (row! as Map<String, Object?>)['isPurchased']),
        contains(true),
      );
      expect(
        (stores.first! as Map<String, Object?>).containsKey('note'),
        isTrue,
      );
      expect(data['inboxItems'], isNotEmpty);
      expect(data['wishlistItems'], isNotEmpty);
      expect((data['settings']! as Map<String, Object?>)['themeMode'], 'dark');
    },
  );

  test('exportToFile writes the named temp file then shares it', () async {
    await service.exportToFile(sharePositionOrigin: _origin);

    final expectedName = backupFileName(_exportedAt);
    final file = File('${tempDir.path}/$expectedName');
    expect(file.existsSync(), isTrue);
    expect(
      file.readAsStringSync(),
      encodeBackupJson(await service.buildBackup()),
    );
    expect(share.fileCalls, hasLength(1));
    expect(share.fileCalls.single.path, file.path);
    expect(share.fileCalls.single.mimeType, backupMimeType);
    expect(share.fileCalls.single.sharePositionOrigin, _origin);
    expect(share.calls, isEmpty);
  });

  test('share failure happens only after a complete file is written', () async {
    share.errorToThrow = StateError('share failed');

    await expectLater(
      service.exportToFile(sharePositionOrigin: _origin),
      throwsA(isA<StateError>()),
    );

    final file = File('${tempDir.path}/${backupFileName(_exportedAt)}');
    expect(file.existsSync(), isTrue);
    expect(jsonDecode(file.readAsStringSync()), isA<Map<String, Object?>>());
    expect(share.fileCalls, isEmpty);
  });

  test('temp directory failure does not share a file', () async {
    service = BackupService(
      database: db,
      now: () => _exportedAt,
      shareEdge: share,
      readAppVersion: () async => '0.1.0',
      getTempDirectory: () async => throw StateError('no temp dir'),
    );

    await expectLater(
      service.exportToFile(sharePositionOrigin: _origin),
      throwsA(isA<StateError>()),
    );
    expect(share.fileCalls, isEmpty);
  });
}

Future<void> _seedSampleDatabase(AppDatabase db) async {
  await db
      .into(db.stores)
      .insert(
        StoresCompanion.insert(
          id: 's-2',
          name: 'Bakery',
          colorKey: 'grape',
          address: const Value(null),
          note: const Value('Closed Mondays'),
          archivedAt: Value(DateTime.utc(2026, 11, 5, 10)),
          createdAt: DateTime.utc(2026, 11, 1, 7),
          updatedAt: DateTime.utc(2026, 11, 5, 10),
        ),
      );
  await db
      .into(db.stores)
      .insert(
        StoresCompanion.insert(
          id: 's-1',
          name: 'Lidl',
          colorKey: 'lime',
          address: const Value('Main Street 12'),
          note: const Value(null),
          createdAt: DateTime.utc(2026, 11, 1, 8),
          updatedAt: DateTime.utc(2026, 11, 1, 8),
        ),
      );

  await db
      .into(db.shoppingLists)
      .insert(
        ShoppingListsCompanion.insert(
          id: 'l-2',
          storeId: 's-1',
          name: 'Weekend groceries',
          createdAt: DateTime.utc(2026, 11, 1, 9),
          updatedAt: DateTime.utc(2026, 11, 2, 9),
        ),
      );
  await db
      .into(db.shoppingLists)
      .insert(
        ShoppingListsCompanion.insert(
          id: 'l-1',
          storeId: 's-1',
          name: 'Morning run',
          createdAt: DateTime.utc(2026, 11, 1, 8, 5),
          updatedAt: DateTime.utc(2026, 11, 1, 8, 5),
        ),
      );
  await db
      .into(db.shoppingLists)
      .insert(
        ShoppingListsCompanion.insert(
          id: 'l-3',
          storeId: 's-1',
          name: 'Archived trip',
          archivedAt: Value(DateTime.utc(2026, 11, 4, 18)),
          archiveReason: const Value('finished'),
          createdAt: DateTime.utc(2026, 11, 3, 8),
          updatedAt: DateTime.utc(2026, 11, 4, 18),
        ),
      );
  await db
      .into(db.shoppingLists)
      .insert(
        ShoppingListsCompanion.insert(
          id: 'l-4',
          storeId: 's-2',
          name: 'Old bakery list',
          archivedAt: Value(DateTime.utc(2026, 11, 5, 9)),
          archiveReason: const Value('manual'),
          createdAt: DateTime.utc(2026, 11, 1, 7, 30),
          updatedAt: DateTime.utc(2026, 11, 5, 9),
        ),
      );

  await db
      .into(db.listItems)
      .insert(
        ListItemsCompanion.insert(
          id: 'i-2',
          listId: 'l-2',
          title: 'Bread',
          description: const Value(null),
          isPurchased: const Value(true),
          position: 1,
          createdAt: DateTime.utc(2026, 11, 1, 9, 10),
          updatedAt: DateTime.utc(2026, 11, 2, 9),
        ),
      );
  await db
      .into(db.listItems)
      .insert(
        ListItemsCompanion.insert(
          id: 'i-1',
          listId: 'l-1',
          title: 'Milk',
          description: const Value('2L, lactose-free'),
          isPurchased: const Value(false),
          position: 1,
          createdAt: DateTime.utc(2026, 11, 1, 8, 6),
          updatedAt: DateTime.utc(2026, 11, 1, 8, 6),
        ),
      );
  await db
      .into(db.listItems)
      .insert(
        ListItemsCompanion.insert(
          id: 'i-3',
          listId: 'l-3',
          title: 'Butter',
          isPurchased: const Value(true),
          position: 1,
          createdAt: DateTime.utc(2026, 11, 3, 8, 10),
          updatedAt: DateTime.utc(2026, 11, 4, 18),
        ),
      );

  await db
      .into(db.inboxItems)
      .insert(
        InboxItemsCompanion.insert(
          id: 'x-1',
          title: 'Dishwasher tablets',
          description: const Value(null),
          createdAt: DateTime.utc(2026, 11, 3, 18),
          updatedAt: DateTime.utc(2026, 11, 3, 18),
        ),
      );
  await db
      .into(db.wishlistItems)
      .insert(
        WishlistItemsCompanion.insert(
          id: 'w-1',
          storeId: 's-2',
          title: 'Electric toothbrush heads',
          description: const Value(null),
          createdAt: DateTime.utc(2026, 11, 4, 10),
          updatedAt: DateTime.utc(2026, 11, 4, 10),
        ),
      );
  await db
      .into(db.appSettings)
      .insert(
        AppSettingsCompanion.insert(
          key: SettingsRepository.themeModeKey,
          value: 'dark',
        ),
      );
}
