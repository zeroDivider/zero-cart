import 'package:flutter_test/flutter_test.dart';
import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';

void main() {
  test('formatBackupTimestamp always uses UTC milliseconds and Z', () {
    expect(
      formatBackupTimestamp(DateTime.utc(2026, 11, 9, 12)),
      '2026-11-09T12:00:00.000Z',
    );
    expect(
      formatBackupTimestamp(DateTime.utc(2026, 11, 9, 12, 0, 0, 7)),
      '2026-11-09T12:00:00.007Z',
    );
    final local = DateTime(2026, 11, 9, 13);
    expect(formatBackupTimestamp(local), formatBackupTimestamp(local.toUtc()));
    expect(formatBackupTimestamp(local).endsWith('Z'), isTrue);
  });

  test('backupFileName uses UTC date and minute', () {
    expect(
      backupFileName(DateTime.utc(2026, 11, 9, 12, 5)),
      'zero-cart-backup-20261109-1205.json',
    );
  });

  test('absent or unknown theme_mode exports as system', () {
    final absent = buildBackupMap(
      appVersion: '0.1.0',
      exportedAt: DateTime.utc(2026, 11, 9, 12),
      stores: const [],
      lists: const [],
      items: const [],
      inboxItems: const [],
      wishlistItems: const [],
      storedThemeMode: null,
    );
    final unknown = buildBackupMap(
      appVersion: '0.1.0',
      exportedAt: DateTime.utc(2026, 11, 9, 12),
      stores: const [],
      lists: const [],
      items: const [],
      inboxItems: const [],
      wishlistItems: const [],
      storedThemeMode: 'neon',
    );

    expect((absent['data']! as Map<String, Object?>)['settings'], {
      'themeMode': 'system',
    });
    expect((unknown['data']! as Map<String, Object?>)['settings'], {
      'themeMode': 'system',
    });
  });

  test('collections sort by createdAt then id; items follow list order', () {
    final laterStore = Store(
      id: 's-b',
      name: 'Later',
      colorKey: 'sky',
      createdAt: DateTime.utc(2026, 11, 2),
      updatedAt: DateTime.utc(2026, 11, 2),
    );
    final earlierStore = Store(
      id: 's-a',
      name: 'Earlier',
      colorKey: 'lime',
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    );
    final laterList = ShoppingList(
      id: 'l-b',
      storeId: 's-a',
      name: 'Later list',
      createdAt: DateTime.utc(2026, 11, 3),
      updatedAt: DateTime.utc(2026, 11, 3),
    );
    final earlierList = ShoppingList(
      id: 'l-a',
      storeId: 's-a',
      name: 'Earlier list',
      createdAt: DateTime.utc(2026, 11, 2),
      updatedAt: DateTime.utc(2026, 11, 2),
    );
    final itemOnLaterList = ListItem(
      id: 'i-later',
      listId: 'l-b',
      title: 'On later list',
      isPurchased: false,
      position: 1,
      createdAt: DateTime.utc(2026, 11, 3, 1),
      updatedAt: DateTime.utc(2026, 11, 3, 1),
    );
    final itemOnEarlierList = ListItem(
      id: 'i-earlier',
      listId: 'l-a',
      title: 'On earlier list',
      isPurchased: true,
      position: 2,
      createdAt: DateTime.utc(2026, 11, 2, 1),
      updatedAt: DateTime.utc(2026, 11, 2, 1),
    );

    final backup = buildBackupMap(
      appVersion: '0.1.0',
      exportedAt: DateTime.utc(2026, 11, 9, 12),
      stores: [laterStore, earlierStore],
      lists: [laterList, earlierList],
      items: [itemOnLaterList, itemOnEarlierList],
      inboxItems: const [],
      wishlistItems: const [],
      storedThemeMode: 'dark',
    );

    final data = backup['data']! as Map<String, Object?>;
    expect(
      (data['stores']! as List<Object?>).map(
        (row) => (row! as Map<String, Object?>)['id'],
      ),
      ['s-a', 's-b'],
    );
    expect(
      (data['lists']! as List<Object?>).map(
        (row) => (row! as Map<String, Object?>)['id'],
      ),
      ['l-a', 'l-b'],
    );
    expect(
      (data['items']! as List<Object?>).map(
        (row) => (row! as Map<String, Object?>)['id'],
      ),
      ['i-earlier', 'i-later'],
    );
    expect((data['settings']! as Map<String, Object?>)['themeMode'], 'dark');
  });

  test('encodeBackupJson is pretty-printed with a trailing newline', () {
    final encoded = encodeBackupJson(<String, Object?>{
      'format': backupFormatId,
      'schemaVersion': backupSchemaVersion,
    });
    expect(encoded.startsWith('{\n  "format"'), isTrue);
    expect(encoded.endsWith('\n'), isTrue);
    expect(encoded.contains('\r'), isFalse);
  });
}
