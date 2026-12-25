import 'package:zero_cart/features/backup/backup_error.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';

/// Upgrades a backup object from version N to N+1.
typedef BackupUpgrader = Map<String, Object?> Function(
  Map<String, Object?> from,
);

/// Stepwise `vN -> vN+1` upgraders, keyed by the version they read.
///
/// Empty for schema version 1; the chain still runs so later versions can
/// add an entry without changing the validator.
const Map<int, BackupUpgrader> backupUpgraders = <int, BackupUpgrader>{};

/// Walks [backupUpgraders] until [fromVersion] reaches [backupSchemaVersion].
///
/// Throws [BackupIncompatibleVersionError] when a needed step is missing.
Map<String, Object?> upgradeBackupToCurrent(
  Map<String, Object?> root,
  int fromVersion,
) {
  var current = root;
  var version = fromVersion;
  while (version < backupSchemaVersion) {
    final upgrader = backupUpgraders[version];
    if (upgrader == null) {
      throw const BackupIncompatibleVersionError();
    }
    current = upgrader(current);
    version += 1;
    current['schemaVersion'] = version;
  }
  return current;
}
