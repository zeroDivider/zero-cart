/// Typed backup validation failures (`docs/backup-format.md` §5).
///
/// UI mapping to localised strings stays in APP-023. These types stay in
/// `features/backup/` and are not [RepositoryException] subtypes.
sealed class BackupError implements Exception {
  const BackupError();

  /// English reason matching the format-table message ideas.
  String get userReadableReason;
}

/// File is larger than the 20 MB cap.
final class BackupTooLargeError extends BackupError {
  const BackupTooLargeError();

  @override
  String get userReadableReason =>
      'This file is too large to be a ZeroCart backup';

  @override
  String toString() => 'BackupTooLargeError';
}

/// Not UTF-8, has a BOM, is not JSON, or is truncated.
final class BackupCorruptError extends BackupError {
  const BackupCorruptError();

  @override
  String get userReadableReason => 'This file is damaged or is not a backup';

  @override
  String toString() => 'BackupCorruptError';
}

/// `format` is missing or is not `zero-cart-backup`.
final class BackupWrongFormatError extends BackupError {
  const BackupWrongFormatError();

  @override
  String get userReadableReason => 'This is not a ZeroCart backup';

  @override
  String toString() => 'BackupWrongFormatError';
}

/// `schemaVersion` is newer than this app, or older with no upgrader.
final class BackupIncompatibleVersionError extends BackupError {
  const BackupIncompatibleVersionError();

  @override
  String get userReadableReason =>
      'Made by a newer version of ZeroCart. Update the app first';

  @override
  String toString() => 'BackupIncompatibleVersionError';
}

/// A section-3 field rule failed at [path].
final class BackupInvalidError extends BackupError {
  const BackupInvalidError(this.path, this.reason);

  /// JSON path such as `data.stores[0].name`.
  final String path;

  /// Short machine-oriented cause, not shown raw in the UI.
  final String reason;

  @override
  String get userReadableReason => 'The backup contains invalid data ($path)';

  @override
  String toString() => 'BackupInvalidError($path, $reason)';
}
