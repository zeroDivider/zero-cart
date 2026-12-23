import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:zero_cart/core/clock.dart';
import 'package:zero_cart/core/share_service.dart';
import 'package:zero_cart/data/database.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';
import 'package:zero_cart/features/settings/settings_repository.dart';

/// Resolves the directory used for the temporary export file.
typedef TemporaryDirectoryGetter = Future<Directory> Function();

/// Reads the running app version written into the backup header.
typedef AppVersionGetter = Future<String> Function();

/// Builds a version-1 JSON backup and shares it through [ShareService].
///
/// Restore and validation belong to APP-022; Settings UI belongs to APP-023.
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
