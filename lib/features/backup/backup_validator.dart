import 'dart:convert';

import 'package:zero_cart/app/theme/app_tokens.dart';
import 'package:zero_cart/core/limits.dart';
import 'package:zero_cart/features/backup/backup_error.dart';
import 'package:zero_cart/features/backup/backup_mappers.dart';
import 'package:zero_cart/features/backup/backup_snapshot.dart';
import 'package:zero_cart/features/backup/backup_upgrader.dart';

part 'backup_validator_fields.dart';

/// Maximum accepted backup size: 20 MiB (`docs/backup-format.md` §1).
const int backupMaxBytes = 20 * 1024 * 1024;

/// Maximum id length (`docs/backup-format.md` §3).
const int backupMaxIdLength = 64;

const Set<String> _themeModes = {'system', 'light', 'dark'};
const Set<String> _archiveReasons = {'manual', 'finished'};

/// Pure in-memory backup checks. Does not open or write the database.
class BackupValidator {
  const BackupValidator();

  /// Returns a snapshot or throws a [BackupError]. Never touches Drift.
  BackupSnapshot validate(List<int> bytes) {
    if (bytes.length > backupMaxBytes) {
      throw const BackupTooLargeError();
    }
    if (_hasUtf8Bom(bytes)) {
      throw const BackupCorruptError();
    }

    final String text;
    try {
      text = utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      throw const BackupCorruptError();
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const BackupCorruptError();
    }

    if (decoded is! Map) {
      throw const BackupCorruptError();
    }
    var root = _stringKeyedMap(decoded, r'$');

    final format = root['format'];
    if (format != backupFormatId) {
      throw const BackupWrongFormatError();
    }

    final versionValue = root['schemaVersion'];
    if (versionValue is! int) {
      throw const BackupInvalidError('schemaVersion', 'must be an integer');
    }
    if (versionValue > backupSchemaVersion) {
      throw const BackupIncompatibleVersionError();
    }
    if (versionValue < backupSchemaVersion) {
      root = upgradeBackupToCurrent(root, versionValue);
    }

    return _validateCurrent(root);
  }
}
