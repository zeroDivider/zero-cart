part of 'backup_validator.dart';

bool _hasUtf8Bom(List<int> bytes) {
  return bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF;
}

BackupSnapshot _validateCurrent(Map<String, Object?> root) {
  final data = _requireObject(root['data'], 'data');
  final themeMode = _readThemeMode(data['settings']);
  final stores = _readStores(data['stores']);
  final storeIds = {for (final store in stores) store.id};
  final lists = _readLists(data['lists'], storeIds);
  final listIds = {for (final list in lists) list.id};
  final items = _readItems(data['items'], listIds);
  final inboxItems = _readInbox(data['inboxItems']);
  final wishlistItems = _readWishlist(data['wishlistItems'], storeIds);
  return BackupSnapshot(
    themeMode: themeMode,
    stores: stores,
    lists: lists,
    items: items,
    inboxItems: inboxItems,
    wishlistItems: wishlistItems,
  );
}

String _readThemeMode(Object? settings) {
  if (settings == null) {
    return 'system';
  }
  final map = _requireObject(settings, 'data.settings');
  final themeMode = map['themeMode'];
  if (themeMode is! String || !_themeModes.contains(themeMode)) {
    throw const BackupInvalidError(
      'data.settings.themeMode',
      'must be system, light or dark',
    );
  }
  return themeMode;
}

List<BackupStore> _readStores(Object? raw) {
  final rows = _requireArray(raw, 'data.stores');
  final ids = <String>{};
  final stores = <BackupStore>[];
  for (var i = 0; i < rows.length; i++) {
    final path = 'data.stores[$i]';
    final row = _requireObject(rows[i], path);
    final id = _readId(row['id'], '$path.id', ids);
    stores.add(
      BackupStore(
        id: id,
        name: _readTrimmedText(row['name'], '$path.name', maxStoreNameLength),
        colorKey: _readColorKey(row['colorKey'], '$path.colorKey'),
        address: _readNullableString(row['address'], '$path.address'),
        note: _readNullableString(row['note'], '$path.note'),
        archivedAt: _readNullableTimestamp(
          row['archivedAt'],
          '$path.archivedAt',
        ),
        createdAt: _readTimestamp(row['createdAt'], '$path.createdAt'),
        updatedAt: _readTimestamp(row['updatedAt'], '$path.updatedAt'),
      ),
    );
  }
  return stores;
}

List<BackupList> _readLists(Object? raw, Set<String> storeIds) {
  final rows = _requireArray(raw, 'data.lists');
  final ids = <String>{};
  final lists = <BackupList>[];
  for (var i = 0; i < rows.length; i++) {
    final path = 'data.lists[$i]';
    final row = _requireObject(rows[i], path);
    final storeId = _readId(row['storeId'], '$path.storeId', <String>{});
    if (!storeIds.contains(storeId)) {
      throw BackupInvalidError('$path.storeId', 'unknown store');
    }
    final archivedAt = _readNullableTimestamp(
      row['archivedAt'],
      '$path.archivedAt',
    );
    final archiveReason = _readArchiveReason(
      row['archiveReason'],
      '$path.archiveReason',
    );
    if ((archivedAt == null) != (archiveReason == null)) {
      throw BackupInvalidError(
        path,
        'archivedAt and archiveReason must both be set or both be null',
      );
    }
    lists.add(
      BackupList(
        id: _readId(row['id'], '$path.id', ids),
        storeId: storeId,
        name: _readTrimmedText(row['name'], '$path.name', maxListNameLength),
        archivedAt: archivedAt,
        archiveReason: archiveReason,
        createdAt: _readTimestamp(row['createdAt'], '$path.createdAt'),
        updatedAt: _readTimestamp(row['updatedAt'], '$path.updatedAt'),
      ),
    );
  }
  return lists;
}

List<BackupItem> _readItems(Object? raw, Set<String> listIds) {
  final rows = _requireArray(raw, 'data.items');
  final ids = <String>{};
  final items = <BackupItem>[];
  for (var i = 0; i < rows.length; i++) {
    final path = 'data.items[$i]';
    final row = _requireObject(rows[i], path);
    final listId = _readId(row['listId'], '$path.listId', <String>{});
    if (!listIds.contains(listId)) {
      throw BackupInvalidError('$path.listId', 'unknown list');
    }
    final purchased = row['isPurchased'];
    if (purchased is! bool) {
      throw BackupInvalidError('$path.isPurchased', 'must be a boolean');
    }
    items.add(
      BackupItem(
        id: _readId(row['id'], '$path.id', ids),
        listId: listId,
        title: _readTrimmedText(
          row['title'],
          '$path.title',
          maxItemTitleLength,
        ),
        description: _readDescription(row['description'], '$path.description'),
        isPurchased: purchased,
        position: _readPosition(row['position'], '$path.position'),
        createdAt: _readTimestamp(row['createdAt'], '$path.createdAt'),
        updatedAt: _readTimestamp(row['updatedAt'], '$path.updatedAt'),
      ),
    );
  }
  return items;
}

