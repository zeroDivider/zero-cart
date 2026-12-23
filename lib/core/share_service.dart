import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Platform share edge (text and files). Fake in tests.
abstract class ShareService {
  /// Opens the system share sheet with [text].
  ///
  /// [sharePositionOrigin] anchors the popover on iPad and is required by
  /// callers even when other platforms ignore it.
  Future<void> shareText(String text, {required Rect sharePositionOrigin});

  /// Opens the system share sheet with the file at [path].
  ///
  /// [mimeType] is passed to the platform (backup files use
  /// `application/json`). [sharePositionOrigin] matches [shareText].
  Future<void> shareFile(
    String path, {
    required Rect sharePositionOrigin,
    String mimeType = 'application/json',
  });
}

/// Production [ShareService] using [share_plus].
class PlatformShareService implements ShareService {
  @override
  Future<void> shareText(
    String text, {
    required Rect sharePositionOrigin,
  }) async {
    await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: sharePositionOrigin),
    );
  }

  @override
  Future<void> shareFile(
    String path, {
    required Rect sharePositionOrigin,
    String mimeType = 'application/json',
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: mimeType)],
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }
}

/// App-lifetime share edge. Override in tests with a fake.
final shareServiceProvider = Provider<ShareService>(
  (ref) => PlatformShareService(),
);
