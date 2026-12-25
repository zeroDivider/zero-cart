import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zero_cart/features/backup/backup_error.dart';
import 'package:zero_cart/features/backup/backup_validator.dart';

const _validator = BackupValidator();

void main() {
  test('sample fixture validates and keeps every collection', () {
    final snapshot = _validator.validate(_fixtureBytes());

    expect(snapshot.themeMode, 'dark');
    expect(snapshot.stores, hasLength(2));
    expect(snapshot.lists, hasLength(4));
    expect(snapshot.items, hasLength(3));
    expect(snapshot.inboxItems, hasLength(1));
    expect(snapshot.wishlistItems, hasLength(1));
    expect(snapshot.stores.map((s) => s.id), containsAll(['s-1', 's-2']));
  });

  test('missing settings restores the default theme', () {
    final root = _fixtureMap();
    (root['data']! as Map<String, dynamic>).remove('settings');

    final snapshot = _validator.validate(_encode(root));
    expect(snapshot.themeMode, 'system');
  });

  test('unknown extra row fields are ignored', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores.first as Map<String, dynamic>)['futureField'] = 'ignored';

    final snapshot = _validator.validate(_encode(root));
    expect(snapshot.stores, hasLength(2));
  });

  test('duplicate positions are accepted', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['items']! as List<dynamic>;
    (items[1] as Map<String, dynamic>)['position'] = 1;

    final snapshot = _validator.validate(_encode(root));
    expect(snapshot.items.map((item) => item.position), everyElement(1));
  });

  test('oversized file is tooLarge', () {
    final bytes = List<int>.filled(backupMaxBytes + 1, 0x20);
    expect(
      () => _validator.validate(bytes),
      throwsA(isA<BackupTooLargeError>()),
    );
  });

  test('invalid utf-8 is corrupt', () {
    expect(
      () => _validator.validate(const [0xFF, 0xFE, 0xFD]),
      throwsA(isA<BackupCorruptError>()),
    );
  });

  test('utf-8 bom is corrupt', () {
    final bytes = <int>[0xEF, 0xBB, 0xBF, ..._fixtureBytes()];
    expect(
      () => _validator.validate(bytes),
      throwsA(isA<BackupCorruptError>()),
    );
  });

  test('corrupted json is corrupt', () {
    expect(
      () => _validator.validate(utf8.encode('{not json')),
      throwsA(isA<BackupCorruptError>()),
    );
  });

  test('json root that is not an object is corrupt', () {
    expect(
      () => _validator.validate(utf8.encode('[]')),
      throwsA(isA<BackupCorruptError>()),
    );
  });

  test('truncated file is corrupt', () {
    final truncated = utf8.encode(
      File('test/features/backup/fixtures/sample_backup.json')
          .readAsStringSync()
          .substring(0, 40),
    );
    expect(
      () => _validator.validate(truncated),
      throwsA(isA<BackupCorruptError>()),
    );
  });

  test('wrong format id is wrongFormat', () {
    final root = _fixtureMap()..['format'] = 'other-app';
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupWrongFormatError>()),
    );
  });

  test('missing format id is wrongFormat', () {
    final root = _fixtureMap()..remove('format');
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupWrongFormatError>()),
    );
  });

  test('newer schemaVersion is incompatibleVersion', () {
    final root = _fixtureMap()..['schemaVersion'] = 2;
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupIncompatibleVersionError>()),
    );
  });

  test('older schemaVersion with an empty upgrader chain is incompatible', () {
    final root = _fixtureMap()..['schemaVersion'] = 0;
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupIncompatibleVersionError>()),
    );
  });

  test('missing schemaVersion is invalid', () {
    final root = _fixtureMap()..remove('schemaVersion');
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.path,
          'path',
          'schemaVersion',
        ),
      ),
    );
  });

  test('non-integer schemaVersion is invalid', () {
    final root = _fixtureMap()..['schemaVersion'] = 1.5;
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.path,
          'path',
          'schemaVersion',
        ),
      ),
    );
  });

  test('missing foreign key is invalid', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['items']! as List<dynamic>;
    (items.first as Map<String, dynamic>)['listId'] = 'missing-list';

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.path,
          'path',
          'data.items[0].listId',
        ),
      ),
    );
  });

  test('duplicate id is invalid', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores[1] as Map<String, dynamic>)['id'] =
        (stores[0] as Map<String, dynamic>)['id'];

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.reason,
          'reason',
          'duplicate id',
        ),
      ),
    );
  });

  test('bad enum is invalid', () {
    final root = _fixtureMap();
    final lists =
        (root['data']! as Map<String, dynamic>)['lists']! as List<dynamic>;
    (lists.first as Map<String, dynamic>)['archiveReason'] = 'deleted';

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('whitespace-only store name is invalid', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores.first as Map<String, dynamic>)['name'] = '   ';
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('over-length text is invalid', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores.first as Map<String, dynamic>)['name'] = 'x' * 41;

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.path,
          'path',
          'data.stores[0].name',
        ),
      ),
    );
  });

  test('unknown colour key is invalid', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores.first as Map<String, dynamic>)['colorKey'] = 'pink';

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.path,
          'path',
          'data.stores[0].colorKey',
        ),
      ),
    );
  });

  test('inconsistent archive fields are invalid', () {
    final root = _fixtureMap();
    final lists =
        (root['data']! as Map<String, dynamic>)['lists']! as List<dynamic>;
    final archived = lists.first as Map<String, dynamic>;
    archived['archiveReason'] = null;

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('unknown themeMode is invalid', () {
    final root = _fixtureMap();
    ((root['data']! as Map<String, dynamic>)['settings']!
            as Map<String, dynamic>)['themeMode'] =
        'sepia';

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having(
          (e) => e.path,
          'path',
          'data.settings.themeMode',
        ),
      ),
    );
  });

  test('missing data collections are invalid', () {
    final root = _fixtureMap();
    (root['data']! as Map<String, dynamic>).remove('stores');
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(
        isA<BackupInvalidError>().having((e) => e.path, 'path', 'data.stores'),
      ),
    );
  });

  test('empty or overlong id is invalid', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores.first as Map<String, dynamic>)['id'] = 'x' * 65;
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('list with unknown store is invalid', () {
    final root = _fixtureMap();
    final lists =
        (root['data']! as Map<String, dynamic>)['lists']! as List<dynamic>;
    (lists.first as Map<String, dynamic>)['storeId'] = 'missing-store';
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('wishlist item with unknown store is invalid', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['wishlistItems']!
            as List<dynamic>;
    (items.first as Map<String, dynamic>)['storeId'] = 'missing-store';
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('over-length inbox title is invalid', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['inboxItems']! as List<dynamic>;
    (items.first as Map<String, dynamic>)['title'] = 'x' * 51;
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('empty description is invalid', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['items']! as List<dynamic>;
    (items.first as Map<String, dynamic>)['description'] = '';
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('non-boolean isPurchased is invalid', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['items']! as List<dynamic>;
    (items.first as Map<String, dynamic>)['isPurchased'] = 1;
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('unparseable timestamp is invalid', () {
    final root = _fixtureMap();
    final stores =
        (root['data']! as Map<String, dynamic>)['stores']! as List<dynamic>;
    (stores.first as Map<String, dynamic>)['createdAt'] = 'yesterday';
    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('position below 1 is invalid', () {
    final root = _fixtureMap();
    final items =
        (root['data']! as Map<String, dynamic>)['items']! as List<dynamic>;
    (items.first as Map<String, dynamic>)['position'] = 0;

    expect(
      () => _validator.validate(_encode(root)),
      throwsA(isA<BackupInvalidError>()),
    );
  });

  test('every BackupError exposes a user-readable reason', () {
    const errors = <BackupError>[
      BackupTooLargeError(),
      BackupCorruptError(),
      BackupWrongFormatError(),
      BackupIncompatibleVersionError(),
      BackupInvalidError('data.stores[0].name', 'too long'),
    ];
    for (final error in errors) {
      expect(error.userReadableReason, isNotEmpty);
    }
    expect(
      const BackupInvalidError(
        'data.stores[0].name',
        'too long',
      ).userReadableReason,
      contains('data.stores[0].name'),
    );
  });
}

List<int> _fixtureBytes() {
  return File('test/features/backup/fixtures/sample_backup.json')
      .readAsBytesSync();
}

Map<String, dynamic> _fixtureMap() {
  return jsonDecode(
    File('test/features/backup/fixtures/sample_backup.json').readAsStringSync(),
  ) as Map<String, dynamic>;
}

List<int> _encode(Map<String, dynamic> root) => utf8.encode(jsonEncode(root));