List<BackupInboxItem> _readInbox(Object? raw) {
  final rows = _requireArray(raw, 'data.inboxItems');
  final ids = <String>{};
  final items = <BackupInboxItem>[];
  for (var i = 0; i < rows.length; i++) {
    final path = 'data.inboxItems[$i]';
    final row = _requireObject(rows[i], path);
    items.add(
      BackupInboxItem(
        id: _readId(row['id'], '$path.id', ids),
        title: _readTrimmedText(
          row['title'],
          '$path.title',
          maxItemTitleLength,
        ),
        description: _readDescription(row['description'], '$path.description'),
        createdAt: _readTimestamp(row['createdAt'], '$path.createdAt'),
        updatedAt: _readTimestamp(row['updatedAt'], '$path.updatedAt'),
      ),
    );
  }
  return items;
}

List<BackupWishlistItem> _readWishlist(Object? raw, Set<String> storeIds) {
  final rows = _requireArray(raw, 'data.wishlistItems');
  final ids = <String>{};
  final items = <BackupWishlistItem>[];
  for (var i = 0; i < rows.length; i++) {
    final path = 'data.wishlistItems[$i]';
    final row = _requireObject(rows[i], path);
    final storeId = _readId(row['storeId'], '$path.storeId', <String>{});
    if (!storeIds.contains(storeId)) {
      throw BackupInvalidError('$path.storeId', 'unknown store');
    }
    items.add(
      BackupWishlistItem(
        id: _readId(row['id'], '$path.id', ids),
        storeId: storeId,
        title: _readTrimmedText(
          row['title'],
          '$path.title',
          maxItemTitleLength,
        ),
        description: _readDescription(row['description'], '$path.description'),
        createdAt: _readTimestamp(row['createdAt'], '$path.createdAt'),
        updatedAt: _readTimestamp(row['updatedAt'], '$path.updatedAt'),
      ),
    );
  }
  return items;
}

Map<String, Object?> _stringKeyedMap(Map<dynamic, dynamic> raw, String path) {
  final map = <String, Object?>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is! String) {
      throw BackupInvalidError(path, 'object keys must be strings');
    }
    map[key] = entry.value;
  }
  return map;
}

Map<String, Object?> _requireObject(Object? value, String path) {
  if (value is Map<String, Object?>) {
    return value;
  }
  if (value is Map) {
    return _stringKeyedMap(value, path);
  }
  throw BackupInvalidError(path, 'must be an object');
}

List<Object?> _requireArray(Object? value, String path) {
  if (value is! List) {
    throw BackupInvalidError(path, 'must be an array');
  }
  return List<Object?>.from(value);
}

String _readId(Object? value, String path, Set<String> seen) {
  if (value is! String || value.isEmpty || value.length > backupMaxIdLength) {
    throw BackupInvalidError(
      path,
      'must be a non-empty id of at most 64 chars',
    );
  }
  if (!seen.add(value)) {
    throw BackupInvalidError(path, 'duplicate id');
  }
  return value;
}

String _readTrimmedText(Object? value, String path, int maxLength) {
  if (value is! String) {
    throw BackupInvalidError(path, 'must be a string');
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.length > maxLength) {
    throw BackupInvalidError(path, 'trimmed length must be 1 to $maxLength');
  }
  return value;
}

String? _readNullableString(Object? value, String path) {
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw BackupInvalidError(path, 'must be a string or null');
  }
  return value;
}

String? _readDescription(Object? value, String path) {
  if (value == null) {
    return null;
  }
  if (value is! String ||
      value.isEmpty ||
      value.length > maxItemDescriptionLength) {
    throw BackupInvalidError(path, 'must be null or 1 to 70 characters');
  }
  return value;
}

String _readColorKey(Object? value, String path) {
  if (value is! String || !AppTokens.storePaletteKeys.contains(value)) {
    throw BackupInvalidError(path, 'unknown colour key');
  }
  return value;
}

String? _readArchiveReason(Object? value, String path) {
  if (value == null) {
    return null;
  }
  if (value is! String || !_archiveReasons.contains(value)) {
    throw BackupInvalidError(path, 'must be manual, finished or null');
  }
  return value;
}

int _readPosition(Object? value, String path) {
  if (value is! int || value < 1) {
    throw BackupInvalidError(path, 'must be an integer at least 1');
  }
  return value;
}

DateTime _readTimestamp(Object? value, String path) {
  if (value is! String) {
    throw BackupInvalidError(path, 'must be an ISO-8601 timestamp');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw BackupInvalidError(path, 'must be an ISO-8601 timestamp');
  }
  return parsed.toUtc();
}

DateTime? _readNullableTimestamp(Object? value, String path) {
  if (value == null) {
    return null;
  }
  return _readTimestamp(value, path);
}
