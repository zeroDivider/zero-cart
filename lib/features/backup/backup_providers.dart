import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zero_cart/core/share_service.dart';
import 'package:zero_cart/data/providers.dart';
import 'package:zero_cart/features/backup/backup_service.dart';
import 'package:zero_cart/features/settings/settings_providers.dart';

/// App-lifetime backup exporter (not autoDispose).
final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    database: ref.watch(appDatabaseProvider),
    now: ref.watch(nowProvider),
    shareEdge: ref.watch(shareServiceProvider),
    readAppVersion: () async {
      final info = await ref.read(packageInfoProvider.future);
      return info.version;
    },
    getTempDirectory: getTemporaryDirectory,
  );
});
