import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:drift/drift.dart';
import 'package:zero_cart/core/clock.dart';
import 'package:zero_cart/core/share_service.dart';
import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';
import 'package:zero_cart/features/backup/backup_snapshot.dart';
import 'package:zero_cart/features/settings/settings_repository.dart';

/// Resolves the directory used for the temporary export file.
typedef TemporaryDirectoryGetter = Future<Directory> Function();

/// Reads the running app version written into the backup header.
typedef AppVersionGetter = Future<String> Function();

/// Builds a version-1 JSON backup, shares it, and restores a validated snapshot.
///
/// Settings UI belongs to APP-023. Confirmation happens before [restore].
class BackupService {
  BackupService({
    required AppDatabase database,
    required Clock now,
    required ShareService shareEdge,
    required AppVersionGetter readAppVersion,
    required TemporaryDirectoryGetter getTempDirectory,
  }) : _db = database,
       _clock = now,
       _share = shareEdge,
       _appVersion = readAppVersion,
       _tempDirectory = getTempDirectory;

  final AppDatabase _db;
  final Clock _clock;
  final ShareService _share;
  final AppVersionGetter _appVersion;
  final TemporaryDirectoryGetter _tempDirectory;

  /// Reads all six tables in one transaction and maps them to the backup object.
  Future<Map<String, Object?>> buildBackup() async {
    final exportedAt = _clock();
    return _buildBackupAt(exportedAt);
  }

  /// Writes [zero-cart-backup-YYYYMMDD-HHmm.json] to the temp directory and
  /// shares the complete file. A failed write never reaches the share sheet.
  Future<void> exportToFile({required Rect sharePositionOrigin}) async {
    final exportedAt = _clock();
    final backup = await _buildBackupAt(exportedAt);
    final json = encodeBackupJson(backup);
    final directory = await _tempDirectory();
    final file = File('${directory.path}/${backupFileName(exportedAt)}');
    await file.writeAsString(json, encoding: utf8, flush: true);
    await _share.shareFile(
      file.path,
      sharePositionOrigin: sharePositionOrigin,
      mimeType: backupMimeType,
    );
  }

  /// Replace-all restore of a snapshot that already passed [BackupValidator].
  ///
  /// One transaction: delete children first, insert parents first, write
  /// settings, then verify row counts. Any exception rolls back.
  Future<void> restore(BackupSnapshot snapshot) {
    return _db.transaction(() async {
      await _db.delete(_db.listItems).go();
      await _db.delete(_db.wishlistItems).go();
      await _db.delete(_db.shoppingLists).go();
      await _db.delete(_db.stores).go();
      await _db.delete(_db.inboxItems).go();
      await _db.delete(_db.appSettings).go();

      for (final store in snapshot.stores) {
        await _db
            .into(_db.stores)
            .insert(
              StoresCompanion.insert(
                id: store.id,
                name: store.name,
                colorKey: store.colorKey,
                address: Value(store.address),
                note: Value(store.note),
                archivedAt: Value(store.archivedAt),
                createdAt: store.createdAt,
                updatedAt: store.updatedAt,
              ),
            );
      }
      for (final list in snapshot.lists) {
        await _db
            .into(_db.shoppingLists)
            .insert(
              ShoppingListsCompanion.insert(
                id: list.id,
                storeId: list.storeId,
                name: list.name,
                archivedAt: Value(list.archivedAt),
                archiveReason: Value(list.archiveReason),
                createdAt: list.createdAt,
                updatedAt: list.updatedAt,
              ),
            );
      }
      for (final item in snapshot.items) {
        await _db
            .into(_db.listItems)
            .insert(
              ListItemsCompanion.insert(
                id: item.id,
                listId: item.listId,
                title: item.title,
                description: Value(item.description),
                isPurchased: Value(item.isPurchased),
                position: item.position,
                createdAt: item.createdAt,
                updatedAt: item.updatedAt,
              ),
            );
      }
      for (final item in snapshot.inboxItems) {
        await _db
            .into(_db.inboxItems)
            .insert(
              InboxItemsCompanion.insert(
                id: item.id,
                title: item.title,
                description: Value(item.description),
                createdAt: item.createdAt,
                updatedAt: item.updatedAt,
              ),
            );
      }
      for (final item in snapshot.wishlistItems) {
        await _db
            .into(_db.wishlistItems)
            .insert(
              WishlistItemsCompanion.insert(
                id: item.id,
                storeId: item.storeId,
                title: item.title,
                description: Value(item.description),
                createdAt: item.createdAt,
                updatedAt: item.updatedAt,
              ),
            );
      }
      await _db
          .into(_db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: SettingsRepository.themeModeKey,
              value: snapshot.themeMode,
            ),
          );

      await _verifyCounts(snapshot);
    });
  }

  Future<void> _verifyCounts(BackupSnapshot snapshot) async {
    final stores = await _db.select(_db.stores).get();
    final lists = await _db.select(_db.shoppingLists).get();
    final items = await _db.select(_db.listItems).get();
    final inbox = await _db.select(_db.inboxItems).get();
    final wishlist = await _db.select(_db.wishlistItems).get();
    final settings = await _db.select(_db.appSettings).get();
    if (stores.length != snapshot.stores.length ||
        lists.length != snapshot.lists.length ||
        items.length != snapshot.items.length ||
        inbox.length != snapshot.inboxItems.length ||
        wishlist.length != snapshot.wishlistItems.length ||
        settings.length != 1) {
      throw StateError('Backup restore row counts do not match the file');
    }
  }

  Future<Map<String, Object?>> _buildBackupAt(DateTime exportedAt) async {
    final snapshot = await _db.transaction(() async {
      final stores = await _db.select(_db.stores).get();
      final lists = await _db.select(_db.shoppingLists).get();
      final items = await _db.select(_db.listItems).get();
      final inboxItems = await _db.select(_db.inboxItems).get();
      final wishlistItems = await _db.select(_db.wishlistItems).get();
      final themeRow =
          await (_db.select(_db.appSettings)
                ..where((t) => t.key.equals(SettingsRepository.themeModeKey)))
              .getSingleOrNull();
      return (
        stores: stores,
        lists: lists,
        items: items,
        inboxItems: inboxItems,
        wishlistItems: wishlistItems,
        storedThemeMode: themeRow?.value,
      );
    });

    return buildBackupMap(
      appVersion: await _appVersion(),
      exportedAt: exportedAt,
      stores: snapshot.stores,
      lists: snapshot.lists,
      items: snapshot.items,
      inboxItems: snapshot.inboxItems,
      wishlistItems: snapshot.wishlistItems,
      storedThemeMode: snapshot.storedThemeMode,
    );
  }
}
