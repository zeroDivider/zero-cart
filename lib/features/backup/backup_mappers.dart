import 'dart:convert';

import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/settings/settings_repository.dart';

/// Backup file format id (`docs/backup-format.md`).
const String backupFormatId = 'zero-cart-backup';

/// Current backup schema version (independent of the Drift schema).
const int backupSchemaVersion = 1;

/// MIME type advertised when sharing a backup file.
const String backupMimeType = 'application/json';

/// Pretty-prints [backup] with two-space indent and a trailing newline.
String encodeBackupJson(Map<String, Object?> backup) {
  return '${const JsonEncoder.withIndent('  ').convert(backup)}\n';
}

/// ISO-8601 UTC with milliseconds and a trailing `Z`.
String formatBackupTimestamp(DateTime value) {
  final utc = value.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  String three(int n) => n.toString().padLeft(3, '0');
  final year = utc.year.toString().padLeft(4, '0');
  return '$year-${two(utc.month)}-${two(utc.day)}T'
      '${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}.'
      '${three(utc.millisecond)}Z';
}

/// Suggested export name `zero-cart-backup-YYYYMMDD-HHmm.json` in UTC.
String backupFileName(DateTime exportedAt) {
  final utc = exportedAt.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  final year = utc.year.toString().padLeft(4, '0');
  return 'zero-cart-backup-$year${two(utc.month)}${two(utc.day)}-'
      '${two(utc.hour)}${two(utc.minute)}.json';
}

/// Builds the version-1 backup object from a consistent table snapshot.
///
/// Collections are sorted for stable diffs: stores, lists, inbox and wishlist
/// by `createdAt` then `id`; items by exported list order, then `position`,
/// `createdAt`, `id`. Theme comes from `theme_mode` (absent/unknown → system).
Map<String, Object?> buildBackupMap({
  required String appVersion,
  required DateTime exportedAt,
  required List<Store> stores,
  required List<ShoppingList> lists,
  required List<ListItem> items,
  required List<InboxItem> inboxItems,
  required List<WishlistItem> wishlistItems,
  required String? storedThemeMode,
}) {
  final sortedStores = [...stores]..sort(_byCreatedAtThenIdStore);
  final sortedLists = [...lists]..sort(_byCreatedAtThenIdList);
  final listRank = <String, int>{
    for (var i = 0; i < sortedLists.length; i++) sortedLists[i].id: i,
  };
  final sortedItems = [...items]..sort((a, b) => _compareItems(a, b, listRank));
  final sortedInbox = [...inboxItems]..sort(_byCreatedAtThenIdInbox);
  final sortedWishlist = [...wishlistItems]..sort(_byCreatedAtThenIdWishlist);

  return <String, Object?>{
    'format': backupFormatId,
    'schemaVersion': backupSchemaVersion,
    'appVersion': appVersion,
    'exportedAt': formatBackupTimestamp(exportedAt),
    'data': <String, Object?>{
      'settings': <String, Object?>{
        'themeMode': SettingsRepository.themeModeToStorage(
          SettingsRepository.themeModeFromStorage(storedThemeMode),
        ),
      },
      'stores': [for (final store in sortedStores) _storeMap(store)],
      'lists': [for (final list in sortedLists) _listMap(list)],
      'items': [for (final item in sortedItems) _itemMap(item)],
      'inboxItems': [for (final item in sortedInbox) _inboxMap(item)],
      'wishlistItems': [for (final item in sortedWishlist) _wishlistMap(item)],
    },
  };
}

int _byCreatedAtThenIdStore(Store a, Store b) {
  return _compareCreatedAtThenId(a.createdAt, a.id, b.createdAt, b.id);
}

int _byCreatedAtThenIdList(ShoppingList a, ShoppingList b) {
  return _compareCreatedAtThenId(a.createdAt, a.id, b.createdAt, b.id);
}

int _byCreatedAtThenIdInbox(InboxItem a, InboxItem b) {
  return _compareCreatedAtThenId(a.createdAt, a.id, b.createdAt, b.id);
}

int _byCreatedAtThenIdWishlist(WishlistItem a, WishlistItem b) {
  return _compareCreatedAtThenId(a.createdAt, a.id, b.createdAt, b.id);
}

int _compareCreatedAtThenId(
  DateTime aCreated,
  String aId,
  DateTime bCreated,
  String bId,
) {
  final byTime = aCreated.toUtc().compareTo(bCreated.toUtc());
  if (byTime != 0) {
    return byTime;
  }
  return aId.compareTo(bId);
}

int _compareItems(ListItem a, ListItem b, Map<String, int> listRank) {
  final rankA = listRank[a.listId] ?? listRank.length;
  final rankB = listRank[b.listId] ?? listRank.length;
  if (rankA != rankB) {
    return rankA.compareTo(rankB);
  }
  final byListId = a.listId.compareTo(b.listId);
  if (byListId != 0) {
    return byListId;
  }
  final byPosition = a.position.compareTo(b.position);
  if (byPosition != 0) {
    return byPosition;
  }
  return _compareCreatedAtThenId(a.createdAt, a.id, b.createdAt, b.id);
}

Map<String, Object?> _storeMap(Store store) {
  return <String, Object?>{
    'id': store.id,
    'name': store.name,
    'colorKey': store.colorKey,
    'address': store.address,
    'note': store.note,
    'archivedAt': store.archivedAt == null
        ? null
        : formatBackupTimestamp(store.archivedAt!),
    'createdAt': formatBackupTimestamp(store.createdAt),
    'updatedAt': formatBackupTimestamp(store.updatedAt),
  };
}

Map<String, Object?> _listMap(ShoppingList list) {
  return <String, Object?>{
    'id': list.id,
    'storeId': list.storeId,
    'name': list.name,
    'archivedAt': list.archivedAt == null
        ? null
        : formatBackupTimestamp(list.archivedAt!),
    'archiveReason': list.archiveReason,
    'createdAt': formatBackupTimestamp(list.createdAt),
    'updatedAt': formatBackupTimestamp(list.updatedAt),
  };
}

Map<String, Object?> _itemMap(ListItem item) {
  return <String, Object?>{
    'id': item.id,
    'listId': item.listId,
    'title': item.title,
    'description': item.description,
    'isPurchased': item.isPurchased,
    'position': item.position,
    'createdAt': formatBackupTimestamp(item.createdAt),
    'updatedAt': formatBackupTimestamp(item.updatedAt),
  };
}

Map<String, Object?> _inboxMap(InboxItem item) {
  return <String, Object?>{
    'id': item.id,
    'title': item.title,
    'description': item.description,
    'createdAt': formatBackupTimestamp(item.createdAt),
    'updatedAt': formatBackupTimestamp(item.updatedAt),
  };
}

Map<String, Object?> _wishlistMap(WishlistItem item) {
  return <String, Object?>{
    'id': item.id,
    'storeId': item.storeId,
    'title': item.title,
    'description': item.description,
    'createdAt': formatBackupTimestamp(item.createdAt),
    'updatedAt': formatBackupTimestamp(item.updatedAt),
  };
}
